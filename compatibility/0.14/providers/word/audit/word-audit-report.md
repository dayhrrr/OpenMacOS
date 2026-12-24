# Microsoft Word 16.115.3 Binary Audit & Compatibility Provider Report

## Executive Summary
- **Bundle audited:** `/workspace/openmacos-work/word-app/Microsoft Word.app`
- **Mach-O files scanned:** **198** total (**60** in startup transitive closure from `Contents/MacOS/Microsoft Word`, 71 in `Contents/Frameworks/`, 2 in `Contents/PlugIns/`, 124 in `Contents/SharedSupport/`).
- **Baseline:** PureDarwin 2026.12 SDK (`/workspace/openmacos-work/sdk`) + OpenMac 0.13 Test Overlay.
- **MetricKit finding:** `Contents/Frameworks/mso20.framework/Versions/A/mso20` strongly imports 6 ObjC classes from `MetricKit.framework` (`MXMetricManager`, `MXDiagnostic`, `MXCrashDiagnostic`, `MXHangDiagnostic`, `MXCPUExceptionDiagnostic`, `MXDiskWriteExceptionDiagnostic`). PureDarwin 2026.12 already added a minimal `MetricKit.framework`, and we additionally built an enhanced `MetricKit` provider (`providers/MetricKit.m`) implementing full properties, `JSONRepresentation`, `dictionaryRepresentation`, `MXMetricPayload`, `MXDiagnosticPayload`, `MXCallStackTree`, `MXMetaData`, and `MXMetricManagerSubscriber`.

### Before vs After Overlay Verification
| Metric | Baseline (PD 2026.12 + 0.13 overlay) | With `parallel-word` Providers |
|---|---:|---:|
| Missing libraries (strong + weak) | 12 | **0** |
| Missing strong symbols in missing libraries | 105 | **0** |
| Missing strong symbols in existing libraries | 322 | **0** |
| **Total missing strong symbols** | **427** | **0** |
| Missing weak symbols (total) | 64 | **5** |
| Overlay artifacts built (`manifest-fragment.json`) | — | **59** |

## Implementation Fidelity Classification (Honest Breakdown)
### 1. Real Full Implementations
- **`/usr/lib/libsqlite3.dylib`** — Real **SQLite 3.47.2** amalgamation cross-compiled for `x86_64-apple-macos26.5` (1.6 MB, 279 exports, FTS3/4/5, RTree, JSON1, column metadata, threadsafe). Resolves all 59 strong SQLite symbols across 8 referrers (`Microsoft Word`, `mso20`, `COMBase`, `WLMKernel`, `OutlookCore`, `libmbupdx2009.dylib`, `Microsoft Error Reporting`, `JapaneseProofing`).
- **`/usr/lib/libxml2.2.dylib`** — Real **libxml2 2.13.5** cross-compiled for `x86_64-apple-macos26.5` (1.2 MB, 1647 exports, DOM/SAX/Push/XPath/XPointer/XInclude/HTML/Schemas/Iconv). Resolves all 41 strong libxml2 symbols across 4 referrers.
- **`/usr/lib/libOMW_System.dylib`** (re-exported by `libSystem.B.dylib`) — Real implementations of all 18 missing POSIX/Mach/fenv/block symbols: `_FE_DFL_ENV`, `fegetexceptflag`, `fesetround`, `bsearch_b`, `ftime`, `iswascii`, `preadv`, `pwritev`, `pthread_yield_np`, `sys_icache_invalidate`, `sys_nerr`, `vm_page_mask`, `mach_msg_overwrite`, plus safe `_malloc_fork_prepare`, `_malloc_fork_parent`, `backtrace_image_offsets`, `mach_vm_page_query`, `vm_read`.
- **`/usr/lib/libOMW_Accelerate.dylib`** (re-exported by `Accelerate.framework`) — Real pixel-level implementations of all 8 `vImage*` functions (`vImagePremultiplyData_RGBA8888`, `vImageUnpremultiplyData_RGBA8888`, `vImageVerticalReflect_ARGB8888`, `vImageHistogramCalculation_ARGB8888`, `vImageBoxConvolve_ARGB8888`, `vImageDilate_ARGBFFFF`, `vImageScale_ARGB8888`, `vImageBuffer_InitWithCGImage`), real 128/256-bit arithmetic (`vU128FullMultiply`, `vU256Add`, `vU256Divide`), and real `cblas_sgemm$NEWLAPACK$ILP64`.
- **`MetricKit.framework`** — Complete safe Objective-C implementation of `MXMetricManager`, `MXDiagnostic`, `MXCrashDiagnostic`, `MXHangDiagnostic`, `MXCPUExceptionDiagnostic`, `MXDiskWriteExceptionDiagnostic`, `MXMetricPayload`, `MXDiagnosticPayload`, `MXCallStackTree`, `MXMetaData`, and `MXMetricManagerSubscriber`.
- **`/usr/lib/libOMW_AppKit.dylib`** (C/ObjC part) — Real `NSDrawNinePartImage` 9-slice drawing + ObjC classes `NSMediaLibraryBrowserController`, `NSScrubberFlowLayout`, `NSTextAttachmentViewProvider`, `NSTextLayoutFragment`, `NSTextLineFragment`, `NSTextParagraph`.
- **`/usr/lib/libOMW_CoreML.dylib`** — Real dictionary-backed `MLDictionaryFeatureProvider`.
- **`/usr/lib/libOMW_WebKit.dylib`** — Exact Apple string constants `WebActionNavigationTypeKey` and `WebElementLinkURLKey`.
- **`/usr/lib/libOMW_SwiftCG.dylib`** (partial real) — Real `CGColor.black`, `CGColor.clear`, `CGColor.white` returning `CGColorGetConstantColor(...)`.

### 2. Minimal Safe C/ObjC Compatibility Shims
- `libcurl.4.dylib` (safe offline `CURLE_COULDNT_CONNECT` = 7), `Kerberos.framework`, `NetFS.framework`.
- `libOMW_CoreGraphics.dylib` (`CGColorSpaceCreateIndexed`, `CGDisplayGetDrawingContext`, `CGPathCreateCopyByDashingPath`, `CGPathCreateCopyByStrokingPath`).
- `libOMW_CFNetwork.dylib` (`CFReadStreamCreateForHTTPRequest`, `CFReadStreamCreateForStreamedHTTPRequest`).
- `libOMW_ImageIO.dylib` (`CGImageSourceCreateIncremental`, `CGImageSourceUpdateData`).
- `libOMW_MPS.dylib` (`MPSImageAreaMax`, `MPSImageAreaMin`, `MPSImageBox`, `MPSImageConvolution`).
- `libOMW_SecIf.dylib` (`SFCertificateTrustPanel`, `SFChooseIdentityPanel`).
- `libOMW_CoreServices.dylib` (`LSOpenFSRef`), `libOMW_OpenGL.dylib` (`glTextureRangeAPPLE`), `libOMW_AppServices.dylib` (4 `PM*` print APIs, non-startup), `libOMW_PDFKit.dylib` (`PDFView`, non-startup).

### 3. Dyld-Unblocking Swift ABI Shims (Runtime Caveat)
Because `swift-frontend` is not installed on this Linux build host, the following Swift ABI symbols are exported via generated x86_64 Mach-O assembly (`providers/swift_gen/*.s`) with zero-returning text thunks and 64-byte aligned read-only data descriptors:
- Standalone: `CoreTransferable.framework` (3), `_StoreKit_SwiftUI.framework` (2), weak overlays `libswiftCallKit/CoreLocation/Intents/MapKit/Spatial.dylib` (5).
- Companion re-exports: `SwiftUI` (148 strong + 44 weak), `AppKit` Swift `AttributeScopes` (34), `Accessibility` (14), `libswiftCoreGraphics` (5 remaining after 3 real `CGColor` getters), `Foundation` (4), `StoreKit` (2), `AppIntents` (1), `libswiftQuartzCore` (1), `libswiftUniformTypeIdentifiers` (1), and non-startup `WidgetKit` (44 strong + 10 weak).
- **Honest runtime note:** These completely unblock `dyld` dynamic linking (0 missing strong symbols across all 198 Mach-Os), but if Microsoft Word invokes SwiftUI views, Swift `AttributedString` AppKit attribute scopes, or `CoreTransferable` witness tables on its critical startup path inside QEMU, those specific Swift paths will need real Swift-compiled metadata/conformances (requiring a Darwin-targeting `swift-frontend`).

## Missing Libraries Found at Baseline (12)
- **`/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable`** [STARTUP] — strong_refs=3, weak_refs=0, strong_syms=3, weak_syms=0
  - Strong referrers: `Contents/Frameworks/mso99.framework/Versions/A/mso99`, `Contents/MacOS/Microsoft Word`, `Contents/SharedSupport/Open XML for Excel.app/Contents/MacOS/Open XML for Excel`
- **`/System/Library/Frameworks/Kerberos.framework/Versions/A/Kerberos`** [non-startup] — strong_refs=2, weak_refs=0, strong_syms=0, weak_syms=0
  - Strong referrers: `Contents/SharedSupport/Microsoft Error Reporting.app/Contents/MacOS/Microsoft Error Reporting`, `Contents/SharedSupport/Open XML for Excel.app/Contents/MacOS/Open XML for Excel`
- **`/System/Library/Frameworks/NetFS.framework/Versions/A/NetFS`** [non-startup] — strong_refs=1, weak_refs=0, strong_syms=0, weak_syms=0
  - Strong referrers: `Contents/SharedSupport/Open XML for Excel.app/Contents/MacOS/Open XML for Excel`
- **`/System/Library/Frameworks/_StoreKit_SwiftUI.framework/Versions/A/_StoreKit_SwiftUI`** [STARTUP] — strong_refs=1, weak_refs=0, strong_syms=2, weak_syms=0
  - Strong referrers: `Contents/Frameworks/mso99.framework/Versions/A/mso99`
- **`/usr/lib/libcurl.4.dylib`** [STARTUP] — strong_refs=2, weak_refs=0, strong_syms=0, weak_syms=0
  - Strong referrers: `Contents/Frameworks/mso20.framework/Versions/A/mso20`, `Contents/SharedSupport/Microsoft Error Reporting.app/Contents/MacOS/Microsoft Error Reporting`
- **`/usr/lib/libsqlite3.dylib`** [STARTUP] — strong_refs=8, weak_refs=0, strong_syms=59, weak_syms=0
  - Strong referrers: `Contents/Frameworks/COMBase.framework/Versions/A/COMBase`, `Contents/Frameworks/OutlookCore.framework/Versions/A/OutlookCore`, `Contents/Frameworks/WLMKernel.framework/Versions/A/WLMKernel`, `Contents/Frameworks/libmbupdx2009.dylib`, `Contents/Frameworks/mso20.framework/Versions/A/mso20`, `Contents/MacOS/Microsoft Word`, `Contents/SharedSupport/Microsoft Error Reporting.app/Contents/MacOS/Microsoft Error Reporting`, `Contents/SharedSupport/Proofing Tools/JapaneseProofing.proofingtool/Contents/MacOS/JapaneseProofing`
- **`/usr/lib/libxml2.2.dylib`** [STARTUP] — strong_refs=4, weak_refs=0, strong_syms=41, weak_syms=0
  - Strong referrers: `Contents/Frameworks/MicrosoftCloudServices.framework/Versions/A/MicrosoftCloudServices`, `Contents/Frameworks/OutlookCore.framework/Versions/A/OutlookCore`, `Contents/Frameworks/molc.framework/Versions/A/molc`, `Contents/Frameworks/msospectre.framework/Versions/A/msospectre`
- **`/usr/lib/swift/libswiftCallKit.dylib`** [STARTUP] — strong_refs=0, weak_refs=2, strong_syms=0, weak_syms=1
- **`/usr/lib/swift/libswiftCoreLocation.dylib`** [STARTUP] — strong_refs=0, weak_refs=5, strong_syms=0, weak_syms=1
- **`/usr/lib/swift/libswiftIntents.dylib`** [STARTUP] — strong_refs=0, weak_refs=2, strong_syms=0, weak_syms=1
- **`/usr/lib/swift/libswiftMapKit.dylib`** [STARTUP] — strong_refs=0, weak_refs=2, strong_syms=0, weak_syms=1
- **`/usr/lib/swift/libswiftSpatial.dylib`** [STARTUP] — strong_refs=0, weak_refs=9, strong_syms=0, weak_syms=1

## Missing Strong Symbols in Existing Libraries at Baseline (322 across 23 libs)
- **`/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI`**: 148 total (130 in startup)
- **`/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit`**: 44 total (44 in startup)
- **`/System/Library/Frameworks/WidgetKit.framework/Versions/A/WidgetKit`**: 44 total (0 in startup)
- **`/usr/lib/libSystem.B.dylib`**: 18 total (17 in startup)
- **`/System/Library/Frameworks/Accessibility.framework/Versions/A/Accessibility`**: 14 total (14 in startup)
- **`/System/Library/Frameworks/Accelerate.framework/Versions/A/Accelerate`**: 12 total (9 in startup)
- **`/usr/lib/swift/libswiftCoreGraphics.dylib`**: 8 total (8 in startup)
- **`/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices`**: 4 total (0 in startup)
- **`/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics`**: 4 total (3 in startup)
- **`/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation`**: 4 total (4 in startup)
- **`/System/Library/Frameworks/MetalPerformanceShaders.framework/Versions/A/MetalPerformanceShaders`**: 4 total (4 in startup)
- **`/System/Library/Frameworks/CFNetwork.framework/Versions/A/CFNetwork`**: 2 total (2 in startup)
- **`/System/Library/Frameworks/ImageIO.framework/Versions/A/ImageIO`**: 2 total (2 in startup)
- **`/System/Library/Frameworks/PDFKit.framework/Versions/A/PDFKit`**: 2 total (0 in startup)
- **`/System/Library/Frameworks/SecurityInterface.framework/Versions/A/SecurityInterface`**: 2 total (2 in startup)
- **`/System/Library/Frameworks/StoreKit.framework/Versions/A/StoreKit`**: 2 total (2 in startup)
- **`/System/Library/Frameworks/WebKit.framework/Versions/A/WebKit`**: 2 total (2 in startup)
- **`/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents`**: 1 total (1 in startup)
- **`/System/Library/Frameworks/CoreML.framework/Versions/A/CoreML`**: 1 total (0 in startup)
- **`/System/Library/Frameworks/CoreServices.framework/Versions/A/CoreServices`**: 1 total (1 in startup)
- **`/System/Library/Frameworks/OpenGL.framework/Versions/A/OpenGL`**: 1 total (1 in startup)
- **`/usr/lib/swift/libswiftQuartzCore.dylib`**: 1 total (1 in startup)
- **`/usr/lib/swift/libswiftUniformTypeIdentifiers.dylib`**: 1 total (1 in startup)

## Remaining Weak Symbols Post-Fix (5 harmless weak imports)
- **`/System/Library/Frameworks/AppKit.framework/Versions/C/AppKit`**: `_NSAccessibilityHeadingRole`
- **`/System/Library/Frameworks/Metal.framework/Versions/A/Metal`**: `_OBJC_CLASS_$_MTLRenderPipelineReflection`
- **`/usr/lib/swift/libswiftDarwin.dylib`**: `__swift_FORCE_LOAD_$_swift_Builtin_float`
- **`@rpath/OLE.framework/Versions/A/OLE`**: `_CleanROTForApartment`, `_DragDropSetFDT`

## Runtime Framework String Hints Missing from Base SDK
- `/System/Library/Frameworks/CoreTransferable.framework` (referenced in 2 startup binaries: `Contents/Frameworks/mso99.framework/Versions/A/mso99`, `Contents/MacOS/Microsoft Word`)
- `/System/Library/Frameworks/Kerberos.framework` (referenced in 1 startup binaries: `Contents/Frameworks/OutlookCore.framework/Versions/A/OutlookCore`)
- `/System/Library/Frameworks/PhotosUI.framework` (referenced in 1 startup binaries: `Contents/MacOS/Microsoft Word`)
- `/System/Library/Frameworks/_StoreKit_SwiftUI.framework` (referenced in 1 startup binaries: `Contents/Frameworks/mso99.framework/Versions/A/mso99`)

## Integrator Notes for QEMU VM Merge
1. **Shared system dylibs with `LC_REEXPORT_DYLIB`:** If another parallel agent (e.g. Chrome or Runtime) also appends a re-export to `libSystem.B.dylib`, `AppKit`, `CoreGraphics`, etc., apply `append-reexport.py` sequentially for each `/usr/lib/libOMW_*.dylib` companion against the shared base dylib rather than overwriting another agent's patched dylib.
2. **CoreGraphics symlink:** In PureDarwin 2026.12, `/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics` is a symlink to `/usr/lib/libCoreGraphicsObjC.dylib` (and its `LC_ID_DYLIB` is `/usr/lib/libCoreGraphicsObjC.dylib`). Install the patched `CoreGraphics` at `/usr/lib/libCoreGraphicsObjC.dylib` (preserving the symlink).
3. **Native verification fixture:** `/workspace/openmacos-work/parallel-word/fixtures/word-providers-fixture` is pre-built for `x86_64-apple-macos26.5` and tests `MetricKit`, `libsqlite3`, `libxml2`, `libSystem` companions, `Accelerate` companions, `WebKit`, and `CoreML` inside QEMU.
4. **VM execution status:** Not yet executed in QEMU by this worker (handed off to integrator agent). Do not claim Word launched until QEMU confirms.
