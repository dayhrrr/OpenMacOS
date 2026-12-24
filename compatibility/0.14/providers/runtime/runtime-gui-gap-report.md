# OpenMacOS / PureDarwin 2026.12 — Shared Runtime, GUI Stack & Mach-O Tooling Gap Report

Generated: 2026-12-23 (UTC-5)  
Owner directory: `/workspace/openmacos-work/parallel-runtime/`  
Base image audited (read-only): `/workspace/openmacos-work/puredarwin-2026.12.img` (`root.ext4`) and `/workspace/openmacos-work/sdk/`

---

## 1. Executive Summary & Critical Discoveries

1. **Base image provenance (`puredarwin-2026.12.img`)**:
   - `SystemVersion.plist`: **PureDarwin 2026.12**, `ProductVersion = 26.5`, `ProductBuildVersion = 25F74`, Darwin x86_64.
   - **Newer than OpenMac 0.11/0.12/0.13**: It already includes `CoreMedia` (with `_CMAudioFormatDescriptionGetStreamBasicDescription`), `MetricKit.framework`, `libswiftRegexBuilder.dylib`, `CoreBluetooth`, `Photos`, `Speech`, `CoreML`, `MediaAccessibility`, `CallKit`, `CryptoTokenKit`, `CoreMediaIO`, and `libsystem_resolv.dylib` inside `libSystem.B.dylib`.
   - **DO NOT overwrite PureDarwin 2026.12's `libSystem.B.dylib` or `CoreML` with OpenMac 0.13's copies** — 0.13 was built against an older OpenMac 0.12 image and regresses 19 strong Chrome imports and 4 weak CoreML classes.
2. **GPT geometry incompatibility with legacy `compatibility/0.11/stage-vm.py`**:
   - `puredarwin-2026.12.img` size is `2,079,326,208` bytes:
     - Part 0: `EFI System Partition` — start `1,048,576` (1 MiB), size `62,914,560` (60 MiB)
     - Part 1: `Darwin ext4 Root` — start `63,963,136` (**61 MiB**), size `2,014,314,496` (**1921 MiB**), ext4 magic `0x53ef`
   - Legacy `compatibility/0.11/stage-vm.py` hardcodes `ROOT_START = 65 MiB`, `ROOT_SIZE = 6144 MiB`, a 32-file manifest limit, and rejects `/System/Library/PrivateFrameworks/`.
   - **Solved**: `tools/stage_puredarwin.py` parses GPT dynamically, lifts the 32-file cap, permits `PrivateFrameworks`/`/etc/`, and adds `--fast-argon` (cuts 30s off every QEMU boot).
3. **Static `dyld` verification results (`tools/verify_overlay.py`)**:
   - **Google Chrome for Testing 158.0.8127.107** (147 transitive x86_64 Mach-O images, 2,692 imports in Chrome Framework): **P0 = 0, P1 = 0, P2 = 0, P3 = 0** on PureDarwin 2026.12. All remaining Chrome blockers are **runtime** (AppKit selector `-[NSWorkspace URLsForApplicationsWithBundleIdentifier:]`, sandbox/Mach/IOSurface IPC, SkyLight/CVDisplayLink/compositor, Crashpad Mach exceptions — being fixed by `parallel-chrome`).
   - **Microsoft Word 16.115.3** (209 transitive x86_64 Mach-O images):
     - Baseline on PureDarwin 2026.12: **P0 = 6 missing OS libs**, **P1 = 229 missing strong symbols (13 ObjC classes/metaclasses)** across 17 frameworks, P2 = 5 weak Swift overlay libs, P3 = 47 weak symbols.
     - After applying `parallel-runtime`'s 8 shared C/ObjC providers (`out/manifest-fragment.json`): **P1 reduced 229 -> 197 (-32 symbols)**, **ALL 13/13 missing ObjC classes/metaclasses eliminated (13 -> 0)**, and **7 frameworks cleared to 0 missing symbols** (`CoreGraphics`, `ImageIO`, `OpenGL`, `Accelerate`, `CFNetwork`, `CoreServices`, `MetalPerformanceShaders`). Remaining 197 P1 symbols are almost entirely Swift/SwiftUI/Accessibility ABI symbols + 2 WebKit constants, plus the 6 P0 libs (`libsqlite3.dylib`, `libxml2.2.dylib`, `libcurl.4.dylib`, `CoreTransferable`, `PhotosUI`, `_StoreKit_SwiftUI`).

---

## 2. Existing PureDarwin 2026.12 Display, Graphics, IPC & Runtime Stack (Verified from `root.ext4`)

| Subsystem | Present in `root.ext4` | Exact Implementation / Notes |
| --- | --- | --- |
| **Display Server / Compositor** | **Argon** (`/bin/neuswc` + `pdwm`) | Wayland compositor started by `org.puredarwin.argon.plist` -> `/usr/libexec/argon-session` under `/usr/libexec/gui-session`. Socket: `XDG_RUNTIME_DIR=/var/run/user/0`, `WAYLAND_DISPLAY=wayland-0`. Desktop shell (`/usr/libexec/pd-user-session`): `Dock.app`, `pddecor.app`, `MenuBar.app`, `Finder.app`, `Terminal.app`. Note: **FMGFS** in `archive/PureDarwin-FMGFS-*` is a Zstd compressed archive format, not the display server. |
| **WindowServer / AppKit** | `AppKit.framework/Versions/C/AppKit` (4 KB umbrella) -> `Versions/A/AppKit` (3.98 MB) + `libswiftAppKit.dylib`; `/usr/lib/libWindowServer.dylib` (1.07 MB) | `libWindowServer.dylib` links `libwayland-client.0.dylib` and `libwayland-cursor.0.dylib`. This is how **Keka**, **Itsycal**, and **Firefox 161.0** rendered native Cocoa windows on Argon/Wayland. |
| **CoreGraphics / 2D** | `CoreGraphics` -> symlink to `/usr/lib/libCoreGraphicsObjC.dylib` -> `Onyx2D.framework` + `libfreetype.6.20.6.dylib` | Cocotron-derived 2D rasterizer. Missing 3 C APIs (`CGColorSpaceCreateIndexed`, `CGPathCreateCopyByDashingPath`, `CGPathCreateCopyByStrokingPath`) — **now provided by `parallel-runtime`**. |
| **SkyLight (Private)** | `/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight` (4,216 B) | **Minimal stub**: exports only `_SLSGetDisplayLink`. Modern Chromium/AppKit apps dynamically `dlsym` `SLS*` / `CGS*` symbols at runtime (handled by `parallel-chrome`). |
| **CoreText / Fonts** | `CoreText.framework` (1.57 MB) linking `libfreetype`, `libfontconfig`, `libicucore`, `libicuuc.76.1` | `/System/Library/Fonts/` has `CourierPrime`, `Inter`, `Liberation`, `NotoEmoji`, `NotoSansCJK`, `SourceCodePro`, `Supplemental`, `SymbolsNerdFont`, `TeXGyre`. |
| **QuartzCore (CoreAnimation)** | `QuartzCore.framework` (265 KB) | Links `OpenGL`, `CoreVideo`, `CoreText`, `libCoreGraphicsObjC`, `Onyx2D`, `libGL.1.dylib`. |
| **OpenGL / EGL / GLES** | `OpenGL.framework` (48 KB, re-exports `libGL.1.dylib`, `libGLU.1.dylib`); `libEGL.1.dylib`, `libGLESv2.2.dylib`, `/usr/lib/pd-i915-mesa` | **Verified live in QEMU**: `pdgltri` booted and rendered via **EGL 1.5 / OpenGL ES 3.2 / Mesa 26.1.6 `llvmpipe (LLVM 21.1.8, 256 bits)`**, reading back exact triangle pixels (`centre ff8800ff, corner 0000ffff, glGetError 0x0`). |
| **Metal / Vulkan** | `Metal.framework` (1.58 MB), `MetalKit`, `MetalPerformanceShaders`, `/usr/libexec/mtlcompilerd` (`com.apple.MTLCompilerService`), `mslc`, `libvulkan.1.4.341.dylib`, `libvulkan_lvp.dylib` (LLVMpipe software Vulkan) | Metal translates shaders via SPIRV-Cross + LLVM 21.1.8 to Vulkan (software fallback via `libvulkan_lvp.dylib`). `/usr/local/bin/` includes working Metal test binaries (`metal-appkit-triangle`, `metal-iosurface-test`, `pdvktri`). |
| **IOSurface** | `IOSurface.framework` (24 KB, 50+ exports) + `/usr/libexec/iosurfaced` (`org.puredarwin.iosurfaced`) | Implements `IOSurfaceCreate`, `Lock`/`Unlock`, `CreateMachPort`, `LookupFromMachPort`, `IOSurfacePDCopyDMABuf`. |
| **Mach IPC / LaunchDaemons** | `launchd`, `notifyd`, `configd`, `mDNSResponder`, `secd`, `trustd`, `coreaudiod`, `diskarbitrationd`, `dbus`, `pdaccountsd`, `pdauthd`, `crashreporterd`, `iosurfaced`, `mtlcompilerd` | All present in `/System/Library/LaunchDaemons/`. `libSystem.B.dylib` re-exports `libxpc.dylib`, `libsystem_sandbox.dylib`, `libsystem_resolv.dylib`, `libsystem_notify.dylib`, `libdispatch.dylib`. |
| **TLS / CA Roots** | `/etc/ssl/cert.pem` (460 KB) + `/etc/ssl/certs/ca-certificates.crt` + `com.apple.trustd` | Present in `root.ext4`. |
| **ObjC & Swift Runtime** | `/usr/lib/libobjc.A.dylib` (367 KB, Apple non-fragile ObjC2 ABI: `objc_msgSend`, `objc_alloc`, `objc_opt_class`, `objc_loadClassref`); `/usr/lib/swift/*.dylib` (43 dylibs incl. `libswiftCore`, `libswift_Concurrency`, `libswiftRegexBuilder`) | `dyld` is `/usr/lib/dyld` (1.57 MB). Unsigned dylibs load without code-signature rejection (`csr-active-config=0x23`). |

---

## 3. Host Box Toolchain Inventory (Verified)

| Tool | Exact Path | Version / Notes |
| --- | --- | --- |
| C / ObjC / C++ compiler | `/usr/bin/clang-19`, `/usr/bin/clang++-19` | Debian clang 19.1.7 (supports `-target x86_64-apple-macos26.5 -fblocks -fobjc-arc`) |
| Mach-O Linker | `/usr/bin/ld64.lld-19` | Debian LLD 19.1.7 (use `-arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains`) |
| Mach-O Inspection | `/usr/bin/llvm-nm-19`, `llvm-objdump-19`, `llvm-readobj-19`, `llvm-otool-19`, `llvm-lipo-19`, `llvm-install-name-tool-19` | LLVM 19.1.7 |
| QEMU | `/usr/bin/qemu-system-x86_64` | QEMU 10.0.13 (**TCG only** — `/dev/kvm` is not present; host has 8 vCPUs, 15 GiB RAM) |
| UEFI Firmware (OVMF) | `/usr/share/OVMF/OVMF_CODE_4M.fd`, `/usr/share/OVMF/OVMF_VARS_4M.fd` | Installed natively on host |
| ext4 Staging | `/usr/sbin/debugfs`, `/usr/sbin/mke2fs` | e2fsprogs installed in `/usr/sbin` (note: not always in default non-root `PATH`, use full path) |
| Python + Imaging | `/usr/bin/python3` | Python 3.13.5 with `PIL` (Pillow) for PPM -> PNG screendump conversion & pixel assertions |
| **Missing on host** | `swift` / `swiftc` / `ldid` / `codesign` | **No Swift compiler on this Linux box** (cannot compile new `.swift` ABI shims natively; Swift mangled symbols must come from prebuilt Darwin Swift dylibs or C/asm ABI shims). Code signing is unnecessary because PureDarwin 2026.12 boots unsigned dylibs. |

---

## 4. Concrete Gaps Blocking Full Interactive Windows (Chrome 158, Word 16.115.3, Ghostty 1.4.0)

### Shared OS / GUI Runtime Gaps
1. **30-second Argon startup stall in QEMU (`/etc/neuswc.env`)**: `SWC_WAIT_HW_FB=30` stalls `neuswc` for 30s waiting for a hardware GPU driver framebuffer before falling back to UEFI GOP (`-vga std`). **Fixed** by `stage_puredarwin.py --fast-argon`.
2. **Serial console handoff (`boot-args.txt`)**: `puredarwin-2026.12.img` boots with `gopconsole=1` and without `serial=3`. Kernel logs go to the GOP framebuffer after EFI handoff; LaunchDaemons must log to `/dev/console` or a file on the writable disk/serial, or `boot-args.txt` on the EFI partition must add `serial=3`.
3. **Missing standard macOS `/usr/lib` C libraries** (needed by Word and general macOS apps):
   - `/usr/lib/libsqlite3.dylib` (6 referrers in Word)
   - `/usr/lib/libxml2.2.dylib` (3 referrers in Word)
   - `/usr/lib/libcurl.4.dylib` (1 referrer in Word)
4. **Shared C/ObjC Graphics & AppKit gaps** — **FIXED by `parallel-runtime/out/`**:
   - `CoreGraphics` (`CGColorSpaceCreateIndexed`, `CGPathCreateCopyByDashingPath`, `CGPathCreateCopyByStrokingPath`)
   - `ImageIO` (`CGImageSourceCreateIncremental`, `CGImageSourceUpdateData`)
   - `OpenGL` (`glTextureRangeAPPLE`)
   - `AppKit` (`NSDrawNinePartImage` + 6 ObjC classes: `NSMediaLibraryBrowserController`, `NSScrubberFlowLayout`, `NSTextAttachmentViewProvider`, `NSTextLayoutFragment`, `NSTextLineFragment`, `NSTextParagraph`)
   - `MetalPerformanceShaders` (`MPSImageAreaMax`, `MPSImageAreaMin`, `MPSImageBox`, `MPSImageConvolution`)
   - `Accelerate` (9 vImage + vBigNum functions)
   - `CFNetwork` (`CFReadStreamCreateForHTTPRequest`, `CFReadStreamCreateForStreamedHTTPRequest`)
   - `CoreServices` (`LSOpenFSRef`)

### App-Specific Runtime Blockers (Owned by Parallel Workers)
- **Chrome 158** (`parallel-chrome`):
  - Missing AppKit selector `-[NSWorkspace URLsForApplicationsWithBundleIdentifier:]` (runtime ObjC exception).
  - Sandbox (`sandbox_init_with_parameters`), Mach bootstrap/port registration, and `IOSurface` cross-process compositor handoff between Browser and GPU processes (use `--no-sandbox --disable-gpu-sandbox` first to isolate compositor, then tighten).
  - `SkyLight` (`SLS*`/`CGS*`) and `CVDisplayLink` / `CALayer` / `CAMetalLayer` frame pacing on Argon/Wayland + `llvmpipe`.
  - Crashpad Mach exception port handling.
- **Microsoft Word 16.115.3** (`parallel-word`):
  - 6 missing P0 libs: `libsqlite3.dylib`, `libxml2.2.dylib`, `libcurl.4.dylib`, `CoreTransferable`, `PhotosUI`, `_StoreKit_SwiftUI`.
  - 197 remaining P1 symbols (after `parallel-runtime`): 130 `SwiftUI`, 34 `AppKit` Swift `AttributeScopes`, 14 `Accessibility`, 8 `libswiftCoreGraphics`, 4 `Foundation`, 2 `StoreKit`, 2 `WebKit`, 1 `AppIntents`, 1 `libswiftQuartzCore`, 1 `libswiftUniformTypeIdentifiers`.
- **Ghostty 1.4.0** (`parallel-ghostty`):
  - Default titlebar requests a missing `SwiftUI` trait conformance (`RESULTS.md` / `0.11`); with reduced decorations, main thread stalled in allocator during SwiftUI view construction. Metal + PTY shell startup already verified on Darwin 25.5.0.

---

## 5. Verified Headless QEMU Staging, Boot & Window Verification Recipe

### Step 1: Merge overlays from parallel workers
```bash
python3 /workspace/openmacos-work/parallel-runtime/tools/merge_manifests.py \
  --force -o /tmp/merged-overlay \
  /workspace/openmacos-work/parallel-runtime/out/manifest-fragment.json \
  /workspace/openmacos-work/parallel-chrome/out/manifest-fragment.json \
  /workspace/openmacos-work/parallel-word/out/manifest-fragment.json
```
*(Note on `AppKit/Versions/C/AppKit`: if multiple workers append `LC_REEXPORT_DYLIB` to `AppKit`, chain `compatibility/0.9/Source/Sources/append-reexport.py` sequentially on PureDarwin 2026.12's `AppKit/Versions/C/AppKit` — it has 3,280 bytes of zeroed header padding, enough for ~40 re-exports.)*

### Step 2: Verify transitive closure BEFORE booting QEMU
```bash
python3 /workspace/openmacos-work/parallel-runtime/tools/verify_overlay.py \
  --sdk /workspace/openmacos-work/sdk \
  --ext4 /workspace/openmacos-work/root.ext4 \
  --overlay /tmp/merged-overlay \
  "/workspace/openmacos-work/chrome-158/chrome-mac-x64/Google Chrome for Testing.app" \
  "/workspace/openmacos-work/word-app/Microsoft Word.app"
```

### Step 3: Stage a disposable PureDarwin 2026.12 VM image (never mutates base image)
```bash
python3 /workspace/openmacos-work/parallel-runtime/tools/stage_puredarwin.py \
  /workspace/openmacos-work/puredarwin-2026.12.img /tmp/vm-stage \
  --overlay /tmp/merged-overlay \
  --fixtures /path/to/test-inputs \
  --probe-script /path/to/guest-probe.sh \
  --fast-argon
```

### Step 4: Boot headless QEMU + capture QMP framebuffer PNG
```bash
bash /workspace/openmacos-work/parallel-runtime/tools/run-headless-probe.sh \
  --image /tmp/vm-stage/boot.img \
  --fixtures /tmp/vm-stage/fixtures.ext4 \
  --work-dir /tmp/vm-run \
  --timeout 240 \
  --capture-after 60 \
  --stop-marker "OPENMAC_PROBE_COMPLETE"
```
- **Verified live on this box**: Booted `puredarwin-2026.12.img` under `qemu-system-x86_64 -machine q35,accel=tcg -cpu EPYC-Rome,check=off -smp 4 -m 4096 -vga std -display none -qmp unix:.../qmp.sock,server=on,wait=off`. At `t=60s`, QMP `screendump` captured `1280x800` RGB PNG (`out/vm-baseline-probe/screen-t60.png`) showing `launchd[1]`, `pdkext`, `pdauthd`, `pdaccountsd`, `PDSerialHID`, auto-login `user@puredarwin ~ %`, and `pdgltri` passing on Mesa 26.1.6 `llvmpipe`.
- **Verifying a window actually painted**: Compare captured PNG pixel stats (`non_black%`, `distinct_colors`, bounding-box diff vs idle Argon desktop) AND inspect the PNG visually.

---

## 6. Deliverables Inventory (`/workspace/openmacos-work/parallel-runtime/`)

- `runtime-gui-gap-report.md` — this report.
- `tools/verify_overlay.py` — fast pure-Python transitive x86_64 Mach-O verifier (Fat/Thin, `@rpath`/`@loader_path`/`@executable_path`, export trie + per-symbol re-exports, chained fixups + classic bind opcodes + symtab fallback, `--ext4` fallback, JSON + priority text report).
- `tools/merge_manifests.py` — collision-checking overlay manifest merger with SHA-256 verification and `merge-summary.json` provenance.
- `tools/stage_puredarwin.py` — GPT-aware PureDarwin 2026.12 stager (supports 61 MiB / 1921 MiB root, >32 files, `PrivateFrameworks`, `--fast-argon`).
- `tools/run-headless-probe.sh` — reusable headless QEMU + non-blocking QMP Unix-socket screendump + PIL PNG/pixel-stats harness.
- `providers/` — 8 C/ObjC shared provider sources + `build-runtime-providers.sh`.
- `out/` — 16 built x86_64 Mach-O binaries (8 `libOpenMacShared*.dylib` + 8 re-exporting framework shims), `manifest-fragment.json`, `puredarwin-2026.12-baseline.json`, `post-runtime-verify.json`, and `vm-baseline-probe/screen-t60.png`.
