# Next-wave implementation targets (real behaviour beyond link/dlopen stubs)

Status baseline (2026-12-24): all 72 missing frameworks have compile-verified clean-room stubs, and 6 thin frameworks have compile-verified companion dylibs. Those stubs remain **placeholders**. `AppKitRuntimeFixes.m` now implements the NSCell 10000 sentinel replacement, NSSplitView NaN sanitizer, CALayer `renderInContext:`, and window display/flush. A native AppKit fixture was runtime-verified in QEMU on PureDarwin 2026.12 (`evidence/appkit-fixture.png`, `evidence/appkit-fixture-serial.log`). Word itself was not run in this environment because Word.app is not in the repository.

## Wave A - runtime gaps seen in current target apps
1. **Word document/Ribbon paint**: after the cellSize/split-view fixes, re-run Word 16.106 with a user-supplied app bundle and capture PD-VIEWS + screenshots. Do not fake the Ribbon or document text.
2. **AppKit/Foundation selectors with no static evidence anywhere**: `maxMagnification` (Word `ASInternalScrollView`), `initForAppearance:`, `initWithRenderPassDescriptor:` (Ghostty list). See `specs/thin-companions/AppKit_Foundation_QuartzCore_gaps.json`.
3. **Foundation classes absent**: `NSPersonNameComponentsFormatter`, `NSExtensionContext`.
4. **QuartzCore / CoreAnimation presentation**: Metal -> SPIR-V -> Wayland surface presentation is the blocker for visible windows (Chrome/Word/Ghostty 0.14 evidence). Needs real rendering work, not stubs.

## Wave B - thin frameworks (companions exist; need behaviour + integration)
1. **Integration**: chain `libOMWThin_*.dylib` onto the native frameworks via `LC_REEXPORT_DYLIB` (overlay owners), then load-test in QEMU. Watch for header-padding limits (overlay-014 already uses hub dylibs for that).
2. **WebKit**: real page loading requires a web engine. Next realistic step: route `WKWebView` loads to the legacy `WebView` implementation already in PureDarwin WebKit if it is functional, or embed an open-source engine; implement navigation delegate callbacks with real `WKNavigationAction`/`WKNavigationResponse` objects.
3. **PDFKit**: add a real PDF parser (e.g. an open-source PDF library) behind `PDFDocument`/`PDFPage` so `pageAtIndex:`, `pageCount`, text extraction and rendering work.
4. **AVFoundation/AVFAudio**: `AVAudioPlayer` needs decoding + output (e.g. open-source decoders + an audio backend). Same for video codecs (none implemented).
5. **AVKit**: `AVPlayerView` playback controls depend on AVFoundation playback working.
6. **ColorSync**: ICC profile parsing (open-source ICC library) and display profile lookup; fix `ColorSyncProfileGetMD5` ABI (16-byte struct return).
7. **CloudKit**: cannot be made functional without Apple iCloud servers/accounts. Keep offline error-returning behaviour.

## Wave C - missing frameworks most likely to be linked by future apps
Priority by general macOS app usage (not linked by current Word/Chrome/Ghostty binaries):
- `UserNotifications` is present; missing UI counterpart `UserNotificationsUI`.
- `MapKit` (+ `MapKitCoreLocation`, `_MapKit_SwiftUI`): needs tile/geocoding source (e.g. open map data); Apple Maps services unavailable.
- `EventKitUI`, `ContactsUI`: UI over EventKit/Contacts (Contacts present).
- `CoreMotion`, `CoreTelephony`: report unavailable hardware honestly.
- `Service frameworks requiring Apple servers` (cannot be functional offline): DeviceCheck/App Attest, AdServices, MusicKit, CloudKit, PushKit/APNs, Translation, ShazamKit catalogue.
- `Swift-dominant`: SwiftUICore, SwiftData, Symbols, CreateML, TabularData, ManagedSettings, ExtensionFoundation. Need Swift compiler-built clean-room modules to export real Swift ABI symbols; C/ObjC stubs cannot.

## Wave D - system services (not framework stubs)
TCC permission prompts, keychain/code-signing policy, LaunchServices registration (`open: LaunchServices error -10814` in Word evidence), sandbox/seatbelt enforcement, notification/calendar/contacts daemons.
