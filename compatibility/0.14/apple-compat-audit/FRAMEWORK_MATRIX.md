# OpenMacOS clean-room macOS framework compatibility matrix

Target: **PureDarwin 2026.12** (ProductVersion 26.5, build 25F74, Darwin 25.5.0 / XNU 12377), x86_64.

Sources (all read-only): root partition of `puredarwin-2026.12.img` (GPT partition 2; byte-identical to `/workspace/openmacos-work/root.ext4`), listed with `debugfs`; exported-symbol and ObjC-class names read with `llvm-nm-19`/`llvm-objdump-19`; `overlay-014/manifest.json` + payload; existing audit JSONs under `parallel-{runtime,chrome,ghostty,word}`; serial logs in `/workspace/openmacos-logs` and `/workspace/openmacos-work`.

Status meanings:
- `present-native`: framework binary exists in PureDarwin 2026.12 and is not modified by overlay-014. This does **not** mean API-complete or behaviourally correct.
- `present-partial/shimmed`: exists in PureDarwin but has a thin export surface, or overlay-014 chains companion re-export dylibs onto it.
- `overlay-added`: absent from PureDarwin; supplied only by the OpenMac overlay-014.
- `missing`: absent from both.

## Counts

- **reference_frameworks_checked**: 179
- **reference_present_in_puredarwin**: 96
- **reference_present_native_unshimmed_not_thin**: 61
- **reference_present_partial_or_shimmed**: 35
- **reference_present_by_tier**: {'0': 17, '1': 26, '2': 53}
- **reference_missing_by_tier**: {'0': 1, '1': 2, '2': 69}
- **reference_added_by_overlay_014**: 5
- **reference_missing_everywhere**: 72
- **reference_missing_as_framework_but_api_elsewhere**: 6
- **puredarwin_public_framework_dirs**: 102
- **puredarwin_public_frameworks_including_HIToolbox_subframework**: 103
- **puredarwin_public_frameworks_with_no_binary**: ["DriverKit", "Kernel", "System"]
- **puredarwin_private_frameworks**: 7
- **puredarwin_usr_lib_dylibs**: 167
- **puredarwin_usr_lib_swift_dylibs**: 43
- **overlay_014_payload_files**: 82
- **overlay_014_added_public_frameworks_or_subframeworks**: 6
- **overlay_014_added_private_frameworks**: 2
- **overlay_014_added_swift_overlay_dylibs**: ["libswiftCallKit", "libswiftCoreLocation", "libswiftIntents", "libswiftMapKit", "libswiftSpatial"]
- **overlay_014_chained_native_targets**: ["Accelerate", "Accessibility", "AppIntents", "AppKit", "ApplicationServices", "CFNetwork", "CoreML", "CoreServices", "Foundation", "IOSurface", "ImageIO", "MetalPerformanceShaders", "OpenGL", "PDFKit", "StoreKit", "SwiftUI", "WebKit", "WidgetKit", "CoreGraphics", "SkyLight", "MetricKit", "libSystem.B.dylib", "libswiftAppKit", "libswiftCoreGraphics", "libswiftQuartzCore", "libswiftUniformTypeIdentifiers"]
- **missing_list** (72): Accounts, AdServices, AdSupport, AppTrackingTransparency, BackgroundTasks, BusinessChat, ClassKit, Collaboration, ContactsUI, CoreAudioKit, CoreMotion, CoreTelephony, CreateML, DataDetection, DeviceCheck, EventKit, EventKitUI, ExecutionPolicy, ExposureNotification, ExtensionFoundation, ExternalAccessory, FileProvider, FinderSync, GameplayKit, HealthKit, HomeKit, IOUSBHost, IdentityLookup, InputMethodKit, InstallerPlugins, IntentsUI, LinkPresentation, MLCompute, ManagedSettings, MapKit, MapKitCoreLocation, MediaToolbox, MetalFX, MetalPerformanceShadersGraph, MultipeerConnectivity, MusicKit, NaturalLanguage, NearbyInteraction, NetworkExtension, NotificationCenter, OpenCL, PHASE, PassKit, PencilKit, PushKit, QuickLook, ReplayKit, SceneKit, ScreenSaver, SecurityFoundation, SensitiveContentAnalysis, SharedWithYou, ShazamKit, Social, SoundAnalysis, SwiftData, SwiftUICore, Symbols, SystemExtensions, TabularData, Translation, UserNotificationsUI, VideoSubscriberAccount, Virtualization, VisionKit, _MapKit_SwiftUI, _PhotosUI_SwiftUI

## Matrix

| Framework | Status | Tier | PD exports | PD ObjC classes | Caveat / alias | Service dependency | Stub spec |
|---|---|---|---|---|---|---|---|
| AVFAudio | present-partial/shimmed | 1 | 11 | 0 | Re-exports AVFoundation; 11 constants; AVAudioPlayer class not found in AVFAudio or AVFoundation exports. |  |  |
| AVFoundation | present-native | 1 | 202 | 38 |  | Codecs/media pipeline |  |
| AVKit | present-partial/shimmed | 1 | 2 | 1 | Only AVPlayerView exported (2 symbols). |  |  |
| Accelerate | present-partial/shimmed | 2 | 38 | 0 |  |  |  |
| Accessibility | present-partial/shimmed | 0 | 9 | 1 | 9 symbols in PD; overlay adds libOMW_A11y (Accessibility Swift attribute/notification symbols). No AX server/VoiceOver bridge on PureDarwin. | AX server / TCC |  |
| Accounts | missing | 2 |  |  |  |  | specs/Accounts.json |
| AdServices | missing | 2 |  |  |  | Apple servers | specs/AdServices.json |
| AdSupport | missing | 2 |  |  |  |  | specs/AdSupport.json |
| AddressBook | present-native | 2 | 55 | 1 |  |  |  |
| AppIntents | present-partial/shimmed | 2 | 740 | 0 |  | Shortcuts daemon |  |
| AppKit | present-partial/shimmed | 0 | 3632 | 364 |  |  |  |
| AppTrackingTransparency | missing | 2 |  |  |  |  | specs/AppTrackingTransparency.json |
| ApplicationServices | present-partial/shimmed | 0 | 155 | 0 |  |  |  |
| AudioToolbox | present-native | 1 | 126 | 0 |  |  |  |
| AudioUnit | present-native | 2 | 0 | 0 |  |  |  |
| AuthenticationServices | present-native | 1 | 100 | 32 |  | Credential provider / passkey services |  |
| BackgroundTasks | missing | 2 |  |  |  |  | specs/BackgroundTasks.json |
| BusinessChat | missing | 2 |  |  |  |  | specs/BusinessChat.json |
| CFNetwork | present-partial/shimmed | 1 | 91 | 0 |  |  |  |
| CallKit | present-partial/shimmed | 2 | 4 | 2 | CXCall, CXCallObserver (4 symbols). |  |  |
| Carbon | present-native | 0 | 0 | 0 |  |  |  |
| ClassKit | missing | 2 |  |  |  |  | specs/ClassKit.json |
| CloudKit | present-partial/shimmed | 2 | 6 | 2 | Only CKContainer, CKDatabase + 2 constants (6 symbols). Requires Apple iCloud servers/accounts; cannot be functional with stubs. | Apple iCloud servers + account |  |
| Cocoa | present-native | 2 | 0 | 0 |  |  |  |
| Collaboration | missing | 2 |  |  |  |  | specs/Collaboration.json |
| ColorSync | present-partial/shimmed | 1 | 8 | 0 | 8 symbols (display UUID + profile keys); no profile matching engine verified. |  |  |
| Combine | present-native | 1 | 1684 | 0 |  |  |  |
| Contacts | present-native | 2 | 14 | 4 |  | AddressBook database + TCC |  |
| ContactsUI | missing | 2 |  |  |  | Contacts + TCC | specs/ContactsUI.json |
| CoreAnimation | missing-as-framework (API reachable elsewhere) | 0 |  |  | No CoreAnimation.framework; CA* classes are exported by PureDarwin QuartzCore |  | specs/CoreAnimation.json |
| CoreAudio | present-native | 1 | 49 | 1 |  |  |  |
| CoreAudioKit | missing | 2 |  |  |  |  | specs/CoreAudioKit.json |
| CoreAudioTypes | missing-as-framework (API reachable elsewhere) | 2 |  |  | Header-only framework on macOS (no binary expected) |  |  |
| CoreBluetooth | present-native | 2 | 18 | 4 |  | Bluetooth daemon/hardware + TCC |  |
| CoreData | present-native | 1 | 194 | 25 |  |  |  |
| CoreFoundation | present-native | 0 | 2 | 0 |  |  |  |
| CoreGraphics | present-partial/shimmed | 0 | 628 | 3 |  |  |  |
| CoreHaptics | present-native | 2 | 15 | 4 |  |  |  |
| CoreImage | present-native | 0 | 54 | 7 | 54 symbols; CIContext/CIImage/CIFilter/CIColor present. Filter catalogue coverage unverified. |  |  |
| CoreLocation | present-native | 2 | 13 | 1 |  | locationd + TCC |  |
| CoreMIDI | present-native | 2 | 36 | 0 |  |  |  |
| CoreML | present-partial/shimmed | 2 | 18 | 9 |  | Model runtime |  |
| CoreMedia | present-native | 1 | 111 | 0 |  | Media pipeline |  |
| CoreMediaIO | present-native | 2 | 24 | 0 |  |  |  |
| CoreMotion | missing | 2 |  |  |  |  | specs/CoreMotion.json |
| CoreServices | present-partial/shimmed | 0 | 308 | 1 |  |  |  |
| CoreSpotlight | present-native | 2 | 15 | 3 |  |  |  |
| CoreTelephony | missing | 2 |  |  |  |  | specs/CoreTelephony.json |
| CoreText | present-native | 0 | 893 | 11 |  |  |  |
| CoreTransferable | overlay-added (absent from PureDarwin) | 0 |  |  |  |  |  |
| CoreVideo | present-native | 1 | 141 | 1 |  |  |  |
| CoreWLAN | present-partial/shimmed | 2 | 3 | 1 | CWWiFiClient (3 symbols). |  |  |
| CreateML | missing | 2 |  |  |  |  | specs/CreateML.json |
| CryptoKit | present-native | 1 | 1366 | 0 |  |  |  |
| CryptoTokenKit | present-partial/shimmed | 2 | 2 | 1 | TKTokenWatcher (2 symbols). |  |  |
| DataDetection | missing | 2 |  |  |  |  | specs/DataDetection.json |
| DeveloperToolsSupport | present-native | 2 | 28 | 0 |  |  |  |
| DeviceCheck | missing | 2 |  |  |  | Apple servers | specs/DeviceCheck.json |
| DiskArbitration | present-native | 2 | 95 | 0 |  |  |  |
| DriverKit | present-native | 2 |  | 0 |  |  |  |
| EventKit | missing | 2 |  |  |  | Calendar database/daemon (calaccessd) + TCC | specs/EventKit.json |
| EventKitUI | missing | 2 |  |  |  |  | specs/EventKitUI.json |
| ExceptionHandling | present-partial/shimmed | 2 | 5 | 1 |  |  |  |
| ExecutionPolicy | missing | 2 |  |  |  |  | specs/ExecutionPolicy.json |
| ExposureNotification | missing | 2 |  |  |  |  | specs/ExposureNotification.json |
| ExtensionFoundation | missing | 2 |  |  |  |  | specs/ExtensionFoundation.json |
| ExternalAccessory | missing | 2 |  |  |  |  | specs/ExternalAccessory.json |
| FileProvider | missing | 2 |  |  |  | fileproviderd | specs/FileProvider.json |
| FinderSync | missing | 2 |  |  |  |  | specs/FinderSync.json |
| ForceFeedback | present-native | 2 | 13 | 0 |  |  |  |
| Foundation | present-partial/shimmed | 0 | 2866 | 244 |  |  |  |
| GLKit | present-partial/shimmed | 2 | 0 | 0 | 0 exports (empty). |  |  |
| GSS | present-native | 2 | 33 | 0 |  |  |  |
| GameController | present-native | 2 | 61 | 11 |  |  |  |
| GameKit | present-native | 2 | 21 | 10 |  | Game Center servers |  |
| GameplayKit | missing | 2 |  |  |  |  | specs/GameplayKit.json |
| HIServices | overlay-added (absent from PureDarwin) | 0 |  |  |  |  |  |
| HIToolbox | present-native | 0 | 124 | 0 |  |  |  |
| HealthKit | missing | 2 |  |  |  | Health database | specs/HealthKit.json |
| HomeKit | missing | 2 |  |  |  | HomeKit daemon | specs/HomeKit.json |
| IOBluetooth | present-native | 2 | 20 | 8 |  |  |  |
| IOKit | present-native | 2 | 520 | 2 |  |  |  |
| IOSurface | present-partial/shimmed | 0 | 63 | 0 |  |  |  |
| IOUSBHost | missing | 2 |  |  |  |  | specs/IOUSBHost.json |
| IdentityLookup | missing | 2 |  |  |  |  | specs/IdentityLookup.json |
| ImageCaptureCore | present-native | 2 | 18 | 5 |  |  |  |
| ImageIO | present-partial/shimmed | 1 | 23 | 0 | 23 symbols in PD + overlay companions add CGImageSourceCreateIncremental/UpdateData. Codec coverage unverified. |  |  |
| InputMethodKit | missing | 2 |  |  |  |  | specs/InputMethodKit.json |
| InstallerPlugins | missing | 2 |  |  |  |  | specs/InstallerPlugins.json |
| Intents | present-native | 2 | 44 | 7 |  |  |  |
| IntentsUI | missing | 2 |  |  |  |  | specs/IntentsUI.json |
| JavaRuntimeSupport | present-native | 2 | 31 | 1 |  |  |  |
| JavaScriptCore | present-native | 1 | 108 | 0 |  |  |  |
| Kerberos | overlay-added (absent from PureDarwin) | 2 |  |  |  |  |  |
| Kernel | present-native | 2 |  | 0 |  |  |  |
| LinkPresentation | missing | 2 |  |  |  |  | specs/LinkPresentation.json |
| LocalAuthentication | present-partial/shimmed | 1 | 7 | 1 | LAContext + LAErrorDomain (7 symbols). No Secure Enclave/biometrics/TCC. | Secure Enclave/biometrics + auth daemon |  |
| LocalAuthenticationEmbeddedUI | present-partial/shimmed | 2 | 2 | 1 |  |  |  |
| MLCompute | missing | 2 |  |  |  |  | specs/MLCompute.json |
| ManagedSettings | missing | 2 |  |  |  | Screen Time daemons | specs/ManagedSettings.json |
| MapKit | missing | 2 |  |  |  | Apple Maps tile/search services | specs/MapKit.json |
| MapKitCoreLocation | missing | 2 |  |  |  |  | specs/MapKitCoreLocation.json |
| MediaAccessibility | present-native | 2 | 11 | 0 |  |  |  |
| MediaPlayer | present-native | 2 | 31 | 7 |  |  |  |
| MediaToolbox | missing | 1 |  |  |  | Media pipeline | specs/MediaToolbox.json |
| Metal | present-native | 1 | 894 | 70 |  | GPU driver / shader translation (PureDarwin maps to Vulkan llvmpipe) |  |
| MetalFX | missing | 2 |  |  |  |  | specs/MetalFX.json |
| MetalKit | present-native | 1 | 48 | 8 |  | Metal |  |
| MetalPerformanceShaders | present-partial/shimmed | 1 | 8 | 3 | 8 symbols / 3 classes in PD; overlay adds MPSImageAreaMax/Min/Box/Convolution. | Metal compute |  |
| MetalPerformanceShadersGraph | missing | 2 |  |  |  | Metal | specs/MetalPerformanceShadersGraph.json |
| MetricKit | present-partial/shimmed | 2 | 12 | 6 | PD native 12 symbols (6 classes); overlay-014 payload MetricKit (Word "enhanced MetricKit", 20 symbols, 10 classes) REPLACES the native file (no re-export of native). See OVERLAY_NOTES.md. |  |  |
| ModelIO | present-native | 2 | 64 | 17 |  |  |  |
| MultipeerConnectivity | missing | 2 |  |  |  |  | specs/MultipeerConnectivity.json |
| MusicKit | missing | 2 |  |  |  | Apple Music servers | specs/MusicKit.json |
| NaturalLanguage | missing | 2 |  |  |  | Language models | specs/NaturalLanguage.json |
| NearbyInteraction | missing | 2 |  |  |  |  | specs/NearbyInteraction.json |
| NetFS | overlay-added (absent from PureDarwin) | 2 |  |  |  |  |  |
| Network | present-native | 0 | 201 | 14 |  |  |  |
| NetworkExtension | missing | 2 |  |  |  | Kernel/network extension support | specs/NetworkExtension.json |
| NotificationCenter | missing | 2 |  |  |  |  | specs/NotificationCenter.json |
| OSAKit | present-native | 2 | 9 | 2 |  |  |  |
| OSLog | missing-as-framework (API reachable elsewhere) | 1 |  |  | No OSLog.framework; os_log C API is in /usr/lib/system/libsystem_trace.dylib (re-exported by libSystem.B.dylib); libswiftOSLog.dylib is a 1-symbol stub |  | specs/OSLog.json |
| ObjectiveC | missing-as-framework (API reachable elsewhere) | 2 |  |  | No ObjectiveC.framework; /usr/lib/libobjc.A.dylib present (743 exports) |  |  |
| Observation | missing-as-framework (API reachable elsewhere) | 2 |  |  | No Observation.framework; /usr/lib/swift/libswiftObservation.dylib present (51 exports) |  |  |
| Onyx2D | present-native | 2 | 1938 | 79 |  |  |  |
| OpenAL | present-native | 2 | 20 | 0 |  |  |  |
| OpenCL | missing | 2 |  |  |  |  | specs/OpenCL.json |
| OpenDirectory | present-native | 2 | 16 | 4 |  |  |  |
| OpenGL | present-partial/shimmed | 2 | 67 | 0 |  |  |  |
| PCSC | present-native | 2 | 21 | 0 |  |  |  |
| PDFKit | present-partial/shimmed | 1 | 2 | 1 | Only PDFDocument class exported (2 symbols); PDFView supplied by overlay libOMW_PDFKit. No PDF rendering verified. |  |  |
| PHASE | missing | 2 |  |  |  |  | specs/PHASE.json |
| PassKit | missing | 2 |  |  |  |  | specs/PassKit.json |
| PencilKit | missing | 2 |  |  |  |  | specs/PencilKit.json |
| Photos | present-native | 2 | 18 | 9 |  | Photo library daemon + TCC |  |
| PhotosUI | overlay-added (absent from PureDarwin) | 2 |  |  |  | Photos |  |
| PushKit | missing | 2 |  |  |  |  | specs/PushKit.json |
| QTKit | present-partial/shimmed | 2 | 0 | 0 | 0 exports (empty, deprecated API). |  |  |
| Quartz | present-native | 2 | 7 | 0 |  |  |  |
| QuartzCore | present-native | 0 | 312 | 35 |  |  |  |
| QuickLook | missing | 1 |  |  |  |  | specs/QuickLook.json |
| QuickLookThumbnailing | present-native | 1 | 11 | 3 |  |  |  |
| QuickLookUI | present-partial/shimmed | 1 | 2 | 1 | Only QLPreviewPanel (2 symbols). |  |  |
| ReplayKit | missing | 2 |  |  |  |  | specs/ReplayKit.json |
| SafariServices | present-partial/shimmed | 2 | 2 | 1 | Only SFUniversalLink (2 symbols). |  |  |
| SceneKit | missing | 2 |  |  |  |  | specs/SceneKit.json |
| ScreenCaptureKit | present-native | 2 | 34 | 12 |  | Window server capture + TCC |  |
| ScreenSaver | missing | 2 |  |  |  |  | specs/ScreenSaver.json |
| ScriptingBridge | present-partial/shimmed | 2 | 4 | 2 |  |  |  |
| Security | present-native | 0 | 11430 | 6 |  | Keychain daemon/trust store |  |
| SecurityFoundation | missing | 2 |  |  |  |  | specs/SecurityFoundation.json |
| SecurityInterface | present-native | 1 | 6 | 3 |  |  |  |
| SensitiveContentAnalysis | missing | 2 |  |  |  |  | specs/SensitiveContentAnalysis.json |
| ServiceManagement | present-native | 2 | 14 | 1 |  | launchd services |  |
| SharedWithYou | missing | 2 |  |  |  |  | specs/SharedWithYou.json |
| ShazamKit | missing | 2 |  |  |  |  | specs/ShazamKit.json |
| Social | missing | 2 |  |  |  |  | specs/Social.json |
| SoundAnalysis | missing | 2 |  |  |  | ML models | specs/SoundAnalysis.json |
| Speech | present-native | 2 | 8 | 4 |  | Speech models + TCC |  |
| SpriteKit | present-native | 2 | 14 | 7 |  |  |  |
| StoreKit | present-partial/shimmed | 2 | 352 | 6 |  | App Store servers/receipts |  |
| SwiftData | missing | 2 |  |  |  | Core Data store | specs/SwiftData.json |
| SwiftUI | present-partial/shimmed | 0 | 7630 | 5 |  |  |  |
| SwiftUICore | missing | 0 |  |  |  |  | specs/SwiftUICore.json |
| Symbols | missing | 2 |  |  |  |  | specs/Symbols.json |
| System | present-native | 2 |  | 0 |  |  |  |
| SystemConfiguration | present-native | 1 | 870 | 0 |  |  |  |
| SystemExtensions | missing | 2 |  |  |  | Kernel extension approval | specs/SystemExtensions.json |
| TabularData | missing | 2 |  |  |  |  | specs/TabularData.json |
| Tcl | present-native | 2 | 890 | 0 |  |  |  |
| TipKit | present-native | 2 | 145 | 1 |  |  |  |
| Translation | missing | 2 |  |  |  | Apple translation models | specs/Translation.json |
| UniformTypeIdentifiers | present-native | 0 | 76 | 1 |  |  |  |
| UserNotifications | present-native | 2 | 60 | 15 |  | Notification daemon (usernoted) + TCC |  |
| UserNotificationsUI | missing | 2 |  |  |  |  | specs/UserNotificationsUI.json |
| VideoSubscriberAccount | missing | 2 |  |  |  |  | specs/VideoSubscriberAccount.json |
| VideoToolbox | present-native | 1 | 98 | 0 |  | Hardware/software codecs |  |
| Virtualization | missing | 2 |  |  |  | Hypervisor entitlement | specs/Virtualization.json |
| Vision | present-native | 2 | 37 | 7 |  | ML models |  |
| VisionKit | missing | 2 |  |  |  |  | specs/VisionKit.json |
| WebKit | present-partial/shimmed | 1 | 58 | 16 | 58 symbols / 16 classes; WKNavigationAction, WKScriptMessage, WKDownload, WKOpenPanelParameters not exported. Backed by WebKitGTK libs present in /usr/lib; behaviour not verified. | Web engine + multi-process IPC |  |
| WebKitLegacy | missing-as-framework (API reachable elsewhere) | 1 |  |  | No WebKitLegacy.framework; legacy WebView/WebFrame/WebPreferences classes exported by PureDarwin WebKit |  |  |
| WidgetKit | present-partial/shimmed | 2 | 39 | 0 |  | Widget host/extension process |  |
| _MapKit_SwiftUI | missing | 2 |  |  |  |  | specs/_MapKit_SwiftUI.json |
| _PhotosUI_SwiftUI | missing | 2 |  |  |  |  | specs/_PhotosUI_SwiftUI.json |
| _QuickLook_SwiftUI | present-partial/shimmed | 2 | 4 | 0 |  |  |  |
| _StoreKit_SwiftUI | overlay-added (absent from PureDarwin) | 2 |  |  |  | App Store |  |
| ViewBridge (PrivateFrameworks) | overlay-added (absent from PureDarwin) | 0 |  |  |  |  |  |
| login (PrivateFrameworks) | overlay-added (absent from PureDarwin) | 0 |  |  |  |  |  |
| CoreAnalytics (PrivateFrameworks) | present-native (private) | 2 | 3 | 0 |  |  |  |
| ModelCatalog (PrivateFrameworks) | present-native (private) | 2 | 197 | 0 |  |  |  |
| PreviewsServicesUI (PrivateFrameworks) | present-native (private) | 2 | 20 | 0 |  |  |  |
| RecapPerformanceTesting (PrivateFrameworks) | present-native (private) | 2 | 8 | 4 |  |  |  |
| SkyLight (PrivateFrameworks) | present-native (private) | 2 | 1 | 0 | SkyLight REPLACED by overlay-014: native _SLSGetDisplayLink returns NULL; overlay version (same single export) creates a CoreVideo display link. See OVERLAY_NOTES.md. |  |  |
| SymptomReporter (PrivateFrameworks) | present-native (private) | 2 | 11 | 0 |  |  |  |
| TrustEvaluationAgent (PrivateFrameworks) | present-native (private) | 2 | 0 | 0 |  |  |  |

## Known symbol / selector gaps (observed)

### AppKit
- runtime_unrecognized_selectors_seen: -[NSStatusItem _update] (Chrome); -[NSTitlebarAccessoryViewController identifier] (Ghostty); -[NSToolbarItem setBordered:] (Word); -[NSButtonCell accessibilitySetOverrideValue:forAttribute:] (Word); -[NSColor_CGColor colorWithSystemEffect:] (Word); -[CUITaskPaneSplitView safeAreaLayoutGuide] (Word); -[CUIFlyoutAnchorCell setAccessibilityLabel:] (Word)
- static_missing_before_overlay: NSMediaLibraryBrowserController; NSScrubberFlowLayout; NSTextAttachmentViewProvider; NSTextLayoutFragment; NSTextLineFragment; NSTextParagraph; NSDrawNinePartImage; NSAccessibilityHeadingRole (weak); 34 Swift AppKit attribute-scope symbols; NSWindowTabGroup + tab selectors (Ghostty)
- current_state: overlay-014 chains companion dylibs; runtime fixes add many selectors via class_addMethod. Word r36 still has layout defects (WDFlipView nan width, CUIRibbonTabBarView 10002px height) under active repair by another agent.

### Foundation
- runtime_unrecognized_selectors_seen: -[NSLocale regionCode] (Word); -[NSCFString stringByAddingPercentEscapesUsingEncoding:] (Word); -[NSFileManager componentsToDisplayForPath:] (Word)
- static_missing_before_overlay: 4 Swift Foundation symbols (Word); NSMeasurementFormatter (Ghostty)
- classes_not_exported_in_PD: NSPersonNameComponentsFormatter; NSExtensionContext

### QuartzCore
- runtime_unrecognized_selectors_seen: -[ASLayerTexture setAffineTransform:] (Word; ASLayerTexture appears app-defined, layer transform path)
- notes: PD QuartzCore exports 312 symbols / 35 classes incl. CALayer, CAMetalLayer, CATransaction, CADisplayLink. Presentation goes through PureDarwin WindowServer/neuswc, not Apple WindowServer.

### SwiftUI
- static_missing_before_overlay: 148 strong + 44 weak Swift symbols (Word)
- runtime: SwiftUI.View.focusedValue missing (Ghostty r13)

### CoreTransferable
- runtime: Never:CoreTransferable conformance witness missing (0.14 run3, before overlay)
- current_state: overlay adds CoreTransferable with 28 Swift ABI exports

### CoreMedia
- runtime: _CMAudioFormatDescriptionGetStreamBasicDescription missing in 0.13 evidence; README says PD 2026.12 native CoreMedia has it

### libSystem.B.dylib
- static_missing_before_overlay: Chrome: 19 strong sandbox/mach-o/atomic symbols; Word: 18 strong libc/mach symbols

## What stubs can and cannot do

- Stubs can satisfy dyld library/symbol binding, `dlopen`, `NSClassFromString` lookups and weak-linked optional calls, so an app can get past launch-time linking.
- Stubs cannot provide real behaviour: Metal GPU execution, a WebKit engine, AVFoundation/VideoToolbox codecs, CloudKit/StoreKit/GameKit/MapKit Apple services, TCC permission prompts, iCloud, keychain/code-signing policy, notification/calendar/contacts daemons. Those need real clean-room implementations or OS services.
- None of the generated stubs has been loaded in PureDarwin/QEMU yet; verification so far is compile + Mach-O export/install_name inspection only.

## Phase 2: clean-room stubs for all 72 missing frameworks

All **72/72** frameworks in `missing_list` now have a spec in `specs/` and a compile-verified x86_64 Mach-O dylib (`build-test/verification.txt`: 74/74 passed, including the CoreAnimation and OSLog re-export umbrellas). Verification is compile + Mach-O inspection only (filetype, install_name, re-exports, expected exports). **None has been loaded in PureDarwin/QEMU.**

Stub kinds:
- `objc/c stub with safe defaults`: minimal ObjC classes / C functions; return empty collections, nil, NO, or call completion handlers with an NSError. No service access.
- `reexport-umbrella`: defines no API of its own; re-exports an existing framework (SwiftUICore -> native SwiftUI; MapKitCoreLocation/_MapKit_SwiftUI -> MapKit stub + CoreLocation; _PhotosUI_SwiftUI -> overlay PhotosUI + SwiftUI; MediaToolbox, QuickLook from Phase 1).
- `swift-abi-placeholder`: Swift-dominant framework; the dylib only lets dyld resolve the library. No Swift metadata, witness tables or resilient ABI symbols are provided, so a client that binds Swift symbols from it will still fail.

| Missing framework | Tier | Stub kind | Exports | ObjC classes | Re-exports |
|---|---|---|---|---|---|
| SwiftUICore | 0 | reexport-umbrella | 0 | 0 | SwiftUI |
| MediaToolbox | 1 | reexport-umbrella | 0 | 0 | AVFoundation,CoreMedia |
| QuickLook | 1 | reexport-umbrella | 0 | 0 | QuickLookUI,QuickLookThumbnailing |
| Accounts | 2 | objc/c stub with safe defaults | 15 | 4 |  |
| AdServices | 2 | objc/c stub with safe defaults | 3 | 1 |  |
| AdSupport | 2 | objc/c stub with safe defaults | 2 | 1 |  |
| AppTrackingTransparency | 2 | objc/c stub with safe defaults | 6 | 1 |  |
| BackgroundTasks | 2 | objc/c stub with safe defaults | 16 | 5 |  |
| BusinessChat | 2 | objc/c stub with safe defaults | 4 | 1 |  |
| ClassKit | 2 | objc/c stub with safe defaults | 20 | 7 |  |
| Collaboration | 2 | objc/c stub with safe defaults | 4 | 2 |  |
| ContactsUI | 2 | objc/c stub with safe defaults | 12 | 4 |  |
| CoreAudioKit | 2 | objc/c stub with safe defaults | 6 | 3 |  |
| CoreMotion | 2 | objc/c stub with safe defaults | 18 | 8 |  |
| CoreTelephony | 2 | objc/c stub with safe defaults | 18 | 3 |  |
| CreateML | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| DataDetection | 2 | objc/c stub with safe defaults | 10 | 5 |  |
| DeviceCheck | 2 | objc/c stub with safe defaults | 5 | 2 |  |
| EventKit | 2 | objc/c stub with safe defaults | 27 | 8 |  |
| EventKitUI | 2 | objc/c stub with safe defaults | 16 | 3 |  |
| ExecutionPolicy | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| ExposureNotification | 2 | objc/c stub with safe defaults | 6 | 1 |  |
| ExtensionFoundation | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| ExternalAccessory | 2 | objc/c stub with safe defaults | 11 | 3 |  |
| FileProvider | 2 | objc/c stub with safe defaults | 10 | 3 |  |
| FinderSync | 2 | objc/c stub with safe defaults | 5 | 2 |  |
| GameplayKit | 2 | objc/c stub with safe defaults | 13 | 6 |  |
| HealthKit | 2 | objc/c stub with safe defaults | 25 | 12 |  |
| HomeKit | 2 | objc/c stub with safe defaults | 20 | 6 |  |
| IOUSBHost | 2 | objc/c stub with safe defaults | 8 | 4 |  |
| IdentityLookup | 2 | objc/c stub with safe defaults | 7 | 3 |  |
| InputMethodKit | 2 | objc/c stub with safe defaults | 10 | 3 |  |
| InstallerPlugins | 2 | objc/c stub with safe defaults | 7 | 2 |  |
| IntentsUI | 2 | objc/c stub with safe defaults | 11 | 3 |  |
| LinkPresentation | 2 | objc/c stub with safe defaults | 13 | 3 |  |
| MLCompute | 2 | objc/c stub with safe defaults | 22 | 11 |  |
| ManagedSettings | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| MapKit | 2 | objc/c stub with safe defaults | 51 | 16 |  |
| MapKitCoreLocation | 2 | reexport-umbrella | 0 | 0 | MapKit,CoreLocation |
| MetalFX | 2 | objc/c stub with safe defaults | 15 | 2 |  |
| MetalPerformanceShadersGraph | 2 | objc/c stub with safe defaults | 16 | 8 |  |
| MultipeerConnectivity | 2 | objc/c stub with safe defaults | 17 | 5 |  |
| MusicKit | 2 | objc/c stub with safe defaults | 2 | 1 |  |
| NaturalLanguage | 2 | objc/c stub with safe defaults | 21 | 5 |  |
| NearbyInteraction | 2 | objc/c stub with safe defaults | 13 | 5 |  |
| NetworkExtension | 2 | objc/c stub with safe defaults | 34 | 14 |  |
| NotificationCenter | 2 | objc/c stub with safe defaults | 2 | 1 |  |
| OpenCL | 2 | objc/c stub with safe defaults | 11 | 0 |  |
| PHASE | 2 | objc/c stub with safe defaults | 13 | 6 |  |
| PassKit | 2 | objc/c stub with safe defaults | 16 | 6 |  |
| PencilKit | 2 | objc/c stub with safe defaults | 18 | 7 |  |
| PushKit | 2 | objc/c stub with safe defaults | 15 | 3 |  |
| ReplayKit | 2 | objc/c stub with safe defaults | 8 | 2 |  |
| SceneKit | 2 | objc/c stub with safe defaults | 28 | 10 |  |
| ScreenSaver | 2 | objc/c stub with safe defaults | 9 | 2 |  |
| SecurityFoundation | 2 | objc/c stub with safe defaults | 9 | 3 |  |
| SensitiveContentAnalysis | 2 | objc/c stub with safe defaults | 2 | 1 |  |
| SharedWithYou | 2 | objc/c stub with safe defaults | 9 | 4 |  |
| ShazamKit | 2 | objc/c stub with safe defaults | 18 | 8 |  |
| Social | 2 | objc/c stub with safe defaults | 11 | 3 |  |
| SoundAnalysis | 2 | objc/c stub with safe defaults | 10 | 5 |  |
| SwiftData | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| Symbols | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| SystemExtensions | 2 | objc/c stub with safe defaults | 9 | 3 |  |
| TabularData | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| Translation | 2 | swift-abi-placeholder (library only, no Swift symbols) | 0 | 0 |  |
| UserNotificationsUI | 2 | objc/c stub with safe defaults | 4 | 2 |  |
| VideoSubscriberAccount | 2 | objc/c stub with safe defaults | 9 | 3 |  |
| Virtualization | 2 | objc/c stub with safe defaults | 15 | 5 |  |
| VisionKit | 2 | objc/c stub with safe defaults | 8 | 3 |  |
| _MapKit_SwiftUI | 2 | reexport-umbrella | 0 | 0 | MapKit |
| _PhotosUI_SwiftUI | 2 | reexport-umbrella | 0 | 0 | PhotosUI,SwiftUI |

### SwiftUICore (Tier 0)

Read-only evidence from local app binaries (`tools/scan_app_links.py`, `tools/scan_app_imports.py`; 249 x86_64 Mach-O binaries in Word, Chrome for Testing and Ghostty):

- 0 binaries link `/System/Library/Frameworks/SwiftUICore.framework`; 0 of 30,014 distinct imported symbols are mangled into module `SwiftUICore`; 1,979 imported Swift symbols are mangled into module `SwiftUI`.
- None of the 72 missing frameworks is linked by these binaries at all.
- Word's FluentUI `.swiftmodule` ABI JSON mentions `moduleName: SwiftUICore` 5 times, but FluentUI links SwiftUI and imports 217 `$s7SwiftUI` symbols and 0 `$s11SwiftUICore` symbols. So this is module metadata, not a runtime dependency.

What the SwiftUICore stub can satisfy: `LC_LOAD_DYLIB` / `dlopen` of SwiftUICore, plus (via re-export) SwiftUI-module symbols that PureDarwin's native SwiftUI exports. It cannot satisfy SwiftUICore-module Swift symbols: SwiftUI is mostly resilient Swift ABI (generic/struct metadata accessors, protocol descriptors and witness tables, opaque return types, function bodies). Zero-filled "metadata placeholders" under real Swift names are deliberately **not** emitted because Swift code dereferences them. A working SwiftUI needs a real clean-room implementation (layout, rendering, state/observation, animation) - no stub can provide it.

## Phase 2: thin-framework companions (separate dylibs, never shadowing native binaries)

Companions install at `/usr/lib/libOMWThin_<Framework>.dylib`, link the native framework, define classes the native framework lacks, and add missing methods to existing native classes at load time with `class_addMethod` **only if the class does not already respond** (categories cannot be declared because the sysroot ships empty WebKit/PDFKit/... headers, and re-declaring a class would emit a duplicate class symbol). Verification (`build-test/thin-companions/verification.txt`, 6/6 passed) also checks that no companion export overlaps the native framework's exports. **Not chained into overlay-014 and not loaded in QEMU**; activation would require adding an `LC_REEXPORT_DYLIB` to the native framework, which is left to the overlay owners.

| Companion | Native framework | Classes added | Runtime method additions | Overlap with native exports |
|---|---|---|---|---|
| `/usr/lib/libOMWThin_AVFAudio.dylib` | AVFAudio | 4 (AVAudioFile, AVAudioFormat, AVAudioPCMBuffer, AVAudioPlayer) | 0 | 0 |
| `/usr/lib/libOMWThin_AVKit.dylib` | AVKit | 1 (AVRoutePickerView) | 12 | 0 |
| `/usr/lib/libOMWThin_CloudKit.dylib` | CloudKit | 8 (CKDatabaseOperation, CKOperation, CKQuery, CKRecord, CKRecordID, CKRecordZone, CKRecordZoneID, CKShare) | 7 | 0 |
| `/usr/lib/libOMWThin_ColorSync.dylib` | ColorSync | 0 (-) | 0 | 0 |
| `/usr/lib/libOMWThin_PDFKit.dylib` | PDFKit | 6 (PDFAnnotation, PDFDestination, PDFOutline, PDFPage, PDFSelection, PDFThumbnailView) | 37 | 0 |
| `/usr/lib/libOMWThin_WebKit.dylib` | WebKit | 12 (WKBackForwardList, WKBackForwardListItem, WKDownload, WKFindConfiguration, WKFindResult, WKFrameInfo, WKHTTPCookieStore, WKNavigationAction, WKNavigationResponse, WKOpenPanelParameters, WKScriptMessage, WKSecurityOrigin) | 41 | 0 |

Honest limits: WebKit companion gives delegates well-formed `WKNavigationAction`/`WKScriptMessage`/`WKDownload` objects and safe defaults, but adds no web engine. PDFKit companion adds placeholder page/annotation/selection classes; `-[PDFDocument pageAtIndex:]` returns nil because no PDF parser is added. AVAudioPlayer initializers return nil with an NSError (no audio decoding/output). ColorSync companion returns NULL/false for profile and transform APIs; `ColorSyncProfileGetMD5` is not ABI-compatible (returns a 16-byte struct on Apple platforms) and is documented as a gap. CloudKit companion is offline/unauthenticated only: database operations complete with `CKErrorDomain` code 9 (CKErrorNotAuthenticated); no iCloud access.

AppKit/Foundation/QuartzCore selector gaps: recorded in `specs/thin-companions/AppKit_Foundation_QuartzCore_gaps.json` (design only, no companion built, because the Word workstream's AppKitRuntimeFixes.m and overlay-014 companions already cover most of them and are being edited elsewhere).
