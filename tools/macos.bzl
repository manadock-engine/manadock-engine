"""Build the Swift application, package native runtimes and create the DMG.

Uses Apple's installed Swift compiler and SDK, tracking their fingerprints in
build inputs. Compilation, signing and disk image creation run on the Mac host.
"""

load("@macos_sdk//:toolchain.bzl", "SDK_PATH", "SWIFTC")
load("//third_party:native.bzl", "NativeBuildInfo")

MacOSApplicationInfo = provider(fields = ["bundle"])
RuntimeBundleInfo = provider(fields = ["archive"])
RuntimeArchiveInfo = provider(fields = ["archive", "catalog"])

# Build uses a development version; Release stamps the selected tag before signing.
DEVELOPMENT_VERSION = "0.0.0"

def _quote(value):
    return "'" + value.replace("'", "'\\''") + "'"

def _compile_swift(ctx, binary, architecture = "arm64"):
    if not SWIFTC:
        fail("Swift launcher targets require macOS. Linux supports the third_party runtime targets.")
    modules = ctx.actions.declare_directory(ctx.label.name + "." + architecture + ".module-cache")
    args = ctx.actions.args()
    args.add_all([
        "-parse-as-library", "-swift-version", "5", "-O",
        "-sdk", SDK_PATH,
        "-target", architecture + "-apple-macos13.0",
        "-module-cache-path", modules.path,
        "-module-name", "MTGOOSX",
    ])
    args.add_all(ctx.files.srcs)
    args.add_all(["-o", binary.path])
    ctx.actions.run(
        executable = SWIFTC,
        arguments = [args],
        inputs = ctx.files.srcs + [ctx.file._fingerprint],
        outputs = [binary, modules],
        mnemonic = "SwiftCompileMacOS",
        execution_requirements = {"requires-darwin": "1", "no-remote": "1"},
    )

def _macos_tool_impl(ctx):
    binary = ctx.outputs.executable
    _compile_swift(ctx, binary)
    return [DefaultInfo(executable = binary)]

macos_tool = rule(
    implementation = _macos_tool_impl,
    executable = True,
    attrs = {
        "srcs": attr.label_list(allow_files = [".swift"], mandatory = True),
        "_fingerprint": attr.label(default = "@macos_sdk//:fingerprint.txt", allow_single_file = True),
    },
)

macos_test = rule(
    implementation = _macos_tool_impl,
    test = True,
    attrs = {
        "srcs": attr.label_list(allow_files = [".swift"], mandatory = True),
        "_fingerprint": attr.label(default = "@macos_sdk//:fingerprint.txt", allow_single_file = True),
    },
)

def _runtime_bundle_impl(ctx):
    wine = ctx.attr.wine[NativeBuildInfo].root
    sevenzip = ctx.attr.sevenzip[NativeBuildInfo].root
    llvm_mingw = ctx.attr._llvm_mingw[NativeBuildInfo].root
    bundle = ctx.actions.declare_directory(ctx.label.name)
    archive = ctx.actions.declare_file(ctx.label.name + ".tar.xz")
    app = bundle.path + "/MTGO.app"
    resources = app + "/Contents/Resources"
    wine_arch = "aarch64" if ctx.attr.architecture == "arm64" else "x86_64"
    unix = resources + "/lib/wine/" + wine_arch + "-unix"
    windows = resources + "/lib/wine/" + wine_arch + "-windows"
    inputs = [wine, sevenzip, llvm_mingw, ctx.file.manifest, ctx.file.infoplist, ctx.file.icon, ctx.file._copy_tree, ctx.file._sign_runtime]
    commands = [
        "set -eu",
        "mkdir -p %s/Contents/MacOS %s" % (_quote(app), _quote(resources)),
        "/usr/bin/python3 %s %s/prefix %s" % (_quote(ctx.file._copy_tree.path), _quote(wine.path), _quote(resources)),
        "chmod -R u+w %s" % _quote(bundle.path),
        "/usr/bin/find %s -name '*.a' -delete" % _quote(resources),
        # Wine's Windows directory also contains PE drivers, controls and type libraries.
        "/usr/bin/find %s -type f -exec %s/prefix/bin/llvm-strip --strip-all {} +" % (_quote(windows), _quote(llvm_mingw.path)),
        "mv %s/wine %s/Contents/MacOS/wine" % (_quote(unix), _quote(app)),
        "ln -s ../../../../MacOS/wine %s/wine" % _quote(unix),
        "ln -s ../Resources/lib/wine/%s-unix/ntdll.so %s/Contents/MacOS/ntdll.so" % (wine_arch, _quote(app)),
        "cp %s/prefix/7zz %s/bin/7zz" % (_quote(sevenzip.path), _quote(resources)),
        "cp %s %s/Contents/Info.plist" % (_quote(ctx.file.infoplist.path), _quote(app)),
        "cp %s %s/GameIcon.icns" % (_quote(ctx.file.icon.path), _quote(resources)),
        "printf APPL'????' > %s/Contents/PkgInfo" % _quote(app),
        "/usr/bin/plutil -lint %s/Contents/Info.plist" % _quote(app),
        "/usr/bin/python3 %s %s/Licenses %s/Licenses" % (_quote(ctx.file._copy_tree.path), _quote(wine.path), _quote(bundle.path)),
        "/usr/bin/python3 %s %s/Licenses %s/Licenses" % (_quote(ctx.file._copy_tree.path), _quote(sevenzip.path), _quote(bundle.path)),
    ]
    if ctx.attr.d3d9:
        d3d9 = ctx.attr.d3d9[NativeBuildInfo].root
        inputs.append(d3d9)
        commands.extend([
            "mkdir -p %s/lib/dxvk" % _quote(resources),
            "cp %s/prefix/lib/d3d9.dll %s/lib/dxvk/d3d9.dll" % (_quote(d3d9.path), _quote(resources)),
            "%s/prefix/bin/llvm-strip --strip-all %s/lib/dxvk/d3d9.dll" % (_quote(llvm_mingw.path), _quote(resources)),
            "/usr/bin/python3 %s %s/Licenses %s/Licenses" % (_quote(ctx.file._copy_tree.path), _quote(d3d9.path), _quote(bundle.path)),
        ])
    commands.extend([
        "/usr/bin/python3 %s %s %s" % (_quote(ctx.file._sign_runtime.path), _quote(app), _quote(ctx.attr.architecture)),
        "/usr/bin/codesign --force --sign - --timestamp=none %s" % _quote(app),
        "/usr/bin/codesign --verify --deep --strict %s" % _quote(app),
        "cp %s %s/runtime.json" % (_quote(ctx.file.manifest.path), _quote(bundle.path)),
        # Directory cache restoration can dereference symlinks; archive the signed bundle now.
        "COPYFILE_DISABLE=1 /usr/bin/tar --format=pax -cJf %s -C %s ." % (_quote(archive.path), _quote(bundle.path)),
    ])
    ctx.actions.run_shell(
        inputs = inputs,
        outputs = [bundle, archive],
        command = "\n".join(commands),
        mnemonic = "BundleNativeWineRuntime",
        execution_requirements = {"requires-darwin": "1", "no-remote": "1"},
    )
    return [
        DefaultInfo(files = depset([bundle])),
        RuntimeBundleInfo(archive = archive),
    ]

runtime_bundle = rule(
    implementation = _runtime_bundle_impl,
    attrs = {
        "architecture": attr.string(default = "arm64", values = ["arm64", "x86_64"]),
        "_sign_runtime": attr.label(default = "//tools:sign_runtime.py", allow_single_file = [".py"]),
        "wine": attr.label(mandatory = True, providers = [NativeBuildInfo]),
        "sevenzip": attr.label(mandatory = True, providers = [NativeBuildInfo]),
        "_llvm_mingw": attr.label(default = "//third_party/llvm_mingw:llvm_mingw", providers = [NativeBuildInfo]),
        "d3d9": attr.label(providers = [NativeBuildInfo]),
        "manifest": attr.label(mandatory = True, allow_single_file = [".json"]),
        "infoplist": attr.label(mandatory = True, allow_single_file = [".plist"]),
        "icon": attr.label(mandatory = True, allow_single_file = [".icns"]),
        "_copy_tree": attr.label(default = "//tools:copy_tree.py", allow_single_file = [".py"]),
    },
)


def _runtime_archive_impl(ctx):
    runtime = ctx.attr.runtime[RuntimeBundleInfo].archive
    filename = "runtime-%s-macos-%s.tar.xz" % (ctx.attr.version, ctx.attr.architecture)
    archive = ctx.actions.declare_file(filename)
    catalog = ctx.actions.declare_file(ctx.label.name + ".json")
    metadata = json.encode({
        "schemaVersion": 1,
        "packages": [{
            "version": ctx.attr.version,
            "architecture": ctx.attr.architecture,
            "url": ctx.attr.release_url.rstrip("/") + "/v" + DEVELOPMENT_VERSION + "/" + filename,
            "sha256": "@SHA256@",
        }],
    })
    ctx.actions.run_shell(
        inputs = [runtime],
        outputs = [archive, catalog],
        command = "\n".join([
            "set -eu",
            "cp %s %s" % (_quote(runtime.path), _quote(archive.path)),
            "checksum=$(/usr/bin/shasum -a 256 %s | /usr/bin/cut -d ' ' -f 1)" % _quote(archive.path),
            "printf '%%s\n' %s | /usr/bin/sed \"s/@SHA256@/$checksum/\" > %s" % (_quote(metadata), _quote(catalog.path)),
        ]),
        mnemonic = "ArchiveWineRuntime",
        execution_requirements = {"requires-darwin": "1", "no-remote": "1"},
    )
    return [
        DefaultInfo(files = depset([archive])),
        OutputGroupInfo(catalog = depset([catalog])),
        RuntimeArchiveInfo(archive = archive, catalog = catalog),
    ]

runtime_archive = rule(
    implementation = _runtime_archive_impl,
    attrs = {
        "runtime": attr.label(mandatory = True, providers = [RuntimeBundleInfo]),
        "version": attr.string(mandatory = True),
        "architecture": attr.string(mandatory = True, values = ["arm64", "x86_64"]),
        "release_url": attr.string(mandatory = True),
    },
)


def _runtime_catalog_impl(ctx):
    catalog = ctx.actions.declare_file(ctx.label.name + ".json")
    manifests = [package[RuntimeArchiveInfo].catalog for package in ctx.attr.packages]
    commands = ["set -eu", "printf '%%s' %s > %s" % (_quote('{"schemaVersion":1,"packages":['), _quote(catalog.path))]
    for index, manifest in enumerate(manifests):
        if index:
            commands.append("printf ',' >> %s" % _quote(catalog.path))
        commands.append("/usr/bin/plutil -extract packages.0 json -o - %s >> %s" % (_quote(manifest.path), _quote(catalog.path)))
    commands.append("printf ']}' >> %s" % _quote(catalog.path))
    ctx.actions.run_shell(
        inputs = manifests,
        outputs = [catalog],
        command = "\n".join(commands),
        mnemonic = "AssembleRuntimeCatalog",
        execution_requirements = {"requires-darwin": "1", "no-remote": "1"},
    )
    return [DefaultInfo(files = depset([catalog]))]

runtime_catalog = rule(
    implementation = _runtime_catalog_impl,
    attrs = {"packages": attr.label_list(mandatory = True, providers = [RuntimeArchiveInfo])},
)
