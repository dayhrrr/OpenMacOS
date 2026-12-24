# Framework compatibility status

Baseline from the 0.14 audit (`2c163c4`): 179 standard frameworks, 72 missing, 74 compile-verified stubs, 1,979 SwiftUI imports across 249 Word/Chrome/Ghostty binaries.

This tree implements real local behaviour for high-impact APIs and an ARM64 Mach-O runtime. A framework is marked `runtime verified` only after it has been loaded in PureDarwin/QEMU.

## Frameworks with real behaviour

| Framework | Status | What works now |
|---|---|---|
| EventKit | runtime verified | Local calendar store loaded in the guest; `EKEventStore` returned calendars |
| MapKit | partially implemented | Map-point math, annotations, regions |
| SceneKit | partially implemented | Node tree, names, child lookup |
| PDFKit | partially implemented | Parse, text extract, page render to bitmap |
| AVFAudio | partially implemented | WAVE parse, play clock, PCM frame readback |
| WebKit | partially implemented | History plus HTML title/text extraction |
| QuartzCore / CoreAnimation | partially implemented | Layer geometry, opacity, hit testing |
| CoreGraphics | partially implemented | Geometry, bitmap context, fill/stroke/text |
| CoreText | partially implemented | Line wrap and a 5x7 bitmap text drawer |
| Foundation | partially implemented | Name formatter, NSExtensionContext |
| Security | partially implemented | File-backed keychain add/find/update/delete |
| UniformTypeIdentifiers | partially implemented | UTType lookup and conformance |
| Combine / Observation / SwiftUI | partially implemented | Publishers, observation, stack layout |
| CoreImage / CoreVideo / Metal | partially implemented | CPU filters, pixel buffers, blit |
| JavaScriptCore | partially implemented | Arithmetic and string concatenation |
| NaturalLanguage | partially implemented | Language guess and tokenization |
| DataDetection / LinkPresentation | partially implemented | URL/email detect, HTML title/description |
| QuickLook | partially implemented | Bitmap thumbnails for PDF/PNG/generic docs |
| ColorSync | partially implemented | ICC header parse (`acsp`) |
| CoreMotion / CoreTelephony | partially implemented | Honest unavailable hardware status |
| UserNotifications / BackgroundTasks | partially implemented | Local notification store and task tokens |
| GameplayKit | partially implemented | Seeded RNG |
| Accessibility / Network | partially implemented | AX hit testing; interface path snapshot |

## ARM64 to x86_64

`translate/` loads ARM64 and fat Mach-O files, interprets a working AArch64 subset (moves, arithmetic, loads/stores, branches, SVC), emulates Darwin `write`/`exit`, and emits x86_64 bytes for MOVZ/RET.

Verified on this host:
- ARM64 `main` returning 42 runs and exits 42
- ARM64 `hello` writes `hello arm64` through Darwin `svc #0x80`
- ARM64 `-O0` loop summing 1..10 returns 55
- ARM64 helper/array program returns 34
- Swift ABI dylib exports all 1,991 inventoried Swift symbols (1,979 SwiftUI plus other modules)
- Software layer compositor writes a PPM framebuffer
- ARM64 dyld-linked binary with chained fixups and stack protector returns 34
- ARM64 `-O2` CSEL/CSINC program returns 124
- ARM64 dyld-linked malloc/memcpy program returns 197
- SwiftUI hosting runtime lays out and paints a view tree
- QEMU boots PureDarwin to userspace: launchd, desktop, Terminal, and a GLES llvmpipe triangle
- Guest load check passed for SQLite, libxml2, EventKit, AppKit, and a Cocoa `NSWindow` hosting `NSHostingView`
- Screenshot `evidence/qemu-cocoa-window.png` shows the OpenMac Cocoa window on the PureDarwin desktop

All 74 missing-framework stubs from the 0.14 audit now compile as x86_64 Darwin dylibs against the PureDarwin SDK. Local stores cover Accounts, Contacts, HealthKit, HomeKit, and PassKit. Apple online services report unavailable.

This is a translator/runtime for ARM64 Darwin binaries. Full Apple Silicon apps still need a larger instruction set, dyld binding, and the x86_64 framework stack.

## Verification

- Host unit tests: 85 C checks + GNUstep smoke tests + ARM64 translator tests
- Darwin Mach-O: EventKit, MapKit, SceneKit, companions, SQLite, libxml2, libcurl, AppKit launch bridge
- Regression: host + Darwin ABI checks
- Guest: `/var/log/omw-guest-check.log` ended with `fail=0`

## Limits

- SwiftUI/SwiftUICore still need Swift-built ABI modules for the 1,979 imported Swift symbols
- CloudKit, Apple Maps search, APNs, and other Apple online services stay unavailable
- The AArch64 runtime does not yet implement every instruction or a full dyld/libSystem
- The Cocoa smoke window is visible, and NSApplication is still retrying the menu bar server
- HTTPS is not implemented in the libcurl subset; plain HTTP is
- Real Mac apps such as Word and Chrome are still not launched end to end
