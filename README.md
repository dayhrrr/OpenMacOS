# OpenMac OS

**Open source. Native ambitions. A new desktop for macOS applications.**

OpenMac OS is our independent operating system project, based on a fork of the upstream PureDarwin project. Our mission is to build a Darwin/XNU-based desktop capable of running macOS applications on compatible hardware.

> **Development status:** Experimental. OpenMac 0.11 boots in an x86_64 QEMU VM. Boot and hardware support on the Acer Aspire A315-24P remain unverified.

## Compatibility 0.14 Quick Start / What's In This Fork

The [`fix/chrome-word-compat`](https://github.com/dayhrrr/OpenMacOS/tree/fix/chrome-word-compat) branch of this fork adds the **OpenMac 0.14** compatibility sources for **PureDarwin 2026.12**: clean-room providers for the shared runtime, Ghostty 1.4.0, Google Chrome for Testing 158 and Microsoft Word 16.106, the AppKit runtime fixes, the VM runner scripts, and the MediaTek MT7902 Wi-Fi driver source. Start with **[compatibility/0.14/TRY_IT.md](compatibility/0.14/TRY_IT.md)**, which covers the required host tools, where to download PureDarwin 2026.12 legally, how to rebuild the providers, the directory layout, and the honest current status (Ghostty shell + tab 2 verified, Chrome local page rendered, Word still in bring-up, MT7902 awaiting hardware testing). Application bundles, compiled libraries and VM images are not included; you rebuild them from source against your own PureDarwin image.

It also includes the clean-room macOS framework and symbol audit in [`compatibility/0.14/apple-compat-audit/`](compatibility/0.14/apple-compat-audit/): `FRAMEWORK_MATRIX.md`, the `gen_framework_stub.py` stub generator, sources for the 72 missing-framework stubs and 6 thin-framework companions, `NEXT_WAVE_TARGETS.md` and `OVERLAY_NOTES.md` (`_PhotosUI_SwiftUI` needs a local `PhotosUI` binary to rebuild).

Real framework behaviour beyond those stubs lives in [`compatibility/0.14/framework-compat/`](compatibility/0.14/framework-compat/): portable engines for EventKit, MapKit math, PDF parsing, AVAudioPlayer, CoreAnimation layers, SwiftUI layout, Combine, keychain, and related APIs, plus Mach-O inspection tools and a compatibility database. See `framework-compat/STATUS.md` for what moved from placeholder to functional or partial.

The [checkpoint index](docs/checkpoints.md) links to the runtime updates, source patches, fixtures, test evidence and Acer work. The [compatibility kits](builds/) and [0.13 Chrome and Word tests](compatibility/0.13/) document the VM and its build inputs.

## Current application compatibility

The table summarizes developer reports and saved VM results. The [0.11 test report](compatibility/0.11/RESULTS.md) describes the test environment and remaining work.

| Application | Current status |
| --- | --- |
| Ghostty | Starts a shell on a real pseudoterminal in the VM. A usable terminal window is still unverified. |
| Keka | Runs smoothly in current reported testing. |
| Itsycal | Launches to its move-to-Applications prompt. | 
| Claude Code 2.1.330 | Prints its version and reads a generated file against a local API fixture. |
| Firefox | Local browser fixture renders and displays JavaScript arithmetic result 42; broader browsing is unverified. |
| Google Chrome for Testing 158.0.8127.107 | Passes CoreBluetooth and the resolver checks. Startup stops at a missing CoreMedia audio API. |
| Microsoft Word 16.115.3 | Passes CallKit, Photos and PhotosUI. Startup stops at missing MetricKit. |

### Compatibility demonstrated in related Darwin projects

The following apps have been reported running or demonstrated on PureDarwin or its downstream project RefyOS (formerly BeagleOS). They are OpenMac OS integration and regression-test targets, **not** verified OpenMac OS support. Results can depend on framework versions, graphics drivers, and downstream changes that are not available in our build.

| Application | Demonstrated on | Upstream status | Evidence / limitations |
| --- | --- | --- | --- |
| Firefox | PureDarwin / RefyOS | Reported running | [Original Mac binary; RefyOS reports accelerated rendering.](https://puredarwin.org/) |
| TextMate | PureDarwin | Reported running | [Unmodified Mac application reported to run upstream.](https://puredarwin.org/) |
| VLC | RefyOS / BeagleOS | Reported running | [Developer reports 1080p video playback with audio.](https://teapawt.net/arielhartung) |
| REAPER | RefyOS / BeagleOS | Reported running | [Developer reports original Mac binary with working audio.](https://teapawt.net/arielhartung) |
| SwiftBar 2.1.1 | RefyOS | Reported running | [Original Mac binary using Swift, AppKit and some SwiftUI.](https://teapawt.net/arielhartung) |
| Pika | RefyOS | Partial | [Basic color picker and welcome interface work; Pro Picker is unsupported.](https://teapawt.net/arielhartung/status/2125648540894650618) |
| Visual Studio Code | RefyOS | Work in progress | [Original x86_64 Mac build runs in development; full Electron functionality is unverified.](https://teapawt.net/arielhartung) |
| paletta | PureDarwin (third-party project) | Work in progress | [Universal paint app demonstrated on PureDarwin; not ready for release.](https://teapawt.net/arielhartung) |

Sources reviewed December 4, 2026. The [RefyOS compatibility catalog](https://refyos.com/compatibility/) could not be retrieved, so this is a non-exhaustive list of individually documented reports. No third-party application binaries or proprietary frameworks are bundled here.

### Integration and testing priorities

- Firefox and TextMate: reproduce upstream AppKit and graphics support; test browsing, text editing and file saving.
- VLC and REAPER: verify media playback, audio output and device handling.
- SwiftBar and Pika: implement missing Swift/SwiftUI interfaces and test menu items, picker behavior and permissions.
- Visual Studio Code: test Electron rendering, sandbox behavior, editing and terminal processes; do not treat it as fully compatible until verified.
- paletta: test drawing, document operations and image export when a reproducible build is available.

Record the exact OpenMac OS commit, application version and architecture, launch logs, functional test results, and hardware or VM configuration before promoting an application to verified support.

## Snapshots

Actual developer VM screenshots from the early OpenMac OS / PureDarwin-based build.

### Itsycal launch test

Reaches the move-to-Applications prompt; full functionality is not established.

![Itsycal launch test](itsycal-launch.webp)

### Keka running

Compression settings and preferences windows render; the developer reports smooth operation.

![Keka running](keka-running.webp)

### December 5, 2026 — new VM tests

#### Claude Code 2.1.330

![Claude Code version output in the OpenMac VM](OpenMac-Claude-Code-2.1.330.webp)

#### Firefox 161.0

![Firefox evaluating JavaScript in the OpenMac VM](OpenMac-Firefox-161.0-Window.webp)

The local page displayed the JavaScript result `42`.

#### Ghostty 1.4.0

OpenMac's built-in Terminal displays the original Intel Ghostty version and build information.

![Ghostty 1.4.0 version and build information in the OpenMac VM](docs/screenshots/ghostty-version.png)

With the title bar and decorations hidden, Ghostty starts a shell on `/dev/ttys001`. A usable Ghostty window remains unverified.

![Ghostty startup log showing the display link and shell attachment in the OpenMac VM](docs/screenshots/ghostty-shell-startup.png)

## Roadmap

| Area | Goal |
| --- | --- |
| Core | Darwin/XNU runtime, Mach-O loading, dyld and system services |
| Applications | Cocoa/AppKit, SwiftUI, EventKit, CloudKit and FinderSync compatibility |
| Graphics | AMD Radeon acceleration, compositing and display support |
| Hardware | Wi-Fi, Bluetooth, audio, touchpad, USB and power management |
| Desktop | An independent, modern desktop experience |
| Testing | Reproducible boot, application and hardware compatibility tests |

## Contributing

Open issues to propose improvements, report reproducible bugs or discuss compatibility. Include hardware details, build identifiers and logs where possible.

## Licensing and independence

OpenMac OS is an independent project, not affiliated with Apple or the upstream PureDarwin project. Upstream components retain their original licenses. Proprietary Apple frameworks are not included in this project page. Project code licensing will be documented alongside the source.

[Explore upstream PureDarwin](https://github.com/PureDarwin/PureDarwin)
