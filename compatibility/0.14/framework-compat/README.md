# OpenMacOS framework compatibility runtime

Clean-room implementations and tooling for running real macOS apps on PureDarwin 2026.12.
This layer sits beside the 0.14 stub audit: stubs still resolve dyld, while the engines here
provide actual object state, geometry, parsing, and callbacks.

Nothing in this directory copies Apple binaries or copyrighted application code.

## What is implemented

Portable C engines (`src/`) cover:

- CoreGraphics geometry and affine transforms
- CoreAnimation/QuartzCore layer trees (bounds, position, opacity, hit testing)
- CoreText-style line layout
- PDF page tree, MediaBox, and text extraction (including FlateDecode)
- Uniform Type Identifiers
- EventKit local calendar store
- MapKit map-point math and regions
- File-backed generic-password keychain
- Combine-style publishers (`Just`, `map`, `PassthroughSubject`)
- SwiftUI stack/padding/frame layout
- Observation notifications
- PCM WAVE parsing for AVAudioPlayer
- Foundation name formatting and extension completion
- Network path snapshots
- Accessibility trees
- WebKit navigation history
- CoreImage CPU filters
- CoreVideo pixel buffers
- Metal CPU buffers and blit copies
- SceneKit node graphs
- JavaScriptCore arithmetic and string concatenation
- CoreGraphics bitmap contexts and PDF page rendering
- HTML parsing, NaturalLanguage, DataDetection, QuickLook thumbnails, ColorSync ICC
- CoreMotion/CoreTelephony honest hardware status, notifications, GameplayKit RNG
- Local stores for Accounts, Contacts, HealthKit, HomeKit, PassKit, Social, FileProvider
- ARM64 Mach-O loading, AArch64 interpretation, and x86_64 translation (`translate/`)
- `build_missing_frameworks.sh` compiles all 74 audit stubs as Darwin dylibs
- `tools/gen_swift_abi.py` exports the inventoried Swift ABI symbols
- Software layer compositor (`omw_present_layers`) for window presentation
- Minimal ARM64 libSystem (`translate/libsystem_arm64.c`) and dyld undefined-symbol inspection
- Real SQLite 3.49 and libxml2 2.13.5 Darwin dylibs, plus an HTTP libcurl subset
- AppKit launch bridge with `NSHostingView` / `NSHostingController`

Darwin Objective-C wrappers live in `darwin/` and compile to Mach-O dylibs against a
PureDarwin sysroot.

Run an ARM64 Darwin binary on this x86_64 host:

```sh
./build/host/omw-run path/to/arm64-macho
```

## Status values

The database in `db/compatibility.json` uses:

`missing` → `placeholder` → `partially implemented` → `functionally implemented` → `runtime verified`

Default-return stubs stay `placeholder`. They are never marked complete.

## Build and test

```sh
# Host unit tests (Linux)
bash compatibility/0.14/framework-compat/build_host.sh

# Darwin Mach-O compile against a PureDarwin SDK
export OPENMAC_SDK=/path/to/sdk
bash compatibility/0.14/framework-compat/build_darwin.sh

# Full regression
bash compatibility/0.14/framework-compat/run_all.sh
```

Inspect a Mach-O binary:

```sh
python3 compatibility/0.14/framework-compat/tools/macho_inspect.py /path/to/binary --summary
```

Scan a tree of app binaries and rank unresolved symbols:

```sh
python3 compatibility/0.14/framework-compat/tools/scan_and_prioritize.py /path/to/App.app --app Word
```

## Limits

- SwiftUI/SwiftUICore still need Swift-built ABI modules for the 1,979 imported Swift symbols.
  The C layout engine is real, but it is not a drop-in Swift ABI replacement.
- WebKit companions track history and navigation objects; they do not embed a full web engine.
- MapKit search/tiles and CloudKit/iCloud remain unavailable without Apple services.
- Metal here is a CPU device for buffers and blits, not a GPU driver.
