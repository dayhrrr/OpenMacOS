# Ghostty 1.4.0 Terminal Window & Tab-Opening Audit & Fix Report

- **Target binary**: Official Ghostty 1.4.0 universal binary (`Ghostty.app/Contents/MacOS/ghostty`, x86_64 slice audited)
- **SHA-256**: `4b30ac9b049cdf9eb75b6d8c7764856c2b882de97c688dce8a1b80916b55271b` (exact match with repo checkpoints)
- **Workspace**: `/workspace/openmacos-work/parallel-ghostty/`

## Verification Honesty Matrix

| Stage | Status | Basis |
| --- | --- | --- |
| Repo checkpoints, logs & screenshots inspected | Verified | `compatibility/0.11/ghostty/`, `archive/*Ghostty*`, `docs/screenshots/ghostty-*.png` |
| Real Ghostty 1.4.0 Mach-O binary & NIBs inspected | Verified | `llvm-nm-19 -u -m`, `llvm-objdump-19`, `llvm-otool-19`, x86_64 disassembly of `TerminalWindow`, `TerminalController`, `TitlebarTabsTahoeTerminalWindow`, `AppDelegate` |
| Providers & fixture compiled and symbol-verified | Verified | `clang-19` + `ld64.lld-19` (`x86_64-apple-macos26.5`), verified with `llvm-nm-19` & `llvm-objdump-19` |
| Live QEMU VM execution (visible window/tab pixels) | **Not yet run** | Delegated to integrator agent after merging parallel overlays and wiring `LC_REEXPORT_DYLIB` |

---

## Exact Root Causes Why Opening a Terminal Window / Tab Fails

1. **`TerminalController.windowDidLoad()` (`0x1000c66a0`) calls missing AppKit tabbing APIs**:
   - Calls `+[NSWindow userTabbingPreference]` — **missing from base SDK AppKit AND missing from OpenMac 0.6 and 0.11**.
   - Calls `-[NSWindow tabGroup]` and `-[NSWindowTabGroup removeWindow:]` — missing from base SDK AppKit.
2. **`TerminalController.newTab(_:from:withBaseConfig:)` (`0x1000bd9e0`) fails on missing `NSWindowTabGroup` and tabbing selectors**:
   - `_OBJC_CLASS_$_NSWindowTabGroup` is a **strong missing dyld symbol** in base SDK AppKit.
   - Calls `tabGroup`, `addTabbedWindow:ordered:`, `removeWindow:`, `setSelectedWindow:`, `isTabBarVisible` (KVO-observed via `tabBarVisibleObservation`), `isOverviewVisible`, `mergeAllWindows:`, `moveTabToNewWindow:`, `toggleTabOverview:`, `selectNextTab:`, `selectPreviousTab:`.
3. **Default titlebar mode (`Terminal.nib`) fails in `TerminalWindow`**:
   - `TerminalWindow.syncWindowTitleAppearance(font:)` (`0x1000905c0`) calls `-[NSTextField sizeThatFits:]` — **missing from SDK AppKit**.
   - `TerminalWindow.awakeFromNib()` (`0x100091cf0`) and `TerminalWindow.title.setter` (`0x100094450`, `original+0x944fc`) call `-[NSWindow tab]` (`NSWindowTab`) — missing from base SDK AppKit.
4. **Tahoe titlebar-tabs mode (`TerminalTabsTitlebarTahoe.nib`) fails on macOS 26.5**:
   - `TitlebarTabsTahoeTerminalWindow.awakeFromNib()` (`0x100098950`) calls `-[NSToolbar centeredItemIdentifiers]` and `-[NSToolbar setCenteredItemIdentifiers:]` — **missing from SDK AppKit**.
   - This explains why `compatibility/0.11/guest-probe.sh` failed in default titlebar mode and fell back to `--macos-titlebar-style=hidden --window-decoration=none`.
5. **Additional guaranteed-missing system ObjC selectors in Ghostty 1.4.0**:
   - AppKit: `+[NSColor systemMintColor]`, `-[NSCell setTruncatesLastVisibleLine:]`, `-[NSScrollView setUsesPredominantAxisScrolling:]`, `-[NSView setAccessibilitySubrole:]`, `accessibilitySelectedText`, `accessibilityStringForRange:`, `-[NSWorkspace setIcon:forFile:options:]`, `Ghostty.AppDelegate initWithCoder:` (NIB unarchiver bridge).
   - Foundation: `-[NSMeasurementFormatter setUnitOptions:]` (plus missing `_OBJC_CLASS_$_NSMeasurementFormatter`), `-[NSItemProvider loadDataRepresentationForTypeIdentifier:completionHandler:]`, `+[NSMapTable weakToWeakObjectsMapTable]`, `-[NSFileManager homeDirectoryForCurrentUser]`, `classDescription`, `initWithCommandDescription:`.
6. **Base SDK (`root.ext4`) missing required framework & 138 strong dyld symbols**:
   - Missing required framework: `/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable` (10 symbols).
   - Missing strong symbols across 9 existing libraries: `AppKit` (1), `CoreGraphics` (6), `ApplicationServices` (3), `IOSurface` (1), `Foundation` (29), `AppIntents` (22), `SwiftUI` (57), `libswiftAppKit` (2), `libswiftCoreGraphics` (7). (Note: 5 `libSystem.B.dylib` symbols initially flagged by the 0.13 overlay wrapper are confirmed present in base SDK `libSystem.B.dylib`.)

---

## Blockers Cleared vs. Remaining

| Category | Before | Cleared | Remaining |
| --- | ---: | ---: | ---: |
| Required missing frameworks | 1 (`CoreTransferable`) | 1 | **0** |
| Strong missing dyld symbols (Ghostty 1.4.0) | 138 | 138 | **0** |
| Guaranteed-missing system ObjC selectors | 26 | 26 | **0** |
| Weak optional dyld symbols (4 weak Swift libs + 70 weak syms) | 74 | 0 (intentionally weak/optional) | 74 (optional) |

---

## Built Artifacts (`/workspace/openmacos-work/parallel-ghostty/out/`)

1. `libOpenMacGhosttyAppKit.dylib` (44 KB) — `NSWindowTab`, `NSWindowTabGroup` (with KVO `windows`/`selectedWindow`/`isTabBarVisible`/`isOverviewVisible`), full `NSWindow` tabbing + `+userTabbingPreference` + `+allowsAutomaticWindowTabbing`, `NSToolbar.centeredItemIdentifiers`, `NSControl`/`NSTextField.sizeThatFits:`, `NSCell.setTruncatesLastVisibleLine:`, `NSScrollView.setUsesPredominantAxisScrolling:`, `NSColor.systemMintColor`, `NSView` accessibility helpers, and `PDGhosttyNib` delegate/workspace-icon hooks.
2. `libOpenMacGhosttyFoundation.dylib` (37 KB) — `NSMeasurementFormatter` (`unitOptions`), `NSMapTable.weakToWeakObjectsMapTable` (autorelease-safe count), `NSFileManager.homeDirectoryForCurrentUser`, `NSItemProvider.loadDataRepresentationForTypeIdentifier:completionHandler:`, scripting fallbacks, and 28 Foundation Swift ABI shims.
3. `libOpenMacGhosttyGraphics.dylib` (18 KB) — `CGColorCreateGenericGrayGamma2_2`, 5 `CGS*` workspace/space/blur bridges, 3 `CoreDock*` functions, and `kIOSurfaceColorSpace`.
4. `libOpenMacGhosttySwiftOverlays.dylib` (18 KB) — Real implementations of `AppKit.NSApplicationMain`, `NSSound.beep()`, `CGColor.clear`, `CGContext.draw(_:in:byTiling:)`, plus `CGRect`/`CGSize` conformance descriptors.
5. `CoreTransferable` (9.7 KB) — `CoreTransferable.framework` Mach-O binary exporting all 10 required symbols.
6. `libOpenMacGhosttyAppIntents.dylib` (13 KB) — 22 AppIntents Swift ABI shims.
7. `libOpenMacGhosttySwiftUI.dylib` (15 KB) — 57 SwiftUI Swift ABI shims.
8. `login` (17 KB) — `/usr/bin/login` built from OpenMac 0.11 `SessionLogin.c` for Ghostty `io_exec` PTY shell attachment.
9. `ghostty-tab-window-fixture` (22 KB) — Native x86_64 Mach-O probe exercising `NSWindowTab`, `NSWindowTabGroup`, `+userTabbingPreference`, `NSToolbar.centeredItemIdentifiers`, `NSControl.sizeThatFits:`, `NSColor.systemMintColor`, and `CoreGraphics`/`CoreDock`/`IOSurface`.

---

## Integration Notes & Remaining VM-Side Risks

- **Zero-clobber wiring**: All 6 `libOpenMacGhostty*.dylib` files install into `/usr/lib/` with unique names. Wire them via `LC_REEXPORT_DYLIB` onto their respective frameworks (listed in `manifest-fragment.json -> reexport_wiring`) rather than overwriting frameworks modified by OpenMac 0.11 or `parallel-word`.
- **Flagged overlaps**:
  - `CoreTransferable` overlaps with `parallel-word/out/CoreTransferable` — merge or select the union of exports.
  - `login` overlaps with OpenMac 0.11 `compatibility/0.11/overlay/login`.
  - `AppKit`, `Foundation`, `CoreGraphics`, `ApplicationServices`, `AppIntents`, `SwiftUI` are also touched by OpenMac 0.11 and/or `parallel-word` — append `LC_REEXPORT_DYLIB` rather than replacing.
- **VM runtime verification still needed**:
  1. Run `ghostty-tab-window-fixture` inside QEMU first.
  2. Launch Ghostty 1.4.0 in QEMU with **default titlebar** (no `--macos-titlebar-style=hidden`) AND test opening a second tab (`Cmd+T` / `newTab:`), verifying visible terminal window rendering via `renderer.Metal` + `CVDisplayLink` + `/dev/ttysXXX` shell I/O.
  3. Keep OpenMac 0.11's `SwiftUI` `EdgeInsets` and `TransitionTraitKey` patches applied for SwiftUI-backed chrome (e.g. Tahoe titlebar items, Settings, Command Palette).


---

## Live QEMU Run (`vm-014-run3`) Diagnosis & Fixes Applied

### Live QEMU Observations (`/workspace/openmacos-work/vm-014-run3/serial.log`)
- `ghostty-tab-window-fixture`: **PASSED (exit 0)** (`+[NSWindow userTabbingPreference] = 1`, `NSWindowTabGroup` 2 tabs / `isTabBarVisible=1`, `CGS cid=1 sid=1 spaces=1 orient=2`).
- `ghostty --version`: **PASSED (exit 0)** (`Ghostty 1.4.0`, `renderer.Metal`, `kqueue`).
- `ghostty gui-window`: Passed dyld, `ghostty_app_new`, `config.ghostty` creation, and `MTLCreateSystemDefaultDevice()` (`AIRJITD: vulkan backend` on llvmpipe), then **exited with code `1`** before `created display link`.

### Root Causes of `gui-window` Exit Code `1`
1. **Why exit code `1` instead of SIGSEGV/SIGTRAP**: Ghostty embeds **Google Breakpad** (`google_breakpad::ExceptionHandler::WaitForMessage` / `WriteMinidumpWithException` at `0x100503ce5` / `0x100503876`), which intercepts Mach exceptions (`EXC_BAD_ACCESS` / `EXC_BAD_INSTRUCTION`) and calls `_exit(1)`.
2. **What `[ERROR] (null).(null)(0x102020000): unknown action action=43` is**: Non-fatal log from Ghostty's own `Ghostty.App.action(_:target:)` (`0x10013b500`) for an unhandled `ghostty_action_tag_e` enum value `43`; it returns `false` and does not exit.
3. **Actual crash sites on first SwiftUI window/view evaluation (`TerminalView.body` / `TerminalSplitLeaf.body` / `SurfaceWrapper.body` / `InspectableSurface.body`)**:
   - **Zeroed `QOMQ` opaque type descriptors & uninitialized `sret`**: `View.onDrop(of:delegate:)`, `View.focusedValue(_:_:)` (both overloads), `View.onMoveCommand(perform:)`, and `View.monospaced(_:)` previously had `.quad 0` for `QOMQ` and returned `0` without initializing `sret` (`%rax`). When `TerminalSplitLeaf.body` / `SurfaceWrapper.body` called `___swift_instantiateConcreteTypeFromMangledNameV2` on `QOMQ`, the Swift runtime faulted (`EXC_BAD_ACCESS` -> Breakpad `_exit(1)`).
   - **`NULL` `WritableKeyPath` from `ObservableObject.environmentStore`**: `TerminalView.body` stores the returned `WritableKeyPath` into `_EnvironmentKeyWritingModifier`; returning `0` faults on retain/subscript.
   - **Uninitialized `FocusedValue` storage**: `TerminalController.windowDidLoad()` calls `FocusedValue.init(_:)` with `sret` in `%rax`; not writing `%rdi` left `TerminalView`'s `FocusedValue` fields uninitialized.
   - **Broken config string reads**: `StringProtocol.lengthOfBytes(using:)` returned `0` (causing `ghostty_config_get` calls with `len=0`) and `String(cString:encoding:)` returned `0` (`nil`).
4. **`/usr/bin/login` compatibility (`vm-014-run1` finding)**: Original `SessionLogin.c` rejected PureDarwin console `getty` invocations without `-flp` and a command argument.

### Fixes Built & Verified (`/workspace/openmacos-work/parallel-ghostty/out/`)
- **`libOpenMacGhosttySwiftUI.dylib`**: Replaced zeroed stubs with real Swift 6 `TargetOpaqueTypeDescriptor` (`QOMQ`, `flags=0x000100c4`, underlying type `"x"` = `Self`) + Value Witness Table `initializeWithCopy(sret, &self, Self)` pass-throughs for all 5 `View` modifiers (`onDrop`, both `focusedValue` overloads, `onMoveCommand`, `monospaced`); immortal Swift heap object for `ObservableObject.environmentStore`; real `sret` initialization for `FocusedValue.init(_:)` and safe `FocusedValue.content.getter`.
- **`libOpenMacGhosttyFoundation.dylib`**: Added `GhosttyFoundationReal.c` implementing real Swift 5/6 UTF-8 byte length for `StringProtocol.lengthOfBytes(using:)` and forwarding `String(cString:encoding:)` to `libswiftCore`'s `_$sSS7cStringSSSPys4Int8VG_tcfC`.
- **`login`**: Updated `SessionLogin.c` to accept both Ghostty's `login [-q] -flp user cmd...` and PureDarwin console `login [-f] [-p] [user]` (execing `pw_shell` when no command is given).
- **`ghostty-exit-trace.dylib`**: Compiled from OpenMac 0.11 `ExitTrace.c` (`/opt/openmac-compat/diagnostics/ghostty-exit-trace.dylib`) so `DYLD_INSERT_LIBRARIES` prints exact crashing PC & thread frames if Breakpad ever invokes `_exit(1)` in QEMU.
- **Note on `CoreTransferable`**: Left untouched so Word's merged union `CoreTransferable` (`parallel-word/swift-real/out/payload/CoreTransferable`) can be used without conflict.


## Live QEMU `vm-014-run9` Resilient VTable Crash Root Cause & Fix (2026-12-23)

- **Symptom in `vm-014-run9`**: With `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`, Ghostty 1.4.0 cleared the earlier exit-139 `ghostty_surface_new` crash, launched `/usr/bin/login`, compiled its 27 KB Metal shader, and ordered its window to `state 3` in WindowServer, then trapped with exit code 5 (`SIGTRAP`):
  - `resilient vtable at 0x110a23fe0 contains out-of-bounds method descriptor 0x114f20368`
- **Exact Root Cause**:
  - `0x110a23fe0` = Ghostty's `NonDraggableHostingView` (`0x100fd5f90`, override table `0x100fd5fe0` + ASLR `0x0fa4e000`). Ghostty has exactly 2 classes with `HasResilientSuperclass=True`: `NonDraggableHostingView` and `ClickThroughHostingView` (`0x100fd1d9c`), both subclassing `SwiftUI.NSHostingView<Content>`.
  - Both override `NSHostingView.init(rootView:)Tq` (resolved in `SwiftUI` at `0x123f28`, slot 45/57, in-bounds of `NSHostingViewCMn` vtable `[0x123dc0, 0x123f88)`) and weak-import `NSHostingView.init(coder:rootView:)Tq` (`_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq`).
  - Because PureDarwin's `SwiftUI` did not export `init(coder:rootView:)Tq`, `dyld` fell through `LC_REEXPORT_DYLIB` (`libOpenMacGhosttySwiftUI.dylib` -> `libOMW_SwiftUI.dylib`) to `libOMW_SwiftUI.dylib + 0x0000e368` (`0x114f20368`), ~68 MB outside `NSHostingViewCMn`'s vtable, tripping Swift's `initClassVTable` bounds check.
  - Full audit of every dylib in `overlay-014/payload/` and `parallel-ghostty/out/` confirmed this was the **only** out-of-bounds class `Tq` export across the entire system.
- **Fix**:
  - Patched `SwiftUI` export trie via `/workspace/openmacos-work/parallel-ghostty/patch-swiftui-vtable-export.py` -> `/workspace/openmacos-work/parallel-ghostty/out/SwiftUI` (SHA-256 `0b17495c695c85d6265c0a57513246850d3e668cf5bc46f31f391fcf221cb467`).
  - Added `_$s7SwiftUI13NSHostingViewC5coder04rootD0ACyxGSgSo7NSCoderC_xtcfCTq -> 0x123f68` (slot 53/57 of `NSHostingViewCMn` vtable `[0x123dc0, 0x123f88)`, aliasing PureDarwin's unused internal `_snapshotPNG` debug slot). Because `dyld` resolves `SwiftUI`'s own export trie before `LC_REEXPORT_DYLIB`, both Ghostty and Word resolve to the in-bounds slot without touching `libOMW_SwiftUI.dylib`.
  - Validated with `/workspace/openmacos-work/parallel-ghostty/validate-resilient-vtables.py`: 7630 -> 7631 exports (0 missing, 0 changed, 1 added), both `NSHostingView` `Tq` descriptors strictly in-bounds and distinct, 0 stray class `Tq` exports in all Ghostty shim dylibs.
- **Other `vm-014-run9` log checks**:
  - `AppKit: window ... state 3, visible 0` / `WindowServer: window ... state 0 -> 3`: normal in PureDarwin AppKit/WindowServer (Microsoft Word emits the exact same lines during its exit-0 run).
  - `unknown action action=22 / 43`: non-fatal Ghostty action log lines; Ghostty proceeded cleanly past both to spawn `/usr/bin/login` and compile shaders.
- **Status**: Host-side validated only; awaiting GB-1's next live QEMU snapshot run to visually verify Ghostty's terminal window/tab.
