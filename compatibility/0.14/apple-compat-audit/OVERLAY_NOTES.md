# overlay-014 manifest discrepancy: MetricKit / SkyLight / libSystem.B.dylib (read-only investigation)

Investigated read-only on 2026-12-23. Nothing in `overlay-014/`, the SDK, or `compatibility/0.14` was modified.
Inputs: `/workspace/openmacos-work/overlay-014/manifest.json` + `payload/`, `/workspace/openmacos/compatibility/0.14/README.md`,
`/workspace/openmacos/compatibility/0.14/tools/merge_014.py`, the per-workstream manifest fragments, and the local symbol-inspection copies in
`inventory/pd-bins/` and `inventory/overlay-bins/` (hashes below are truncated sha256).

## What the 0.14 README says
- Line 10: "PureDarwin 2026.12 already ships newer `libSystem.B.dylib`, `CoreMedia`, `CoreML`, `MetricKit` ... OpenMac 0.14 **never** overwrites them with older OpenMac 0.13 copies; all framework extensions are chained sequentially via `append-reexport.py` onto PureDarwin 2026.12's native Mach-O binaries."
- Line 7 describes the Word workstream as shipping an "**enhanced `MetricKit`**".
- Line 6 lists "`libSystem.B.dylib` sandbox-extension compatibility" and "`SkyLight` `_SLSGetDisplayLink`" as Chrome runtime fixes.

So the README rules out *older 0.13 copies*, not every replacement. The manifest nevertheless contains entries that replace the files at the native paths.

## Manifest entries (overlay-014/manifest.json)
| file | target | payload sha256 | `previous` (native) sha256 |
|---|---|---|---|
| MetricKit | /System/Library/Frameworks/MetricKit.framework/Versions/A/MetricKit | 663f0183a0bd2dba | 8e03b3a773b39a71 |
| SkyLight | /System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight | f22061165e550d78 | 91e94df1cfd3d531 |
| libSystem.B.dylib | /usr/lib/libSystem.B.dylib | d57398f568a1a699 | 1a083b46cb0bf986 |

`previous` equals the sha256 of the SDK/PureDarwin native file in all three cases (verified against `sdk/` and `inventory/pd-bins/`), so each entry overwrites an existing native file.

## MetricKit: REPLACES the native binary (not chained)
- Native PureDarwin MetricKit: 11,344 bytes, sha 8e03b3a773b39a71, 12 exports = 6 classes (`MXMetricManager`, `MXDiagnostic`, `MXCrashDiagnostic`, `MXHangDiagnostic`, `MXCPUExceptionDiagnostic`, `MXDiskWriteExceptionDiagnostic`) + metaclasses. `MXMetricManager` implements `sharedManager`, `addSubscriber:`, `removeSubscriber:`, `pastPayloads`, `pastDiagnosticPayloads`.
- Overlay payload MetricKit: 34,448 bytes, sha 663f0183a0bd2dba, 20 exports = the same 6 classes plus `MXCallStackTree`, `MXDiagnosticPayload`, `MXMetaData`, `MXMetricPayload`. It implements many accessors on the diagnostic/payload classes (e.g. `-[MXCrashDiagnostic signal]`, `-[MXMetricPayload timeStampBegin]`, `-[MXCallStackTree JSONRepresentation]`).
- It has **no LC_REEXPORT_DYLIB** and does not reference the native MetricKit, so it is a full replacement, not an extension.
- Every native class is also defined by the replacement, so the replacement is a superset at class level. Whether it is a behavioural superset of every native method was not checked method-by-method.
- Origin: identical bytes (663f0183a0bd2dba) in `parallel-word/out/MetricKit` and `parallel-word/swift-real/out/payload/MetricKit`. The Word fragment lists it **without** a `previous` field, and `merge_014.py` treats such entries as "standalone file (or overriding an existing SDK stub like MetricKit/libsqlite3/libxml2)"; the merger then records `previous` because the SDK target exists.
- Assessment: this conflicts with the README's "chained, never overwritten" wording, though not necessarily with its intent (the README forbids *older 0.13 copies*, and line 7 calls this an enhanced MetricKit). Recommendation for the overlay owners: either re-home the added classes into a chained companion re-exported by the native MetricKit, or amend the README to state that MetricKit is intentionally replaced by a superset. Not changed here.

## SkyLight: REPLACES the native binary with a different implementation of the same single export
- Native: 4,216 bytes, sha 91e94df1cfd3d531, exports only `_SLSGetDisplayLink`, depends only on libSystem.B. Disassembly of `_SLSGetDisplayLink`: `xorl %eax, %eax; retq` (always returns NULL).
- Overlay: 16,776 bytes, sha f22061165e550d78, exports only `_SLSGetDisplayLink`, adds a dependency on CoreVideo. Its `_SLSGetDisplayLink` calls `CVDisplayLinkCreateWithCGDisplay` / `CVDisplayLinkCreateWithActiveCGDisplays` and returns the created display link (or NULL).
- No re-exports; direct replacement. Origin: identical bytes in `parallel-chrome/runtime-fixes/out/payload/SkyLight`, whose fragment carries `previous` = native hash; `merge_014.py` classifies a `previous` entry with no added re-exports as "Direct binary replacement (e.g., SkyLight patched binary)".
- Assessment: intentional functional replacement of a 1-symbol stub. Export set unchanged (still 1 symbol), behaviour changed from NULL to a CoreVideo display link.

## libSystem.B.dylib: patched copy of the native PureDarwin binary with 2 added LC_REEXPORT_DYLIB commands
- Native: 111,136 bytes, sha 1a083b46cb0bf986, 37 load commands, 23 LC_REEXPORT_DYLIB entries (libsystem_platform ... libdyld).
- Overlay: 111,136 bytes (same size), sha d57398f568a1a699, 39 load commands. It is the native binary with load-command edits:
  - **Load command index 12** (the first LC_REEXPORT_DYLIB slot; indices 0-2 are segments, 3 is LC_ID_DYLIB) now points to `/usr/lib/libOpenMacSandboxExtCompat.dylib`, inserted ahead of `libsystem_platform`. So "index-0" is not accurate; it is the first *re-export* slot, at load-command index 12.
  - A new LC_REEXPORT_DYLIB for `/usr/lib/libOMW_System.dylib` is appended as the last load command (index 38).
  - 1,194 bytes differ, all within the header/load-command area (offsets 16-21 and 1092-2691); file size unchanged.
- `libOpenMacSandboxExtCompat.dylib` exports `_sandbox_extension_consume`, `_sandbox_extension_issue_file`, `_sandbox_extension_release`, `_OpenMacSandboxExtCompatVersion` (Chrome). `libOMW_System.dylib` exports only `_backtrace_image_offsets`; `merge_014.py` deliberately substitutes a minimal 1-symbol version "so it NEVER shadows PureDarwin 2026.12 libSystem.B.dylib".
- Origin: `merge_014.py` starts from `parallel-chrome/runtime-fixes/out/payload/libSystem.B.dylib` (sha ecb8ce152f144218, which already has the sandbox re-export in slot 12) and then chains `libOMW_System.dylib` (from the Word side, `parallel-word/out/libSystem.B.dylib` sha b29091ecc21d3278 has only the trailing libOMW_System re-export).
- Assessment: the native libSystem code and its own export (`___pd_libSystem_B_stub_placeholder`) and all 23 native re-exports are preserved; the overlay only adds re-exports. This is consistent with "extensions are chained", even though the file at the native path is rewritten.

## Summary
| Library | Manifest action | Native code preserved? | Note |
|---|---|---|---|
| MetricKit | full replacement by Word "enhanced" MetricKit (20 vs 12 exports, class superset) | no | contradicts README's chaining wording; review recommended |
| SkyLight | full replacement, same 1 export, new CoreVideo-backed implementation | no | intentional fix of a NULL-returning stub |
| libSystem.B.dylib | native copy + 2 added re-exports (sandbox compat at LC index 12, libOMW_System appended) | yes | chained extension, not an older copy |
