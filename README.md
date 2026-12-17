<p align="center">
  <img src="docs/assets/manadock-icon.png" width="112" alt="ManaDock icon">
</p>

<h1 align="center">ManaDock engine: MTGO on Mac, native on Apple Silicon</h1>

<p align="center">
  A native ARM64 Wine runtime for <b>Magic: The Gathering Online</b> on Apple Silicon Macs.<br>
  The engine inside <a href="https://manadock.app/?utm_source=github&utm_medium=readme">ManaDock</a>, with every patch we made to get MTGO right on macOS.
</p>

<p align="center">
  <a href="https://manadock.app/?utm_source=github&utm_medium=readme"><b>Get ManaDock for Mac</b></a> ·
  <a href="#what-you-can-reuse">Patches</a> ·
  <a href="#build-it">Build</a> ·
  <a href="#thanks">Thanks</a>
</p>

<p align="center">
  <img src="docs/assets/manadock-devices.webp" width="640" alt="MTGO running in ManaDock on a MacBook, a Studio Display and an iPad with Remote Play"><br>
  <sub>How MTGO plays with ManaDock on different devices: a MacBook, a Mac with a Studio Display, and an iPad with Remote Play</sub>
</p>

## What this is

**Short answer:** yes, Magic: The Gathering Online (MTGO) runs on a Mac. Wizards of the Coast makes MTGO
for Windows only, and [ManaDock](https://manadock.app/?utm_source=github&utm_medium=readme) is a Mac app
that installs and runs the official MTGO client on macOS in one click. This repository is the engine
inside it.

MTGO is a Windows program built on .NET Framework and WPF. On an Apple Silicon Mac (M1, M2, M3, M4),
ManaDock runs it with this engine: an ARM64 build of Wine with the ARM64 version of .NET Framework, so
MTGO's code runs natively, without Rosetta 2 and without a Windows virtual machine. That matters because
Apple is phasing out Rosetta for Intel apps.

This repository is the **complete source of that engine**: the Bazel build recipe, the exact upstream
sources it pins, and the patches we wrote while chasing MTGO bugs on real Macs.

**Want to just play?** You don't need any of this. [ManaDock](https://manadock.app/?utm_source=github&utm_medium=readme)
installs and runs the official MTGO client in one click, free to start.

**Play from your iPad or iPhone too.** With ManaDock Remote Play (beta), MTGO running on your Mac opens
full screen on an iPad or iPhone, with the keys you need at hand and no stale taps on a bad connection.
[See Remote Play](https://manadock.app/remote/?utm_source=github&utm_medium=readme)

<p align="center">
  <img src="docs/assets/manadock-remote-play-window.webp" width="520" alt="The ManaDock window with Remote Play turned on: a QR code and three setup steps">
</p>

## What you can reuse

The Wine patches below fix problems that hit any WPF or .NET program on macOS, not only MTGO. They are
small, self-contained and documented in [`OUR-CHANGES.md`](OUR-CHANGES.md). Take them, send them
upstream, build on them.

| Patch | What it fixes |
|---|---|
| [`preserve-minimized-surface`](third_party/wine/patches/preserve-minimized-surface.patch) | A lock-order deadlock in winemac that froze the game mid-match |
| [`mtgo-audio`](third_party/wine/patches/mtgo-audio.patch) | Sound for .NET apps that ask `waveOutGetVolume` for a device id, and the resampler's filter length call |
| [`maximize-on-secondary-monitor`](third_party/wine/patches/maximize-on-secondary-monitor.patch) | A window maximized on a second display jumping to the main one |
| [`nchittest-sign-extend`](third_party/wine/patches/nchittest-sign-extend.patch) | 64-bit apps on a display above the main one: every click was read as a resize border |
| [`no-screen-adjust-after-move`](third_party/wine/patches/no-screen-adjust-after-move.patch) | AppKit throwing a dragged borderless window aside when it crosses to another display |
| [`layered-skip-alpha-shape`](third_party/wine/patches/layered-skip-alpha-shape.patch) | Jagged edges and slow shadows on windows with per-pixel alpha (WPF) |
| [`layered-copy-instead-of-blend`](third_party/wine/patches/layered-copy-instead-of-blend.patch) | One copy instead of a fill and a blend for every WPF frame |
| [`uia-no-clients`](third_party/wine/patches/uia-no-clients.patch) | WPF building automation trees nobody can read on macOS (list freezes) |
| [`png-zlib-arm64-speed`](third_party/wine/patches/png-zlib-arm64-speed.patch) | NEON in libpng and faster zlib copies on ARM64 |
| [`dwrite-cache-transformed-glyphs`](third_party/wine/patches/dwrite-cache-transformed-glyphs.patch) | DirectWrite re-rendering scaled text on every frame |
| [`macos-refocus-on-activate`](third_party/wine/patches/macos-refocus-on-activate.patch) | Keyboard focus lost after switching back to the app |
| [`click-through-popup-on-screen`](third_party/wine/patches/click-through-popup-on-screen.patch) | Click-through popups (MTGO's zoomed card) placed partly off screen |
| [`ime-direct-keys-when-idle`](third_party/wine/patches/ime-direct-keys-when-idle.patch) | Digits, arrows and shortcuts eaten by a macOS input method when nothing is being typed |

The build also wires MoltenVK (with the MetalVulkan patches) and DXVK into the runtime; see
[`docs/building.md`](docs/building.md).

### What is not here

This repository builds the engine only. The ManaDock app (installer, launcher, settings, updates,
Remote Play, licensing) is a separate, closed program and is not included.

The engine runs MTGO but does not install it, and it contains no MTGO or Microsoft files: both are
downloaded from their publishers on the user's Mac.

## FAQ

**Can I play MTGO on a Mac?**
Yes. ManaDock installs the official MTGO client and runs it on macOS, on Apple Silicon and Intel Macs.
You sign in with your usual MTGO account; your collection and tickets stay on Wizards' servers.

**Does MTGO need Rosetta, Parallels, CrossOver or Boot Camp on a Mac?**
Not with ManaDock on Apple Silicon: this engine runs MTGO natively on ARM64. No Windows licence and no
virtual machine are needed.

**Is this an official Wizards of the Coast product?**
No. ManaDock is independent. It runs the official MTGO client downloaded from its publisher; it does not
change the game or its files.

**Can I build ManaDock from this repository?**
No. This repository builds the engine only. The app (installer, settings, updates, Remote Play) is a
separate program: [download ManaDock](https://manadock.app/?utm_source=github&utm_medium=readme).

**Can I use these patches in my own Wine build?**
Yes. The Wine patches are LGPL-2.1-or-later, like Wine, and most of them help any WPF or .NET Framework
program on macOS. See [What you can reuse](#what-you-can-reuse).

## Build it

On an Apple Silicon Mac with Xcode:

```sh
./bazelw build //:runtime_arm64
```

The result is `bazel-bin/src/runtime-0.1.5-macos-arm64.tar.xz` (about 10 minutes on an M4). Bazel
downloads every upstream source itself and checks it against the SHA-256 in
[`third_party/sources.lock.json`](third_party/sources.lock.json). For an offline build, the
[release](../../releases) has the same upstream archives byte for byte.

More detail: [`docs/building.md`](docs/building.md).

## Thanks

This engine stands on a lot of other people's work. Thank you:

- **The Wine project** and its contributors, with major work by **CodeWeavers**: the heart of all of this.
- **André Zwing** for the ARM64 Wine fork (Hangover) this build is based on.
- **Cory Bennett and the Videre Project** for [MTGO-OSX](https://github.com/videre-project/MTGO-OSX):
  the Bazel recipe, the ARM64 .NET staging and the first patches this repository started from
  (Apache-2.0, see [`NOTICE`](NOTICE) and [`docs/MTGO-OSX-README.md`](docs/MTGO-OSX-README.md)), and for
  the Wine patches in [mtgo-docker](https://github.com/videre-project/mtgo-docker).
- **The Khronos Group** and contributors for MoltenVK, Vulkan-Headers and SPIRV-Cross; **metalsharp**
  for MetalVulkan and the macOS port of DXVK; **Philip Rebohle** and contributors for DXVK and dxbc-spirv.
- **FreeType**, **GnuTLS**, **Nettle**, **GMP**, **FFmpeg**, **7-Zip** (Igor Pavlov) and **cereal**.

## Licences

| Part | Licence |
|---|---|
| Build recipe (from MTGO-OSX) and our changes to it | Apache-2.0, see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE) |
| Our Wine patches | LGPL-2.1-or-later, like Wine |
| MetalVulkan patches to MoltenVK | AGPL-3.0 |
| Everything the build downloads | its own licence; the texts are in [`Licenses/`](Licenses/) |

## Security

This repository holds no keys, certificates, server addresses or credentials, and building it needs none.
To report a security problem in the engine, see [`SECURITY.md`](SECURITY.md).

---

ManaDock is an independent product and is not affiliated with, endorsed or sponsored by Wizards of the
Coast or Daybreak Games. Magic: The Gathering and Magic: The Gathering Online are trademarks of
Wizards of the Coast LLC.
