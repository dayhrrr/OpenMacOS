# Google Chrome for Testing 158.0.8127.107 — Binary Audit & Compatibility Provider Report

## 1. Executive Summary

- **Target Bundle**: `/workspace/openmacos-work/chrome-158/chrome-mac-x64/Google Chrome for Testing.app` (Chrome 158.0.8127.107, x86_64)
- **Target Base OS**: PureDarwin 2026.12 (`/workspace/openmacos-work/root.ext4`, extracted to `/workspace/openmacos-work/sdk`)
- **Mach-O Binaries Audited**: **17 Chrome binaries** + **129 transitive system libraries** = **146 Mach-O files**
- **Static `dyld` Resolution against PureDarwin 2026.12 (`root.ext4`)**:
  - **Missing required libraries**: **0**
  - **Missing weak libraries**: **0**
  - **Missing strong symbols**: **0** (all 2,692 chained-fixup imports in `Google Chrome for Testing Framework` and all imports across all 16 helper/library Mach-O binaries resolve)
  - **Missing weak symbols**: **0**
  - **`_CMAudioFormatDescriptionGetStreamBasicDescription`**: **Already present** in `root.ext4`'s `/System/Library/Frameworks/CoreMedia.framework/Versions/A/CoreMedia` (real CoreFoundation-backed implementation storing the 40-byte `AudioStreamBasicDescription`).
- **Dynamic `dlopen` / PrivateFramework Gaps Found & Implemented (3 providers built & verified)**:
  1. `/System/Library/PrivateFrameworks/login.framework/Versions/A/login` (`SACScreenLockEnabled`, etc.)
  2. `/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices` (re-exports `ApplicationServices` so `dlopen` + `dlsym` of `AXUIElement*` / HIServices succeeds)
  3. `/System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge` (`NSRemoteView`, `NSRemoteViewController`, `NSViewBridge`)
- **Post-Overlay Audit Result**: **0 missing libraries, 0 missing strong symbols, 0 missing weak symbols, 0 missing dynamic framework clues.**
- **VM Execution Status**: **NOT YET EXECUTED IN QEMU** (handled by the VM integrator agent). Do not claim Chrome launches or renders a window until VM verification confirms it.

---

## 2. CRITICAL INTEGRATION WARNING: Legacy OpenMac 0.13 Overlay Regression

Applying the legacy `OpenMac-0.13-Test-Overlay` directly onto PureDarwin 2026.12 (`root.ext4`) **BREAKS Chrome 158**:

1. **`/usr/lib/libSystem.B.dylib`**:
   - `root.ext4` ships a **111 KB modular `libSystem.B.dylib`** that re-exports 23 `/usr/lib/system/*.dylib` sub-libraries (3,290 total exports).
   - OpenMac 0.13 ships a **4.1 MB monolithic `libSystem.B.dylib`** built against an older OpenMac 0.10/0.11 base (2,871 exports).
   - Overwriting `root.ext4`'s `libSystem.B.dylib` with 0.13's version **drops 447 symbols**, regressing **19 strong Chrome imports** and **2 weak Chrome imports**:
     - Strong (19): `_APP_SANDBOX_READ`, `_APP_SANDBOX_READ_WRITE`, `___atomic_load`, `___atomic_store`, `__dirhelper`, `__os_signpost_emit_with_name_impl`, `_responsibility_get_pid_responsible_for_pid`, `_sandbox_extension_consume`, `_sandbox_extension_issue_file`, `_sandbox_extension_release`, `_swap_linkedit_data_command`, `_swap_load_command`, `_swap_mach_header`, `_swap_mach_header_64`, `_swap_segment_command`, `_swap_segment_command_64`, `_swap_symtab_command`, `_vm_page_mask`, `_vm_page_shift`
     - Weak (2): `_posix_spawn_file_actions_addchdir`, `_voucher_mach_msg_set`
2. **`/System/Library/Frameworks/CoreML.framework/Versions/A/CoreML`**:
   - Overwriting `root.ext4`'s `CoreML` with 0.13's version **drops 8 symbols**, regressing **4 weak ObjC classes** Chrome references: `MLCPUComputeDevice`, `MLComputePlan`, `MLGPUComputeDevice`, `MLNeuralEngineComputeDevice`.
3. **Other 0.13 providers already superseded in `root.ext4`**: `CoreBluetooth` (+5 exports in `root.ext4`), `CoreWLAN` (+1), `Speech` (+2), `SecurityInterface` (+4), `libswiftRegexBuilder.dylib` (+19).
4. **Integrator Action**: Do **NOT** overwrite `root.ext4`'s `libSystem.B.dylib` or `CoreML` with 0.13's copies. If `libOpenMacResolver.dylib` is needed, re-export it from `root.ext4`'s own 111 KB `libSystem.B.dylib`.

---

## 3. All 17 Chrome Mach-O Binaries Audited

| # | Binary (relative to `Google Chrome for Testing.app/`) | Chained Imports | `nm -u` Undefs | Direct Deps |
|---|--------------------------------------------------------|----------------:|---------------:|------------:|
| 1 | `Contents/MacOS/Google Chrome for Testing` | 3 | 4 | 3 |
| 2 | `Contents/Frameworks/.../Google Chrome for Testing Framework` | 2,692 | 2,693 | 66 |
| 3 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper.app/.../Helper` | 59 | 60 | 2 |
| 4 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (GPU).app/.../Helper (GPU)` | 59 | 60 | 2 |
| 5 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Renderer).app/.../Helper (Renderer)` | 59 | 60 | 2 |
| 6 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Alerts).app/.../Helper (Alerts)` | 59 | 60 | 2 |
| 7 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Aperitif).app/...` | 3 | 4 | 4 |
| 8 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Aperitif GPU).app/...` | 3 | 4 | 4 |
| 9 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Aperitif Renderer).app/...` | 3 | 4 | 4 |
| 10 | `Contents/Frameworks/.../Helpers/Google Chrome for Testing Helper (Aperitif Alerts).app/...` | 3 | 4 | 4 |
| 11 | `Contents/Frameworks/.../Helpers/app_mode_loader` | 267 | 268 | 17 |
| 12 | `Contents/Frameworks/.../Helpers/chrome_crashpad_handler` | 359 | 359 | 15 |
| 13 | `Contents/Frameworks/.../Helpers/web_app_shortcut_copier` | 1 | 2 | 2 |
| 14 | `Contents/Frameworks/.../Libraries/libaperitif.dylib` | 58 | 59 | 2 |
| 15 | `Contents/Frameworks/.../Libraries/libvk_swiftshader.dylib` | 158 | 159 | 7 |
| 16 | `Contents/Frameworks/.../Libraries/libvulkan.dylib` | 67 | 68 | 2 |
| 17 | `Contents/Frameworks/.../Libraries/WidevineCdm/.../libwidevinecdm.dylib` | 0 (dyld_info) | 261 | 17 |

### Transitive Closure Verification
- Transitive closure across all 17 Chrome binaries includes **129 system libraries** (146 Mach-O files total).
- 7 transitive dependencies live outside `/workspace/openmacos-work/sdk` (`/lib/libdrm.2.dylib`, `/lib/libdrm_amdgpu.1.dylib`, `/usr/lib/libfontconfig.1.dylib`, `/usr/lib/libfreetype.6.20.6.dylib`, `/usr/local/lib/libglfw.3.dylib`, `/usr/lib/libwayland-client.0.dylib`, `/usr/lib/libwayland-cursor.0.dylib`); all 7 were verified via read-only `debugfs` to **exist inside `root.ext4`**.

---

## 4. ObjC Class, Selector & Dynamic Loading Audit

- **Imported ObjC Classes**: **260 classes across 32 frameworks** (including 69 `AppKit`, 39 `Foundation`, 23 `Metal`, 20 `CoreFoundation`, 13 `AuthenticationServices`, 10 `AVFoundation`, 10 `QuartzCore`, 9 `CoreML`, 8 `CFNetwork`, 8 `UserNotifications`, 7 `IOBluetooth`, 6 `ScreenCaptureKit`). All 260 resolve in `root.ext4`.
- **ObjC Selector Coverage**: Chrome Framework references **3,650** selectors in `__objc_selrefs` vs **14,882** selectors implemented across PureDarwin 2026.12's SDK frameworks.
  - Of 42 key macOS GUI/AppKit/QuartzCore/Foundation/UTType selectors checked, **41 are present** in `root.ext4`.
  - **1 missing selector identified**: `-[NSWorkspace URLsForApplicationsWithBundleIdentifier:]` (macOS 12+ AppKit method).
- **Dynamic `dlopen` Clues Found**:
  1. `/System/Library/PrivateFrameworks/login.framework/Versions/A/login` -> `SACScreenLockEnabled` (**Implemented**)
  2. `/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices` -> `AXUIElement*` (**Implemented via `LC_REEXPORT_DYLIB` of `ApplicationServices`**)
  3. `/System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge` -> `NSRemoteView` (**Implemented**)
  4. `/usr/lib/libstdc++.6.dylib` -> Legacy string check only; not linked or required (Chrome links `libc++.1.dylib`).

---

## 5. Compatibility Providers Built & Verification

All artifacts live under `/workspace/openmacos-work/parallel-chrome/`:

| Artifact | Target Overlay Path | Implementation Level | Verification |
|----------|---------------------|----------------------|--------------|
| `out/payload/login` | `/System/Library/PrivateFrameworks/login.framework/Versions/A/login` | Minimal safe C implementation (`SACScreenLockEnabled` -> 0, plus 5 `SAC*` helpers) | `llvm-nm-19` + `llvm-objdump-19` + linked into fixture |
| `out/payload/HIServices` | `/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices` | Real ABI pass-through via `LC_REEXPORT_DYLIB` to `ApplicationServices` | `llvm-objdump-19` confirms `LC_REEXPORT_DYLIB` + linked into fixture |
| `out/payload/ViewBridge` | `/System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge` | Minimal safe ObjC classes (`NSRemoteView`, `NSRemoteViewController`, `NSViewBridge`) | `llvm-nm-19` confirms ObjC class exports + linked into fixture |
| `out/libOpenMacCoreMediaAudioCompat.dylib` | *(Reference only — NOT in overlay manifest; `root.ext4` already has real `CoreMedia`)* | Real 40-byte `AudioStreamBasicDescription` ABI implementation | `llvm-nm-19` + `llvm-objdump-19` verified |
| `out/fixtures/chrome-providers-fixture` | *(Native x86_64 test binary)* | Links `login`, `HIServices`, `ViewBridge`, `CoreMedia`, `AppKit`, `Foundation` and verifies return values & 40-byte ASBD round-trip | Compiled & linked cleanly (`BUILD_OK`) |

---

## 6. Unverified Runtime Gaps (For VM Integrator & Runtime Testing)

Because static `dyld` symbol resolution is only the first gate, the following runtime areas remain **unverified until executed in QEMU**:

1. **Missing `AppKit` Selector**: `-[NSWorkspace URLsForApplicationsWithBundleIdentifier:]` is absent from `root.ext4`'s `AppKit`. If Chrome invokes it without a `respondsToSelector:` guard during startup or URL-handler registration, it will throw `NSInvalidArgumentException`. (Owned by the shared GUI/AppKit layer — recommend adding to `AppKit`'s `NSWorkspace` returning `@[]` or the matching app URL.)
2. **Multi-Process Sandbox & Mach IPC**:
   - `libsandbox.1.dylib` (`sandbox_compile_string`, `sandbox_create_params`, `sandbox_set_param`) and `libsystem_c.dylib` / `libsystem_sandbox.dylib` (`sandbox_check`, `sandbox_extension_issue_file/consume/release`, `__dirhelper`, `responsibility_get_pid_responsible_for_pid`) are all present in `root.ext4`.
   - Whether Chrome's Seatbelt sandbox profile compiles and allows renderer/GPU/network helper processes to communicate over Mach bootstrap ports (`bootstrap_check_in`, `bootstrap_look_up`, `IOSurfaceCreateMachPort` / `IOSurfaceLookupFromMachPort`) is **unverified**. Test both default flags and `--no-sandbox` to isolate sandbox vs IPC issues.
3. **GPU / Compositor / WindowServer Path**:
   - Chrome imports 38 `IOSurface`, 30 `Metal`, 21 `QuartzCore` (`CAContext`, `CALayerHost`, `CAMetalLayer`, `CAMetalDisplayLink`), 76 `CoreVideo`, 57 `VideoToolbox`, and 1 weak `SkyLight` (`_SLSGetDisplayLink`, which is a stub returning `0` in `root.ext4`) symbols.
   - PureDarwin's `Metal` links `libglfw.3.dylib` and `AppKit`/`libWindowServer.dylib` uses Wayland. Cross-process `CALayerHost` / `CAContext` remote layer hosting from Chrome's GPU process to the browser window is **unverified**. Test with `--disable-gpu` and `--use-gl=angle --use-angle=swiftshader --disable-gpu-sandbox` alongside default GPU flags.
4. **Crashpad & Helper Spawning**: `chrome_crashpad_handler` and the 4 main Helper `.app` bundles rely on `posix_spawn` + Mach exception ports; verify with `--disable-crash-reporter` if Crashpad blocks startup.
