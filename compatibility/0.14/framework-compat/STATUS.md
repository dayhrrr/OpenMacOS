# Framework compatibility status (Track: frameworks & symbols)

Baseline from the 0.14 audit (`2c163c4`): 179 standard frameworks, 72 missing, 74 compile-verified stubs, 1,979 SwiftUI imports across 249 Word/Chrome/Ghostty binaries.

This wave upgrades high-impact APIs from default-return placeholders to real behaviour. Nothing here is marked `runtime verified` until it has been loaded in PureDarwin/QEMU.

## Upgraded from placeholder

| Framework | New status | What is real now |
|---|---|---|
| EventKit | functionally implemented | Local calendar store: save, fetch by date, remove, change notifications |
| MapKit | partially implemented | Map-point math, annotation lists, region containment |
| SceneKit | partially implemented | Node tree, names, child lookup, geometry objects |
| PDFKit | partially implemented | PDFPage parser: page boxes, text extraction, FlateDecode |
| AVFAudio | partially implemented | AVAudioPlayer reads PCM WAVE, duration, play/pause clock |
| WebKit | partially implemented | History, back/forward, navigation action/frame objects |
| QuartzCore / CoreAnimation | partially implemented | Layer geometry, nested opacity, hit testing |
| CoreGraphics | partially implemented | Rect algebra and affine transforms |
| CoreText | partially implemented | Line wrapping and advance widths |
| Foundation | partially implemented | Person-name formatter and NSExtensionContext |
| Security | partially implemented | File-backed generic-password keychain |
| UniformTypeIdentifiers | partially implemented | UTType lookup and conformance |
| Combine / Observation | partially implemented | Publisher/sink runtime and key-value observation |
| SwiftUI | partially implemented | Stack/padding/frame layout engine; Swift ABI still incomplete |
| CoreImage / CoreVideo / Metal | partially implemented | CPU filters, pixel buffers, CPU Metal buffers/blits |
| JavaScriptCore | partially implemented | Arithmetic evaluator (`6*7` → 42) |
| Accessibility / Network | partially implemented | AX tree hit testing; interface path snapshot |

Default-return stubs for the remaining missing frameworks stay `placeholder`.

## Verification

- Host unit tests: 52 C checks + GNUstep Foundation smoke tests
- Darwin Mach-O: EventKit, MapKit, SceneKit, and companions compile as x86_64 dylibs against the PureDarwin 2026.12 SDK
- Updated MapKit stub exports real `MKMapPointsPerMeterAtLatitude` / `MKMetersPerMapPointAtLatitude`

## Next priorities

1. Swift-built SwiftUI/SwiftUICore/Combine modules for the 1,979 imported Swift symbols
2. Load the new EventKit/MapKit/PDFKit/AVAudioPlayer dylibs in QEMU
3. Chain companions onto native frameworks without shadowing PureDarwin binaries
4. PDF rendering and compressed audio codecs
5. Web content engine behind WKWebView
