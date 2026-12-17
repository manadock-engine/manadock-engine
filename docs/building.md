# Building the engine

Requirements: an Apple Silicon Mac with Xcode (the Swift compiler and macOS SDK it installs).

```sh
./bazelw build //:runtime_arm64      # the ARM64 runtime ManaDock ships
./bazelw build //:runtime_x86_64     # the x86_64 runtime for Intel Macs
```

Output: `bazel-bin/src/runtime-0.1.5-macos-arm64.tar.xz` (and its `.sha256`). The first build compiles Wine,
GnuTLS, FreeType, MoltenVK and the rest from source: about 10 minutes on an M4.

## Where things are

| Path | What |
|---|---|
| `third_party/sources.lock.json` | every upstream source, pinned by URL and SHA-256 |
| `third_party/wine/patches/` | our Wine patches and the ones taken from MTGO-OSX and mtgo-docker |
| `third_party/wine/BUILD.bazel` | how Wine is configured and which patches apply |
| `third_party/moltenvk/`, `third_party/dxvk/` | MoltenVK (with MetalVulkan patches) and DXVK |
| `src/Runtime/Wine/` | the runtime manifest and the bundle's Info.plist |
| `OUR-CHANGES.md` | what we changed and why, patch by patch |

## Offline builds

The [releases](../../../releases) hold the upstream source archives byte for byte. Put them in Bazel's
repository cache, or pass `--distdir=<folder>` to build without network access.
