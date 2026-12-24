# Try OpenMac 0.14 from a fresh clone

This guide explains what the `fix/chrome-word-compat` branch of
[dayhrrr/OpenMacOS](https://github.com/dayhrrr/OpenMacOS) adds on top of
[jdenisthebest-byte/OpenMacOS](https://github.com/jdenisthebest-byte/OpenMacOS) (`14a8adf`),
what you need to build and run it, and what actually works today.

> **Status date:** December 23, 2026. Everything here is experimental developer work.
> Results below come from headless `qemu-system-x86_64` runs on Linux (TCG, no KVM).

## 1. What this branch adds

Compared with upstream `14a8adf`, this branch adds the OpenMac 0.14 compatibility
sources for PureDarwin 2026.12:

- **Compatibility providers** (clean-room reimplementations of missing macOS symbols,
  classes and selectors) for the shared runtime, Chrome, Ghostty and Word, plus the
  AppKit runtime-fix layer (`providers/AppKitRuntimeFixes.m`).
- **Build scripts** for those providers, **audit tools**, and the audit reports/manifests
  they consume.
- **VM runner scripts** used for the QEMU test runs (`scripts/runners/`).
- **MediaTek MT7902 Wi-Fi driver source** for the Acer Aspire A315-24P
  (`hardware/mt7902/`).
- **Small evidence screenshots** from QEMU runs (`evidence/`).

It does **not** contain PureDarwin itself, macOS application bundles, compiled
libraries, or VM disk images (see [section 8](#8-why-arent-app-dylib-kext-or-img-files-in-this-repo)).

## 2. Required host tools (Debian/Ubuntu)

```sh
sudo apt-get update
sudo apt-get install -y clang-19 llvm-19 lld-19 qemu-system-x86 ovmf zstd \
    e2fsprogs cpio p7zip-full python3 python3-pil git
```

| Tool | Used for |
| --- | --- |
| `clang-19` | Cross-compiling the providers for `x86_64-apple-macos26.5` |
| `ld64.lld-19` (package `lld-19`) | Linking Mach-O dylibs |
| `llvm-19` (`llvm-nm-19`, `llvm-objdump-19`, ...) | Inspecting/patching Mach-O binaries |
| `qemu-system-x86_64` + `ovmf` | Booting the PureDarwin VM (UEFI firmware under `/usr/share/OVMF/`) |
| `zstd` | Decompressing the PureDarwin `.img.zst` release image |
| `e2fsprogs` (`debugfs`, `mke2fs`) | Reading/writing the ext4 root partition inside the GPT image without mounting it |
| `cpio`, `p7zip-full` (`7z`) | Unpacking app archives/DMGs you supply yourself |
| Python 3 + Pillow | Runner scripts and screenshot handling |
| `gcc` | Host unit tests for the MT7902 driver core |
| Swift 6.3.x (optional) | Only needed to rebuild the "real Swift" Word providers in `providers/word/swift-real/` (see section 6) |

## 3. Get PureDarwin 2026.12 legally

Download PureDarwin only from the official sources:

- Releases: <https://github.com/PureDarwin/PureDarwin/releases>
- Release notes and verification steps: <https://puredarwin.org/handbook/release-notes/2026.12.html>
- Source: <https://github.com/PureDarwin/PureDarwin> (the MT7902 work used commit `4edd63a`)

The 0.14 work targets the **full** x86_64 image
`puredarwin-full-2026.12.20261212.1945.24f0058-x86_64.img.zst`. Verify it against the
release's `SHA256SUMS`, then decompress it:

```sh
zstd -d --sparse puredarwin-full-2026.12.20261212.1945.24f0058-x86_64.img.zst -o puredarwin-2026.12.img
```

Please do not use pirated macOS installers or disk images. PureDarwin is the open
Darwin base this project builds on.

### Bring your own apps

macOS application bundles (Ghostty, Google Chrome, Microsoft Word, ...) are **not**
included, for copyright reasons. Download them yourself from their official
sources (for example Ghostty's GitHub releases or Google's Chrome for Testing) and
use copies you are licensed to use. The guest test scripts expect them under
`/Volumes/OpenMacLab/apps/...` inside the VM, or in `/Applications`.

### The SDK used to compile providers

The provider build scripts link against a "sysroot" of PureDarwin's own libraries
and headers (`usr/lib/*.dylib`, `System/Library/Frameworks/*`). In the original
workspace this was a directory `sdk/` extracted from the PureDarwin 2026.12 image.
To recreate it, extract those two trees from the ext4 root partition of your
decompressed image with `debugfs` (from `e2fsprogs`) into a directory of your
choice, then point the scripts at it with `OPENMAC_SDK=/path/to/sdk`.
The SDK is not redistributed here.

## 4. Directory map of `compatibility/0.14/`

```
compatibility/0.14/
├── README.md                  Original 0.14 checkpoint notes
├── TRY_IT.md                  This guide
├── evidence/                  Small QEMU screenshots and serial logs
├── providers/
│   ├── AppKitRuntimeFixes.m   AppKit runtime selector/class fixes (built as libOpenMacAppKitStatusItemFix.dylib)
│   ├── OMWSystemMinimal.c     Minimal libOMW_System replacement (does not shadow libSystem)
│   ├── runtime/               Shared runtime providers (CoreGraphics, ImageIO, OpenGL, Accelerate, ...)
│   ├── chrome/                Chrome providers (login, HIServices, ViewBridge, CoreMedia audio compat)
│   ├── chrome-runtime-fixes/  AppKit compat, sandbox-extension compat, SkyLight; RUNTIME-FIXES.md
│   ├── ghostty/               Ghostty providers, Swift shim generator, validators, audit data
│   └── word/                  Word providers (libOMW_*), Swift ABI shims, build script
│       └── swift-real/        Real Swift 6.3.3 implementations of Word's Swift symbols
├── hardware/mt7902/
│   ├── driver-src/            Portable MT7902 core, IOKit controller, fbsdkpi port blueprint
│   ├── src-build/             fbsdkpi/mt76 port glue + shim-include/ (see its README)
│   ├── patches/               mt76-puredarwin.patch (apply to openwrt/mt76 @ ddead0a)
│   ├── manifest-mt7902.json   Build manifest of the driver (paths are informational)
│   └── docs/                  MT7902 driver report
├── scripts/runners/           Snapshot builder, fast VM runner, per-run Ghostty/Word/Chrome runners, guest probes
└── tools/                     Overlay merge, VM staging, overlay verification
```

**Clean-room framework audit:** [`apple-compat-audit/`](apple-compat-audit/) holds `FRAMEWORK_MATRIX.md`, the stub generator `gen_framework_stub.py`, specs and generated sources for the 72 frameworks missing from PureDarwin 2026.12, 6 thin-framework companions, `NEXT_WAVE_TARGETS.md` and `OVERLAY_NOTES.md`.
Rebuild the stub dylibs locally with `./build_all.sh`; `_PhotosUI_SwiftUI` needs a local `PhotosUI` binary to link, and four large generated JSON inventories were left out (see `apple-compat-audit/SKIPPED_LARGE_INVENTORIES.txt`). None of these stubs has been loaded in QEMU yet.

## 5. Build the providers

```sh
git clone -b fix/chrome-word-compat https://github.com/dayhrrr/OpenMacOS.git
cd OpenMacOS
export OPENMAC_SDK=/path/to/sdk        # PureDarwin libraries/headers, see section 3

cd compatibility/0.14
bash providers/runtime/build-runtime-providers.sh
bash providers/chrome/build-chrome-providers.sh
bash providers/chrome-runtime-fixes/build-runtime-fixes.sh
bash providers/ghostty/build-ghostty-providers.sh
bash providers/word/build-word-providers.sh
```

Each script writes its output (`out/`, `obj/`, `work/`) next to itself inside the
checkout; these directories are ignored by `.gitignore`. Each build also writes an
OpenMac manifest (`manifest-fragment.json` or `manifest-runtime-fixes.json`) listing
every output file and its install target.

These five builds were re-run successfully from a clean copy of this branch on
December 23, 2026 with `clang-19`/`ld64.lld-19` and the PureDarwin 2026.12 SDK.

### Environment variables

The scripts were written for the original author's directories. They now accept
overrides, and the defaults keep that original layout working:

| Variable | Default | Meaning |
| --- | --- | --- |
| `OPENMAC_SDK` | `$OPENMAC_WORK/sdk` | PureDarwin SDK/sysroot used to compile and link |
| `OPENMAC_WORK` | `/workspace/openmacos-work` | Scratch/work directory (VM images, snapshots, hot deltas, logs) |
| `OPENMAC_REPO` | this checkout's root | Where `compatibility/0.9/Source/Sources/append-reexport.py` and `availability-compat.h` live |
| `OPENMAC_LOGS` | `/workspace/openmacos-logs` | VM runner logs |
| `OPENMAC_CHROME_DIR`, `OPENMAC_RUNTIME_FIXES_DIR`, `OPENMAC_GHOSTTY_DIR`, `OPENMAC_WORD_DIR` | the script's own directory | Provider source directories (both the repository layout and the original `parallel-*` layout are detected) |
| `SWIFT_TOOLCHAIN_DIR`, `SWIFT_FRONTEND`, `SWIFT_DARWIN_RESOURCES` | `providers/word/swift-real/toolchain` | Swift 6.3.3 toolchain for `swift-real` |
| `PUREDARWIN_SRC`, `PUREDARWIN_SDK` | unset / `$OPENMAC_WORK/sdk` | PureDarwin source/SDK for the MT7902 driver |
| `MT7902_FW_DIR` | original author path | Directory holding the MT7902 firmware blobs for `verify_real_fw` |

Build scripts and the main VM/merge/staging tools use these variables. Some
analysis-only audit scripts (`providers/*/audit/*.py`, `providers/word/audit_word.py`,
`providers/ghostty/validate-*.py`) still contain the original `/workspace/...`
paths; edit those paths or pass explicit arguments before using them elsewhere.

## 6. Optional pieces

- **Real Swift providers (`providers/word/swift-real/`)**: needs the Swift 6.3.3
  toolchain (`swift-frontend`) and the Darwin resource directory (stdlib
  `.swiftmodule`s), which are not redistributed here. It also copies prebuilt
  `libsqlite3.dylib` (SQLite 3.47.2) and `libxml2.2.dylib` (libxml2 2.13.5) from
  `providers/word/out/`; build those from the upstream SQLite and libxml2 sources
  for the Darwin target first.
- **PhotosUI**: `tools/merge_014.py` looks for the OpenMac 0.13 `PhotosUI` binary in
  the work directory. You can extract it from `builds/OpenMac-0.13-Test-Overlay.zip`
  in this repository (`OpenMac-0.13-Test-Overlay/overlay/payload/PhotosUI`).
- **MT7902 headers**: `hardware/mt7902/src-build/shim-include/` needs PureDarwin's
  `IONetworkingFamily` headers. Populate them with
  `setup_shim_includes.sh /path/to/PureDarwin` (see the README in that directory).
- **MT7902 mt76 sources**: clone <https://github.com/openwrt/mt76> at commit
  `ddead0a` and apply `hardware/mt7902/patches/mt76-puredarwin.patch`. The firmware
  blobs come from upstream `linux-firmware` and are not included.
- **MT7902 host unit tests**: `bash hardware/mt7902/driver-src/build-mt7902.sh`.

## Liquid Glass on the real desktop

The real OpenMacOS desktop draws app title bars with AppKit's `NSThemeFrame`. `providers/liquid-glass` redraws those title bars as Liquid Glass, so the wallpaper shows through real windows such as Terminal. The menu bar, Dock, and Finder also read `themes/LiquidGlass.plist`.

```sh
OPENMAC_SDK=/path/to/sdk bash compatibility/0.14/providers/liquid-glass/build-liquid-glass.sh
python3 compatibility/0.14/tools/install-liquid-glass.py puredarwin-2026.12.img puredarwin-liquid-glass.img
```

Boot the new image. AppKit loads the glass renderer, so Terminal and other real AppKit windows pick up the glass title bars on the next desktop session.

## 7. Running in QEMU

There is no one-command "boot everything" script yet. The flow used by the
developers is:

1. Build the providers (section 5) and merge them into one overlay with
   `tools/merge_014.py <output-overlay-dir>`. It reads the per-provider outputs from
   `$OPENMAC_WORK/parallel-*` (the original layout), so for a fresh clone you will
   need to arrange the build outputs there or adjust those paths.
2. Stage the overlay into a copy of the PureDarwin image with
   `tools/stage_puredarwin.py` or `tools/stage-pd-vm.py` (both take the base image and
   an output path; pass `--probe-script` if you want a guest probe installed).
3. Boot with `qemu-system-x86_64` using OVMF UEFI, or use the fast snapshot flow:
   `scripts/runners/build_snapshot_014.py` creates a `desktop-ready` snapshot and
   `scripts/runners/fast_vm_014.py <run_name> <guest-script.sh>` restores it and
   injects a hot-plug disk with the test script.

The per-run scripts in `scripts/runners/` (`run-word-r36.sh`,
`run_word_r36_interactive.py`, `run-ghostty-r41.sh`, ...) are kept as a record of each
test iteration. They expect `snap-014/`, `fixtures-shared.ext4`, `hot-delta-*`
overlays and your app bundles inside `$OPENMAC_WORK`, none of which are in the
repository. Treat them as reference material rather than turnkey launchers.

**Honest limitation:** a fresh clone gives you all the source needed to rebuild the
compatibility libraries, but reproducing the exact VM runs also requires the
PureDarwin image, the extracted SDK, a fixtures disk with your own app bundles,
and the locally built overlay/snapshot files.

## 8. Current status (December 23, 2026)

| Application | Status | Evidence / caveats |
| --- | --- | --- |
| **Ghostty 1.4.0** | **Verified**: shell works and a second tab opens (`fast-ghostty-r41`, alive 165 s, zero crashes). | `evidence/r41-ghostty-echo.png`, `evidence/r41-ghostty-tab2.png`. Caveats: no visible tab bar strip, minor title-bar byte glitches, switching back to the first tab untested. |
| **Google Chrome for Testing 158** | Rendered the local test page showing `42` (`r10`, in-process NetworkService, `-nic none`). | `evidence/r10-chrome-t80.png`. Live online browsing is **unverified**. |
| **Microsoft Word 16.106** | **Active bring-up.** `r36` stayed alive for 420 s with zero crashes, exceptions or unrecognized selectors, and the main layout expanded (1120x720 root stack, split view, ribbon, message bar, status bar). | `evidence/r33-word-t300.png` is from an earlier run. Currently being fixed: `CUIRibbonTabBarView` growing to a 10002 px height, and a `NaN` width in `WDFlipView` that collapses the document layers to 0x0. Word does not paint its document yet. |
| **MT7902 Wi-Fi kext** | Source committed; parked until the Word/Chrome boot work is done. | Needs building inside PureDarwin's kernel build and **physical testing on an Acer Aspire A315-24P**. Not tested on hardware. |

## 9. Why aren't `.app`, `.dylib`, `.kext`, or `.img` files in this repo?

- **Copyright:** macOS apps and Apple frameworks are proprietary. This repository
  only contains clean-room compatibility source written for OpenMac, never Apple's
  or other vendors' binaries.
- **GitHub limits:** GitHub rejects files over 100 MB, and VM images are several GB.
- **Reproducibility:** compiled `.dylib`/`.kext` outputs depend on the exact
  PureDarwin SDK they were linked against, so the clean workflow is to rebuild them
  from the sources here (section 5) against your own PureDarwin 2026.12 image.
- Build outputs are ignored by the top-level `.gitignore`.

## 10. PureDarwin integration invariants

These rules kept later runs from regressing earlier fixes. Keep them when changing
the overlay:

1. **Never overwrite PureDarwin 2026.12's native** `libSystem.B.dylib`, `CoreMedia`,
   `CoreML`, `MetricKit`, or `SecurityInterface` with older OpenMac copies. Extend them
   by chaining companion dylibs instead. In particular, the full Word
   `libOMW_System.dylib` shadows `_vm_page_mask` in `libSystem.B.dylib` and crashes
   Chrome; use the minimal `providers/OMWSystemMinimal.c` instead.
2. **`libOpenMacSandboxExtCompat.dylib` must be the first load command (index 0)** of
   the patched `libSystem.B.dylib`, ahead of `libsystem_c.dylib`, so its sandbox
   extension symbols win.
3. **`libOpenMacGhosttySwiftUI.dylib` is attached with `LC_REEXPORT_DYLIB`** to
   PureDarwin's `SwiftUI`, and the SwiftUI export trie is patched by
   `providers/ghostty/patch-swiftui-vtable-export.py`.
4. **`objc_msgSend_stret` ABI:** on x86_64, methods that return structs must go
   through `objc_msgSend_stret`. Call them with a real Objective-C message send so
   clang emits the right call; a plain `objc_msgSend` returns garbage.
5. **`hot-delta-*/manifest.json` format:** a JSON object
   `{"format": 1, "files": [{"file": "<name in payload/>", "target": "<absolute guest path>"}, ...]}`.
   `sha256` and `previous` fields are optional; `previous` records the hash of the
   file being replaced.
