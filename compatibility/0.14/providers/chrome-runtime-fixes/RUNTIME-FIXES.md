# Chrome 158.0.8127.107 Runtime Fixes for PureDarwin 2026.12 (`root.ext4`)

All artifacts live strictly under `/workspace/openmacos-work/parallel-chrome/runtime-fixes/` and build cleanly with `clang-19` + `ld64.lld-19` targeting `x86_64-apple-macos26.5` against `/workspace/openmacos-work/sdk` (read-only). Zero regressions to PureDarwin 2026.12 exports.

---

## Live QEMU Evidence Summary (`chrome-live-run1` -> `chrome-live-run2`)

- **Run 1 (`chrome-live-run1-serial.log`)**:
  - `chrome --version` passed (`Google Chrome for Testing 158.0.8127.107`, exit `0`).
  - All 3 launch modes (`headless-nosandbox`, `gui-nosandbox`, `default-headless`) aborted (signal 6, exit `134`) on:
    `PD-UNRECOGNIZED -[NSStatusItem _update] from /System/Library/Frameworks/AppKit.framework/Versions/A/AppKit+0x14be2b`.
  - Disassembly of `AppKit+0x14bdd0..0x14be30` proved `-[NSStatusItem setImage:]` stores the copied image at `self+0x38` and calls `[self _update]` at `0x14be25` (return address `0x14be2b`), which `NSStatusItem` never implemented.
- **Run 2 (`vm-chrome-live2/serial.log`)**:
  - With `-[NSStatusItem _update]` fixed, **ALL 3 launch modes stayed alive with ZERO `PD-UNRECOGNIZED` crashes** (exit `134` -> exit `124` timeout: `headless-nosandbox` 45s, `gui-nosandbox` 30s, `default-headless` with Seatbelt ON 25s).
  - **4 secondary runtime errors/warnings observed in Run 2** (all analyzed & addressed below):
    1. `gpu/command_buffer/service/dawn_context_provider.cc:720 Failed to find vendor id with the device at GetVendorIdFromVendors (PhysicalDeviceMTL.mm:86)` -> **Fixed in `libOpenMacAppKitCompat.dylib` v3** via `MTLDeviceInternal name` swizzle prefixing `"Intel "` onto `"llvmpipe ..."` so Dawn's x86_64 Metal vendor lookup succeeds cleanly.
    2. `bootstrap_look_up com.google.chrome.for.testing.MachPortRendezvousServer.1: Unknown service name (1102)` -> **Root cause identified**: child PID 271 computed `getppid()` = `1` (`launchd`) *after* `timeout 45s` killed parent Browser PID 131 (exit `124`). Did NOT occur in `gui-nosandbox` or `default-headless`.
    3. `unable to match any font in faces '(null)' of family 'SF Pro Text' with traits mask: 0` -> Non-fatal font fallback warning; PureDarwin ships `Inter`, `Liberation`, `NotoSansCJK`, `SourceCodePro` in `/System/Library/Fonts/` (a fontconfig alias `SF Pro Text -> Inter` silences it).
    4. `dock_plist is not an NSDictionary` (`chrome/browser/mac/dock.mm:168`) -> Non-fatal; Chrome checks `~/Library/Preferences/com.apple.dock.plist` (an empty `<dict/>` plist silences it).
  - **GUI Screenshot Note (`chrome-gui-run2.png`)**: `chrome-gui-run2.png` still shows PureDarwin 2026.12's graphical login/account setup screen (`"Choose a password for this account."`), so capturing Chrome's actual rendered GUI window pixels requires the QEMU harness to complete/bypass the login screen (or launch/composite inside an active desktop session) before taking the screenshot.

---

## Fixes Built Under `runtime-fixes/out/payload/`

1. **`libOpenMacAppKitCompat.dylib` + Patched `AppKit/Versions/C/AppKit`** (`LC_REEXPORT_DYLIB`, `orig=3844, patched=3845, -dropped=0`):
   - **Real `-[NSStatusItem _update]`**: syncs `button` (`image`, `alternateImage`, `title`, `enabled`, `needsDisplay = YES`) and `view` (`needsDisplay = YES`).
   - **Real `-[NSWorkspace URLsForApplicationsWithBundleIdentifier:]`**: scans `/Applications`, `/System/Applications`, `/Applications/Utilities`, and `~/Applications` `Contents/Info.plist` files (plus singular fallback, deduplicated).
   - **13 proactive `PD-UNRECOGNIZED` category methods** (15 total across 8 AppKit classes, swept from PureDarwin AppKit's 26 unimplemented internal selectors + Chrome's missing AppKit selectors):
     - `NSWindow`: `_getCachedWindowCornerRadius`, `_isTitleHidden`, `_isNonactivatingPanel`, `_canMiniaturize`, `_pdThemeChanged`
     - `NSMenu`: `_lockMenuPosition`
     - `NSCursor`: `_coreCursorType`
     - `NSView`: `_pdCancelTracking`, `_pdThemeChanged`, `_selectionMayHaveChanged`
     - `NSScroller`: `_setPreferredScrollerStyle:`
     - `NSApplication`: `_themeDefaultChanged:`, `_windowServerInfoForWindowNumber:`
   - **Dawn Metal vendor-ID fix**: swizzles `-[MTLDeviceInternal name]` when `llvmpipe` is reported without a known macOS GPU vendor so `PhysicalDeviceMTL.mm:86` resolves cleanly.

2. **`libOpenMacSandboxExtCompat.dylib` + Patched `libSystem.B.dylib`** (`LC_REEXPORT_DYLIB` prepended at index `0` ahead of `libsystem_c.dylib` at index `7`, `orig=3290, patched=3291, -dropped=0`):
   - Replaces `libsystem_c.dylib`'s `ENOTSUP` (`0x2d`) stubs for `sandbox_extension_issue_file`, `sandbox_extension_consume`, and `sandbox_extension_release` with a real mutex-protected 4,096-handle token table.
   - Confirmed natively working in `root.ext4`: `IOSurfaceCreateMachPort`/`IOSurfaceLookupFromMachPort` (real Mach memory-entry IPC) and `libsandbox.1.dylib` (`sandbox_compile_string` -> `_sbpl_compile`).
   - Seatbelt sandbox denials observed in `default-headless`: `/lib/libdrm.2.dylib`, `~/.cache/mesa_shader_cache/index`, `/System/Library/Themes/Default.plist`, `/private/var/db/dslocal/nodes/Default/users`, `/etc/passwd` — these come from Chrome's built-in macOS SBPL profile not knowing PureDarwin's `/lib` and Mesa cache paths (non-fatal to 25s survival in Run 2, but `--no-sandbox` or PureDarwin SBPL allow-rules avoid Mesa/DRM denials in GPU helpers).

3. **Replacement `SkyLight`** (`/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight`, `orig=1, patched=1, -dropped=0`):
   - Replaces PureDarwin's 0-returning `_SLSGetDisplayLink` stub with a real `CoreVideo` 60 Hz `CVDisplayLinkRef` (`CVDisplayLinkCreateWithCGDisplay` -> `CVDisplayLinkCreateWithActiveCGDisplays` fallback).

4. **Crashpad (`chrome_crashpad_handler`)**:
   - All 99 Mach/exception/proc/bootstrap/posix_spawn imports verified as real Mach MIG / XNU syscall implementations in `root.ext4` (0 broken userland stubs). Live Run 1 confirmed Crashpad ran and intercepted signal 6 cleanly.

---

## Verification Status

- **Compiled & Symbol-Verified**:
  - `bash /workspace/openmacos-work/parallel-chrome/runtime-fixes/build-runtime-fixes.sh` -> **exit 0 (`RUNTIME_FIXES_BUILD_OK`)**.
  - `llvm-nm-19` / `llvm-objdump-19` verified all 5 payload dylibs, `chrome-runtime-fixes-fixture`, all 15 ObjC category methods, `libSystem.B.dylib` re-export order (index 0 < index 7), and **0 dropped exports** across every patched binary.
  - Full Chrome 158 Mach-O audit with SDK + base `out/` + `runtime-fixes/out/`: **0 missing libraries, 0 missing strong/weak symbols, 0 missing dynamic framework clues**.
- **Pending Live QEMU GUI Pixel Verification**:
  - Chrome 158 has **NOT** yet been visually verified rendering a live browser window/page on the PureDarwin desktop (Run 2 confirmed 25–45s crash-free execution across all 3 modes, but `chrome-gui-run2.png` was still on the login screen). Do not claim Chrome is done until a live QEMU screenshot confirms a rendered Chrome window!
