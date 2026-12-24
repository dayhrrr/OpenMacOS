# OpenMacOS clean-room Apple framework & symbol compatibility audit

Scope: PureDarwin 2026.12 (ProductVersion 26.5, build 25F74, Darwin 25.5.0 / XNU 12377), x86_64.
Everything here was produced read-only from the PureDarwin image, overlay-014, existing audits, logs and local app bundles.
No Apple binaries were copied into publishable output, disassembled for code reuse, or redistributed; stubs are written from public API names and documented default behaviour.

## Status after Phase 2
- **72/72** frameworks missing from PureDarwin 2026.12 and overlay-014 have a clean-room spec and a compile-verified x86_64 Mach-O stub (`build-test/verification.txt`: 74/74 passed, including the CoreAnimation and OSLog re-export umbrellas).
- **6/6** thin-framework companions compile-verified (`build-test/thin-companions/verification.txt`): WebKit, PDFKit, AVFAudio, AVKit, ColorSync, CloudKit. They are separate `/usr/lib/libOMWThin_*.dylib` libraries and export nothing the native frameworks already export.
- `LinkPresentation` nullability warning fixed (`userInfo:nil` -> `userInfo:@{}`); no stub or companion source emits compiler warnings now.
- Overlay manifest discrepancy documented in `OVERLAY_NOTES.md`.
- Next-wave targets for real behaviour: `NEXT_WAVE_TARGETS.md`.
- Stub verification remains compilation plus Mach-O inspection (filetype, CPU, install_name, re-exports, expected exports, overlap with native exports). The stubs are **placeholders**.
- `tools/integrate_stubs_overlay.py` copies built stubs into `overlay/` for `merge_014.py`. `_PhotosUI_SwiftUI` links against a local OpenMac 0.13 PhotosUI extracted from `builds/OpenMac-0.13-Test-Overlay.zip`.
- `build_all.sh` and generated `build.sh` files honor `OPENMAC_SDK` / `OPENMAC_AVAILABILITY_H` instead of hardcoded author paths.

## Files
- `FRAMEWORK_MATRIX.md`, `framework_matrix.json` - per-framework status, tier, export/class counts, gaps, caveats, stub spec, Phase 2 results.
- `gen_framework_stub.py` - declarative JSON spec -> Objective-C/C source + Makefile + build.sh (clang-19 / ld64.lld-19, x86_64-apple-macos26.5, sysroot `/workspace/openmacos-work/sdk`). Refuses protected native libraries. Phase 2 adds optional `reexport_link_paths` for re-exporting another clean-room stub that is not in the sysroot.
- `tools/gen_thin_companion.py` - builds thin-framework companion dylibs; installs missing methods on existing native classes at load time with `class_addMethod` only if absent.
- `specs/` - 74 framework specs (72 missing + CoreAnimation + OSLog) + `appkit_foundation_quartzcore_gap_audit.json`.
- `specs/thin-companions/` - 6 companion specs + `AppKit_Foundation_QuartzCore_gaps.json` (design/gap record only).
- `generated/` - generated sources, build scripts and built dylibs (dylibs and .o are not for publishing).
- `build-test/` - copies of built dylibs + verification reports; `build-test/selftest/` shows the protected-library refusal and Swift metadata placeholder export.
- `inventory/` - listings and JSON inventories; `pd-bins/` and `overlay-bins/` are local read-only binary reference copies and must never be published.
- `tools/` - inventory, symbol, gap, verification and Phase 2 scan/spec scripts.
- `OVERLAY_NOTES.md` - MetricKit / SkyLight / libSystem.B.dylib manifest findings.
- `PUBLISH_ALLOWLIST.txt` - pure-source files safe to push.

## Reproduce
```
python3 tools/make_phase2_specs.py            # rewrite Phase 2 missing-framework specs
python3 tools/make_thin_companion_specs.py    # rewrite thin companion specs
./build_all.sh                                # generate, build and verify stubs + companions
python3 tools/build_matrix.py                 # regenerate matrix (Phase 2 sections are appended separately)
```
`make` is not installed on this machine, so builds use `build.sh` (clang-19 and ld64.lld-19 directly).

## Limits
Stubs only help with dyld binding, dlopen, class lookup and optional/weak calls. They do not implement Metal GPU work, a web engine, media codecs, Apple online services (iCloud, APNs, Maps, Music), TCC, keychain or code-signing policy.
Swift-dominant frameworks (SwiftUICore, SwiftData, Symbols, ...) get library-level placeholders only; real Swift ABI symbols need Swift-built clean-room modules.
