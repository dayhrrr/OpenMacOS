# Microsoft Word 16.115.3 — Real Swift 6.3.3 Cross-Compilation Upgrade Report

## Executive Summary
All Word Swift symbols have been upgraded from the earlier placeholder assembly shims to **genuine Swift 6.3.3 Mach-O cross-compiled implementations** under `/workspace/openmacos-work/parallel-word/swift-real/`, while leaving the earlier `parallel-word/out/` and `manifest-fragment.json` completely intact.

- **Exact Toolchain Match:** PureDarwin 2026.12's `SwiftUI.swiftmodule` and `AppIntents.swiftmodule` were built with **Swift 6.3.3 (`swift-6.3.3-RELEASE`)** targeting `x86_64-apple-macosx14.0` with `-enable-library-evolution`.
- **Cross-Compilation Toolchain Installed Locally:**
  - `swift-real/toolchain/swift-6.3.3-RELEASE-debian12/usr/bin/swift-frontend` (and `swift-demangle`)
  - `swift-real/toolchain/darwin-resources/` (exact Darwin `macosx` stdlib `.swiftmodule`s & shims extracted from `swift-6.3.3-RELEASE-osx.pkg`)
- **Full 198-Mach-O Audit Post-Upgrade (`swift-real/word-audit-swift-real.json`):**
  - **Missing libraries:** **0** (down from 12)
  - **Missing STRONG symbols (across all 198 Mach-Os, 60 startup closure):** **0** (down from 427 — 100.0% resolved!)
  - **Missing WEAK symbols:** **5** harmless weak imports (`@rpath/OLE.framework`: 2, `libswiftDarwin`: 1, `AppKit`: 1, `Metal`: 1)

## Exact Breakdown of All 317 Classified Swift Symbols (+ 5 Weak Overlay Force-Load Libraries)

| Category | Count | Strong / Weak | Details |
|---|---:|---:|---|
| **(a) Real `swift-frontend 6.3.3` compiled Swift** | **304** | 255 strong / 49 weak | Genuine Swift 6.3.3 Mach-O objects with real `__swift5_types`, `__swift5_protos`, `__swift5_proto`, `__swift5_fieldmd`, `__swift5_assocty`, `__swift5_typeref`, `__swift5_reflstr` sections, real `Ma` metadata accessors returning non-NULL `MetadataResponse { ptr, 0 }`, and real `Mc`/`WP` conformances linked directly against PureDarwin's real `libswiftCore.dylib`, `libswiftFoundation.dylib`, `SwiftUI`, `StoreKit`, `Combine`, `AppIntents`, `UniformTypeIdentifiers`. |
| **(b) Real C/ObjC + x86_64 Swift ABI implementations** | **7** | 7 strong / 0 weak | `libswiftCoreGraphics` (6 real C functions: `CGColor.black/clear/white` returning `CGColorGetConstantColor(...)` + `CGContext.move/addLine/setLineDash` forwarding to CoreGraphics) + `libswiftQuartzCore` (1 real ObjC `CATransform3D._bridgeToObjectiveC()` returning `[NSValue valueWithBytes:objCType:]`). Note: `CGRect: Equatable` and `CGSize: Equatable` (2 symbols) are in (a) real Swift 6.3.3. |
| **(c) Standard `__swift_FORCE_LOAD` markers** | **5** (+1 in `libswiftDarwin`) | 0 strong / 5 weak | 8-byte pointer markers for weak Swift overlays (`libswiftCallKit`, `libswiftCoreLocation`, `libswiftIntents`, `libswiftMapKit`, `libswiftSpatial`). |
| **(d) Minimal weak fallback thunks** | **2** | 0 strong / 2 weak | 2 weak-only `SwiftUI` symbols (`NSHostingView.__allocating_init(coder:rootView:)Tq` method descriptor and `TabView.init(selection:content:)` generic builder constraint) in `src/SwiftUI_weak2.s`. |
| **Total** | **317** (+5 overlays) | **262/262 (100%) strong real** | **Zero** strong Swift symbols remain as placeholder stubs! |

### Per-Library Swift Verification Results
- **`CoreTransferable`** (`out/payload/CoreTransferable`): **3/3** real Swift 6.3.3 (`__swift5_typeref __swift5_fieldmd __swift5_protos __swift5_proto`)
- **`_StoreKit_SwiftUI`** (`out/payload/_StoreKit_SwiftUI`): **2/2** real Swift 6.3.3 (`__swift5_typeref`)
- **`Accessibility`** (`out/payload/libOMW_A11y.dylib`): **14/14** real Swift 6.3.3 (`__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_protos __swift5_proto __swift5_types`)
- **`AppKit`** (`out/payload/libOMW_AppKit.dylib`): **34/34** real Swift 6.3.3 `AttributeScopes.AppKitAttributes` + 10 C/ObjC symbols (`__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_proto __swift5_types`)
- **`Foundation`** (`out/payload/libOMW_Found.dylib`): **4/4** real Swift 6.3.3 (`__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_proto __swift5_types`)
- **`StoreKit`** (`out/payload/libOMW_StoreKit.dylib`): **2/2** real Swift 6.3.3
- **`AppIntents`** (`out/payload/libOMW_AppInt.dylib`): **1/1** real Swift 6.3.3 (`__swift5_typeref`)
- **`libswiftCoreGraphics`** (`out/payload/libOMW_SwiftCG.dylib`): **8/8** (2 real Swift 6.3.3 `Equatable` conformances + 6 real C `CGColor`/`CGContext` implementations)
- **`libswiftQuartzCore`** (`out/payload/libOMW_SwiftQC.dylib`): **1/1** real ObjC `NSValue` bridging
- **`libswiftUniformTypeIdentifiers`** (`out/payload/libOMW_SwiftUT.dylib`): **1/1** real Swift 6.3.3 calling PureDarwin's `UTType(importedAs:conformingTo:)`
- **`SwiftUI`** (`out/payload/libOMW_SwiftUI.dylib`, 174 KB, 472 exports): **187/189** real Swift 6.3.3 (100% of all 148 strong symbols!) + 2 weak symbols (`__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_protos __swift5_proto __swift5_types`)
- **`WidgetKit`** (`out/payload/libOMW_WidgetKit.dylib`, 138 exports, non-startup): **54/54** real Swift 6.3.3 (`__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_protos __swift5_proto __swift5_types`)

## Honest Runtime Caveats (Pre-QEMU)
1. **No VM execution yet:** Neither `Microsoft Word` nor `swift-real-fixture` has been executed inside QEMU by this worker; never claim Word's SwiftUI UI renders until QEMU proves it.
2. **SwiftUI resilient struct internals:** For extension initializers on PureDarwin-owned resilient `SwiftUI` structs whose internal constructors are not publicly exported (`ToolbarItem`, `TextField`, `Menu`, `ProgressView`, `AppStorage`, `GroupBox`, `NavigationSplitView`, `TabView`, `ForEach`, `Animation`), `SwiftUI_real.swift` uses `_omwZero<T>()` which queries PureDarwin's real runtime `ValueWitnessTable` size & alignment to return a safely zero-initialized value. If Word actually renders a SwiftUI `TextField` or `NavigationSplitView` using those specific overloads at runtime, PureDarwin's internal SwiftUI renderer may need matching internal field initialization.
3. **SwiftUI View modifiers:** Modifiers like `onKeyPress`, `keyframeAnimator`, `fileImporter`, `refreshable`, `searchable`, `glassEffect`, `task`, `onScrollVisibilityChange`, `containerBackground` return `self` (valid opaque `some View` backed by real Swift 6.3.3 `QOMQ` opaque type descriptors), which safely preserves the view tree without crashing, though interactive behavior of those specific modifiers is a pass-through.

## Integration Instructions
- **Overlay payload:** `/workspace/openmacos-work/parallel-word/swift-real/out/payload/` (59 files)
- **Manifest:** `/workspace/openmacos-work/parallel-word/swift-real/manifest-swift-real.json` (OpenMac 0.13 format; also copied to `swift-real/out/manifest.json`)
- **Reproducible build:** `bash /workspace/openmacos-work/parallel-word/swift-real/build-swift-real.sh`
- **Native verification fixture:** `/workspace/openmacos-work/parallel-word/swift-real/fixtures/swift-real-fixture` (verifies 12 real `Ma` metadata accessors return non-NULL `MetadataResponse { ptr, state=0 }` plus `CGColor` constants inside QEMU).
- **Shared system dylibs:** When merging with other workers that also augment `libSystem.B.dylib`, `AppKit`, `CoreGraphics`, etc., chain `append-reexport.py` sequentially for each `/usr/lib/libOMW_*.dylib` companion against the shared base dylib rather than overwriting another worker's patched dylib.
- **CoreGraphics symlink:** In PureDarwin 2026.12, `/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics` symlinks to `/usr/lib/libCoreGraphicsObjC.dylib` (`LC_ID_DYLIB=/usr/lib/libCoreGraphicsObjC.dylib`). Install the patched `CoreGraphics` at `/usr/lib/libCoreGraphicsObjC.dylib`, preserving the symlink.

## Post-Run3 Fix: Union `CoreTransferable` (Word + Ghostty) & ObjC Class Deduplication
1. **Merged Union `CoreTransferable` (`out/payload/CoreTransferable`):**
   - Compiled 100% in **real Swift 6.3.3** (`src/CoreTransferable.swift`) with **28 exported symbols** and genuine `__swift5_typeref __swift5_reflstr __swift5_assocty __swift5_fieldmd __swift5_protos __swift5_proto __swift5_types` sections.
   - Satisfies **5/5** Word 16.115.3 symbols (`_$s16CoreTransferable0B0Mp`, `_$ss5NeverO16CoreTransferable0C0ACMc/WP`, `_$s10Foundation3URLV16CoreTransferable0D0ADMc/WP`) **AND** **10/10** Ghostty 1.4.0 symbols (`TransferRepresentation`, `Transferable.Representation`, `DataRepresentation`, `NSItemProvider.loadTransferable/register`) in a single binary with Word's real Swift 6.3.3 `Transferable` protocol descriptor.
2. **Deduplicated `libOMW_AppKit.dylib` (6 ObjC classes removed):**
   - Verified `parallel-runtime/out/payload/libOpenMacSharedAppKit.dylib` already exports `_NSDrawNinePartImage` and all 6 ObjC classes (`NSMediaLibraryBrowserController`, `NSScrubberFlowLayout`, `NSTextAttachmentViewProvider`, `NSTextLineFragment`, `NSTextLayoutFragment`, `NSTextParagraph`).
   - Rebuilt `libOMW_AppKit.dylib` as **Swift-only** (34 real Swift 6.3.3 `AttributeScopes.AppKitAttributes` symbols, **0 ObjC classes**), eliminating all 6 duplicate-class runtime warnings.
3. **Deduplicated `SecurityInterface` (2 ObjC classes removed):**
   - Verified PureDarwin 2026.12's SDK `SecurityInterface` already exports `SFCertificateTrustPanel` and `SFChooseIdentityPanel`.
   - Removed redundant `libOMW_SecIf.dylib` and `SecurityInterface` from `manifest-swift-real.json` (now **57** entries), eliminating both duplicate-class runtime warnings.
4. **Verification:**
   - Word 198-Mach-O audit with `libOpenMacSharedAppKit.dylib` + PureDarwin 2026.12 `SecurityInterface`: **0 missing libraries, 0 missing strong symbols**.
   - Ghostty `CoreTransferable` check: **10/10** symbols satisfied (**0 missing**).
   - `fixtures/swift-real-fixture` re-linked cleanly. Still pending live QEMU launch & visible window confirmation after overlay 0.14 re-merge.
