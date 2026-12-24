#!/usr/bin/env python3
"""Build framework_matrix.json + FRAMEWORK_MATRIX.md from the read-only inventory."""
import json, os, subprocess
B = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
inv = json.load(open(f'{B}/inventory/pd_inventory.json'))
sym = json.load(open(f'{B}/inventory/symbols.json'))
ref = json.load(open(f'{B}/inventory/reference_compare.json'))
logg = json.load(open(f'{B}/inventory/log_gaps.json'))

pd_public = {}   # name -> record
for k in ('frameworks',):
    for fw, r in inv[k].items():
        pd_public[fw] = r
pd_public['HIToolbox'] = {'binary': 'Carbon subframework', 'defined_external_symbols': 124}
for fw, lib in (('Foundation','usr_libFoundation.dylib'),('CoreGraphics','usr_libCoreGraphicsObjC.dylib'),('CoreData','usr_libCoreDataObjC.dylib'),('IOKit','usr_libIOKitCF.dylib')):
    pd_public[fw] = {'binary': '/usr/lib/' + lib[4:], 'defined_external_symbols': sym['pd-bins'][lib]['n_exports'], 'symlink': True}
pd_private = list(inv['private_frameworks'].keys())

overlay_added = {
 'CoreTransferable': 'overlay-014 new framework (28 Swift ABI exports: Transferable protocol descriptors, Never/URL conformances, NSItemProvider extensions)',
 'Kerberos': 'overlay-014 new framework (2 exports: krb5_init_context, krb5_free_context)',
 'NetFS': 'overlay-014 new framework (1 export: NetFSMountURLSync)',
 'PhotosUI': 'overlay-014 new framework (PHPickerViewController + Swift PHPicker symbols)',
 '_StoreKit_SwiftUI': 'overlay-014 new framework (2 Swift exports: refundRequestSheet)',
 'HIServices': 'overlay-014 new ApplicationServices subframework (re-exports ApplicationServices)',
}
overlay_private_added = {'ViewBridge': 'overlay-014 new private framework (NSRemoteView, NSRemoteViewController, NSViewBridge)',
                         'login': 'overlay-014 new private framework (SAC* screen-lock functions)'}
overlay_chained = ['Accelerate','Accessibility','AppIntents','AppKit','ApplicationServices','CFNetwork','CoreML','CoreServices','Foundation','IOSurface','ImageIO','MetalPerformanceShaders','OpenGL','PDFKit','StoreKit','SwiftUI','WebKit','WidgetKit','CoreGraphics','SkyLight','MetricKit','libSystem.B.dylib','libswiftAppKit','libswiftCoreGraphics','libswiftQuartzCore','libswiftUniformTypeIdentifiers']
overlay_swift_added = ['libswiftCallKit','libswiftCoreLocation','libswiftIntents','libswiftMapKit','libswiftSpatial']

ALIAS = {
 'CoreAnimation': 'No CoreAnimation.framework; CA* classes are exported by PureDarwin QuartzCore',
 'OSLog': 'No OSLog.framework; os_log C API is in /usr/lib/system/libsystem_trace.dylib (re-exported by libSystem.B.dylib); libswiftOSLog.dylib is a 1-symbol stub',
 'Observation': 'No Observation.framework; /usr/lib/swift/libswiftObservation.dylib present (51 exports)',
 'ObjectiveC': 'No ObjectiveC.framework; /usr/lib/libobjc.A.dylib present (743 exports)',
 'WebKitLegacy': 'No WebKitLegacy.framework; legacy WebView/WebFrame/WebPreferences classes exported by PureDarwin WebKit',
 'CoreAudioTypes': 'Header-only framework on macOS (no binary expected)',
}
T0 = {'AppKit','Foundation','CoreFoundation','CoreGraphics','QuartzCore','CoreAnimation','SwiftUI','SwiftUICore','CoreTransferable','Accessibility','CoreText','CoreImage','Network','Security','UniformTypeIdentifiers','ApplicationServices','CoreServices','HIToolbox','Carbon','HIServices','SkyLight','IOSurface'}
T1 = {'AVFoundation','AVFAudio','AVKit','CoreMedia','CoreAudio','CoreVideo','AudioToolbox','Metal','MetalKit','MetalPerformanceShaders','WebKit','WebKitLegacy','JavaScriptCore','ImageIO','PDFKit','ColorSync','AuthenticationServices','LocalAuthentication','OSLog','Combine','CryptoKit','CFNetwork','SystemConfiguration','CoreData','VideoToolbox','MediaToolbox','SecurityInterface','QuickLookUI','QuickLookThumbnailing','QuickLook'}
def tier(n):
    if n in T0: return 0
    if n in T1: return 1
    return 2

# partial judgement: thin exported surface relative to Apple's public API, based on export/class counts + known gaps
PARTIAL_NOTES = {
 'PDFKit': 'Only PDFDocument class exported (2 symbols); PDFView supplied by overlay libOMW_PDFKit. No PDF rendering verified.',
 'AVKit': 'Only AVPlayerView exported (2 symbols).',
 'CloudKit': 'Only CKContainer, CKDatabase + 2 constants (6 symbols). Requires Apple iCloud servers/accounts; cannot be functional with stubs.',
 'QuickLookUI': 'Only QLPreviewPanel (2 symbols).',
 'SafariServices': 'Only SFUniversalLink (2 symbols).',
 'ColorSync': '8 symbols (display UUID + profile keys); no profile matching engine verified.',
 'Accessibility': '9 symbols in PD; overlay adds libOMW_A11y (Accessibility Swift attribute/notification symbols). No AX server/VoiceOver bridge on PureDarwin.',
 'LocalAuthentication': 'LAContext + LAErrorDomain (7 symbols). No Secure Enclave/biometrics/TCC.',
 'CoreWLAN': 'CWWiFiClient (3 symbols).',
 'ImageIO': '23 symbols in PD + overlay companions add CGImageSourceCreateIncremental/UpdateData. Codec coverage unverified.',
 'WebKit': '58 symbols / 16 classes; WKNavigationAction, WKScriptMessage, WKDownload, WKOpenPanelParameters not exported. Backed by WebKitGTK libs present in /usr/lib; behaviour not verified.',
 'MetalPerformanceShaders': '8 symbols / 3 classes in PD; overlay adds MPSImageAreaMax/Min/Box/Convolution.',
 'CoreImage': '54 symbols; CIContext/CIImage/CIFilter/CIColor present. Filter catalogue coverage unverified.',
 'CryptoTokenKit': 'TKTokenWatcher (2 symbols).',
 'CallKit': 'CXCall, CXCallObserver (4 symbols).',
 'GLKit': '0 exports (empty).',
 'QTKit': '0 exports (empty, deprecated API).',
 'AVFAudio': 'Re-exports AVFoundation; 11 constants; AVAudioPlayer class not found in AVFAudio or AVFoundation exports.',
 'MetricKit': 'PD native 12 symbols (6 classes); overlay-014 payload MetricKit (Word "enhanced MetricKit", 20 symbols, 10 classes) REPLACES the native file (no re-export of native). See OVERLAY_NOTES.md.',
 'SkyLight': 'Private; PD native exports only _SLSGetDisplayLink (returns NULL); overlay-014 replaces it with a CoreVideo-backed _SLSGetDisplayLink.',
}
THIN = {'PDFKit','AVKit','CloudKit','QuickLookUI','SafariServices','ColorSync','Accessibility','LocalAuthentication','CoreWLAN','ImageIO','WebKit','MetalPerformanceShaders','CryptoTokenKit','CallKit','GLKit','QTKit','AVFAudio','ScriptingBridge','ExceptionHandling','LocalAuthenticationEmbeddedUI','_QuickLook_SwiftUI'}

GAPS = {
 'AppKit': {
   'runtime_unrecognized_selectors_seen': ['-[NSStatusItem _update] (Chrome)','-[NSTitlebarAccessoryViewController identifier] (Ghostty)','-[NSToolbarItem setBordered:] (Word)','-[NSButtonCell accessibilitySetOverrideValue:forAttribute:] (Word)','-[NSColor_CGColor colorWithSystemEffect:] (Word)','-[CUITaskPaneSplitView safeAreaLayoutGuide] (Word)','-[CUIFlyoutAnchorCell setAccessibilityLabel:] (Word)'],
   'static_missing_before_overlay': ['NSMediaLibraryBrowserController','NSScrubberFlowLayout','NSTextAttachmentViewProvider','NSTextLayoutFragment','NSTextLineFragment','NSTextParagraph','NSDrawNinePartImage','NSAccessibilityHeadingRole (weak)','34 Swift AppKit attribute-scope symbols','NSWindowTabGroup + tab selectors (Ghostty)'],
   'current_state': 'overlay-014 chains companion dylibs; runtime fixes add many selectors via class_addMethod. Word r36 still has layout defects (WDFlipView nan width, CUIRibbonTabBarView 10002px height) under active repair by another agent.',
 },
 'Foundation': {
   'runtime_unrecognized_selectors_seen': ['-[NSLocale regionCode] (Word)','-[NSCFString stringByAddingPercentEscapesUsingEncoding:] (Word)','-[NSFileManager componentsToDisplayForPath:] (Word)'],
   'static_missing_before_overlay': ['4 Swift Foundation symbols (Word)','NSMeasurementFormatter (Ghostty)'],
   'classes_not_exported_in_PD': ['NSPersonNameComponentsFormatter','NSExtensionContext'],
 },
 'QuartzCore': {
   'runtime_unrecognized_selectors_seen': ['-[ASLayerTexture setAffineTransform:] (Word; ASLayerTexture appears app-defined, layer transform path)'],
   'notes': 'PD QuartzCore exports 312 symbols / 35 classes incl. CALayer, CAMetalLayer, CATransaction, CADisplayLink. Presentation goes through PureDarwin WindowServer/neuswc, not Apple WindowServer.',
 },
 'SwiftUI': {'static_missing_before_overlay': ['148 strong + 44 weak Swift symbols (Word)'], 'runtime': ['SwiftUI.View.focusedValue missing (Ghostty r13)']},
 'CoreTransferable': {'runtime': ['Never:CoreTransferable conformance witness missing (0.14 run3, before overlay)'], 'current_state': 'overlay adds CoreTransferable with 28 Swift ABI exports'},
 'CoreMedia': {'runtime': ['_CMAudioFormatDescriptionGetStreamBasicDescription missing in 0.13 evidence; README says PD 2026.12 native CoreMedia has it']},
 'libSystem.B.dylib': {'static_missing_before_overlay': ['Chrome: 19 strong sandbox/mach-o/atomic symbols', 'Word: 18 strong libc/mach symbols']},
}

SERVICE_DEP = {
 'CloudKit':'Apple iCloud servers + account','Metal':'GPU driver / shader translation (PureDarwin maps to Vulkan llvmpipe)','MetalKit':'Metal',
 'MetalPerformanceShaders':'Metal compute','MetalPerformanceShadersGraph':'Metal','MapKit':'Apple Maps tile/search services','StoreKit':'App Store servers/receipts',
 '_StoreKit_SwiftUI':'App Store','EventKit':'Calendar database/daemon (calaccessd) + TCC','Contacts':'AddressBook database + TCC','ContactsUI':'Contacts + TCC',
 'Photos':'Photo library daemon + TCC','PhotosUI':'Photos','UserNotifications':'Notification daemon (usernoted) + TCC','LocalAuthentication':'Secure Enclave/biometrics + auth daemon',
 'AuthenticationServices':'Credential provider / passkey services','CoreLocation':'locationd + TCC','CoreBluetooth':'Bluetooth daemon/hardware + TCC','ScreenCaptureKit':'Window server capture + TCC',
 'AVFoundation':'Codecs/media pipeline','CoreMedia':'Media pipeline','VideoToolbox':'Hardware/software codecs','MediaToolbox':'Media pipeline','WebKit':'Web engine + multi-process IPC',
 'CoreML':'Model runtime','Vision':'ML models','NaturalLanguage':'Language models','SoundAnalysis':'ML models','Speech':'Speech models + TCC','GameKit':'Game Center servers',
 'iAd':'Apple servers','AdServices':'Apple servers','DeviceCheck':'Apple servers','NetworkExtension':'Kernel/network extension support','SystemExtensions':'Kernel extension approval',
 'Virtualization':'Hypervisor entitlement','FileProvider':'fileproviderd','ServiceManagement':'launchd services','Security':'Keychain daemon/trust store','ManagedSettings':'Screen Time daemons',
 'Accessibility':'AX server / TCC','SwiftData':'Core Data store','WidgetKit':'Widget host/extension process','AppIntents':'Shortcuts daemon','Translation':'Apple translation models',
 'WeatherKit':'Apple servers','MusicKit':'Apple Music servers','HomeKit':'HomeKit daemon','HealthKit':'Health database',
}

rows = []
names = sorted(set(ref['reference']) | set(pd_public) | set(overlay_added))
for n in names:
    in_pd = n in pd_public
    if n in overlay_added:
        status = 'overlay-added (absent from PureDarwin)'
        src = overlay_added[n]
    elif in_pd:
        chained = n in overlay_chained or (n=='CoreGraphics')
        if n in THIN or chained:
            status = 'present-partial/shimmed'
        else:
            status = 'present-native'
        src = 'PureDarwin 2026.12 root.ext4 (identical to puredarwin-2026.12.img partition 2)'
        if chained: src += '; overlay-014 chains companion re-export dylibs'
    elif n in ALIAS:
        status = 'missing-as-framework (API reachable elsewhere)'
        src = ALIAS[n]
    else:
        status = 'missing'
        src = 'not present in PureDarwin 2026.12 /System/Library/Frameworks nor overlay-014'
    rec = pd_public.get(n, {})
    alias = None
    if n == 'OSLog': alias = 'os_log C API exported by /usr/lib/system/libsystem_trace.dylib (via libSystem.B.dylib); /usr/lib/swift/libswiftOSLog.dylib is a 1-symbol force-load stub; no OSLog.framework'
    if n == 'Observation': alias = '/usr/lib/swift/libswiftObservation.dylib present (51 exports); no Observation.framework'
    if n == 'ObjectiveC': alias = '/usr/lib/libobjc.A.dylib present (743 exports)'
    if n == 'WebKitLegacy': alias = 'Legacy WebView/WebFrame/WebPreferences classes are exported by WebKit.framework'
    if n == 'CoreAudioTypes': alias = 'Header-only framework on macOS'
    rows.append({
        'framework': n, 'status': status, 'alias_note': ALIAS.get(n),
        'tier': tier(n),
        'pd_defined_external_symbols': rec.get('defined_external_symbols'),
        'pd_objc_classes': (len(sym['pd-bins'].get({'Foundation':'usr_libFoundation.dylib','CoreGraphics':'usr_libCoreGraphicsObjC.dylib','CoreData':'usr_libCoreDataObjC.dylib','IOKit':'usr_libIOKitCF.dylib'}[n], {}).get('objc_classes', [])) if n in ('Foundation','CoreGraphics','CoreData','IOKit') else len(sym['pd-bins'].get('fra_'+n, {}).get('objc_classes', []))) if in_pd else None,
        'source_of_truth': src,
        'known_gaps': GAPS.get(n), 'caveat': PARTIAL_NOTES.get(n),
        'service_dependency': SERVICE_DEP.get(n),
        'stub_spec': f'specs/{n}.json' if os.path.exists(f'{B}/specs/{n}.json') else None,
    })
for n, note in overlay_private_added.items():
    rows.append({'framework': n + ' (PrivateFrameworks)', 'status': 'overlay-added (absent from PureDarwin)', 'tier': 0, 'source_of_truth': note, 'alias_note': None, 'pd_defined_external_symbols': None, 'pd_objc_classes': None, 'known_gaps': None, 'caveat': None, 'service_dependency': None, 'stub_spec': None})
for n in pd_private:
    rows.append({'framework': n + ' (PrivateFrameworks)', 'status': 'present-native (private)', 'tier': 2, 'source_of_truth': 'PureDarwin 2026.12 PrivateFrameworks', 'alias_note': None,
                 'pd_defined_external_symbols': inv['private_frameworks'][n].get('defined_external_symbols'), 'pd_objc_classes': len(sym['pd-bins'].get('pri_'+n,{}).get('objc_classes',[])), 'known_gaps': None, 'caveat': 'SkyLight REPLACED by overlay-014: native _SLSGetDisplayLink returns NULL; overlay version (same single export) creates a CoreVideo display link. See OVERLAY_NOTES.md.' if n=='SkyLight' else None, 'service_dependency': None, 'stub_spec': None})

from collections import Counter
ref_rows = [r for r in rows if r['framework'] in ref['reference']]
counts = {
 'reference_frameworks_checked': len(ref_rows),
 'reference_present_in_puredarwin': sum(1 for r in ref_rows if r['status'].startswith('present')),
 'reference_present_native_unshimmed_not_thin': sum(1 for r in ref_rows if r['status']=='present-native'),
 'reference_present_partial_or_shimmed': sum(1 for r in ref_rows if r['status']=='present-partial/shimmed'),
 'reference_present_by_tier': {str(t): sum(1 for r in ref_rows if r['status'].startswith('present') and r['tier']==t) for t in (0,1,2)},
 'reference_missing_by_tier': {str(t): sum(1 for r in ref_rows if r['status']=='missing' and r['tier']==t) for t in (0,1,2)},
 'reference_added_by_overlay_014': sum(1 for r in ref_rows if r['status'].startswith('overlay-added')),
 'reference_missing_everywhere': sum(1 for r in ref_rows if r['status']=='missing'),
 'reference_missing_as_framework_but_api_elsewhere': sum(1 for r in ref_rows if r['status'].startswith('missing-as-framework')),
 'puredarwin_public_framework_dirs': len(inv['frameworks']),
 'puredarwin_public_frameworks_including_HIToolbox_subframework': len(pd_public),
 'puredarwin_public_frameworks_with_no_binary': sorted(f for f,r in inv['frameworks'].items() if not r.get('binary')),
 'puredarwin_private_frameworks': len(pd_private),
 'puredarwin_usr_lib_dylibs': len(inv['usr_lib']),
 'puredarwin_usr_lib_swift_dylibs': len(inv['swift']),
 'overlay_014_payload_files': len(sym['overlay-bins']),
 'overlay_014_added_public_frameworks_or_subframeworks': len(overlay_added),
 'overlay_014_added_private_frameworks': len(overlay_private_added),
 'overlay_014_added_swift_overlay_dylibs': overlay_swift_added,
 'overlay_014_chained_native_targets': overlay_chained,
 'missing_list': sorted(r['framework'] for r in ref_rows if r['status']=='missing'),
}
json.dump({'target': 'PureDarwin 2026.12 (ProductVersion 26.5, build 25F74, Darwin 25.5.0)', 'counts': counts, 'frameworks': rows}, open(f'{B}/framework_matrix.json','w'), indent=1)

def esc(x):
    return '' if x is None else str(x).replace('|','\\|').replace('\n',' ')
md = ['# OpenMacOS clean-room macOS framework compatibility matrix',
 '', 'Target: **PureDarwin 2026.12** (ProductVersion 26.5, build 25F74, Darwin 25.5.0 / XNU 12377), x86_64.',
 '', 'Sources (all read-only): root partition of `puredarwin-2026.12.img` (GPT partition 2; byte-identical to `/workspace/openmacos-work/root.ext4`), listed with `debugfs`; exported-symbol and ObjC-class names read with `llvm-nm-19`/`llvm-objdump-19`; `overlay-014/manifest.json` + payload; existing audit JSONs under `parallel-{runtime,chrome,ghostty,word}`; serial logs in `/workspace/openmacos-logs` and `/workspace/openmacos-work`.',
 '', 'Status meanings:',
 '- `present-native`: framework binary exists in PureDarwin 2026.12 and is not modified by overlay-014. This does **not** mean API-complete or behaviourally correct.',
 '- `present-partial/shimmed`: exists in PureDarwin but has a thin export surface, or overlay-014 chains companion re-export dylibs onto it.',
 '- `overlay-added`: absent from PureDarwin; supplied only by the OpenMac overlay-014.',
 '- `missing`: absent from both.', '',
 '## Counts', '']
for k,v in counts.items():
    if isinstance(v, list) and k=='missing_list':
        md.append(f'- **{k}** ({len(v)}): ' + ', '.join(v))
    else:
        md.append(f'- **{k}**: {json.dumps(v) if isinstance(v, list) else v}')
md += ['', '## Matrix', '', '| Framework | Status | Tier | PD exports | PD ObjC classes | Caveat / alias | Service dependency | Stub spec |', '|---|---|---|---|---|---|---|---|']
for r in rows:
    cav = '; '.join(x for x in [r.get('caveat'), r.get('alias_note')] if x)
    md.append(f"| {r['framework']} | {r['status']} | {r['tier']} | {esc(r['pd_defined_external_symbols'])} | {esc(r['pd_objc_classes'])} | {esc(cav)} | {esc(r['service_dependency'])} | {esc(r['stub_spec'])} |")
md += ['', '## Known symbol / selector gaps (observed)', '']
for k,v in GAPS.items():
    md.append(f'### {k}')
    for kk, vv in v.items():
        md.append(f'- {kk}: ' + ('; '.join(vv) if isinstance(vv, list) else vv))
    md.append('')
md += ['## What stubs can and cannot do', '',
 '- Stubs can satisfy dyld library/symbol binding, `dlopen`, `NSClassFromString` lookups and weak-linked optional calls, so an app can get past launch-time linking.',
 '- Stubs cannot provide real behaviour: Metal GPU execution, a WebKit engine, AVFoundation/VideoToolbox codecs, CloudKit/StoreKit/GameKit/MapKit Apple services, TCC permission prompts, iCloud, keychain/code-signing policy, notification/calendar/contacts daemons. Those need real clean-room implementations or OS services.',
 '- None of the generated stubs has been loaded in PureDarwin/QEMU yet; verification so far is compile + Mach-O export/install_name inspection only.', '']
open(f'{B}/FRAMEWORK_MATRIX.md','w').write('\n'.join(md))
print(json.dumps({k:v for k,v in counts.items() if k not in ('missing_list','overlay_014_chained_native_targets')}, indent=1))
print('missing:', counts['missing_list'])
