#!/usr/bin/env python3
"""Phase 2: write clean-room declarative specs for the missing frameworks that had no spec after Phase 1.
Public API names only; behaviour is limited to safe defaults (empty results, nil, NO, error callbacks)."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from phase2_spec_helpers import *

def ERR(domain, code, h="h", extra=""):
    return f"{extra}if ({h}) {{ NSError *e = [NSError errorWithDomain:@\"{domain}\" code:{code} userInfo:@{{}}]; ((void (^)(id, NSError *)){h})(nil, e); }}"

specs = []

# ---------------- Tier 0 ----------------
s = base("SwiftUICore", "c",
  "Tier 0. SwiftUICore is the Swift-only lower layer that Apple split out of SwiftUI (macOS 15 SDK); it is almost entirely Swift ABI "
  "(resilient structs, protocol descriptors/witness tables, generic metadata, opaque return types). Evidence from local apps (read-only scan, "
  "inventory/app_link_scan.json + app_imports_summary.json): 0 of 249 x86_64 Mach-O binaries in Word, Chrome and Ghostty link SwiftUICore, and 0 imported "
  "symbols are mangled into module SwiftUICore, while 1,979 imported Swift symbols are mangled into module SwiftUI. Word's FluentUI swiftmodule ABI JSON "
  "mentions module SwiftUICore 5 times, but FluentUI links SwiftUI and imports 217 $s7SwiftUI symbols and 0 $s11SwiftUICore symbols. "
  "This stub is a load/dlopen placeholder only: it re-exports PureDarwin's native SwiftUI (never shadows it) so a client that links SwiftUICore can at least "
  "resolve SwiftUI-module symbols that the native SwiftUI exports. It defines NO SwiftUICore Swift symbols: emitting zeroed 'metadata placeholders' under real "
  "SwiftUICore mangled names would be unsafe because Swift metadata accessors, witness tables and resilient descriptors are dereferenced by Swift code. "
  "A real SwiftUI implementation (layout, rendering, state/observation, animations) is out of scope for any stub.")
s["reexport"] = [fwpath("SwiftUI")]
s["functions"] = []
specs.append(s)

# ---------------- Swift-only / Swift-dominant Tier 2 ----------------
def swiftonly(name, note, reexport=None):
    s = base(name, "c", note + " Swift-dominant framework: only the library itself can be provided for LC_LOAD_DYLIB/dlopen resolution; "
             "no Swift ABI symbols (metadata, witness tables, resilient thunks) are synthesised.")
    if reexport: s["reexport"] = reexport
    s["functions"] = []
    return s

specs.append(swiftonly("SwiftData", "Persistence built on Core Data; PureDarwin ships CoreData (/usr/lib/CoreDataObjC). SwiftData model macros are compile-time."))
specs.append(swiftonly("Symbols", "SF Symbols effects API (Swift). AppKit's NSImage(systemSymbolName:) lives in AppKit, not here."))
specs.append(swiftonly("CreateML", "On-device model training; no training runtime."))
specs.append(swiftonly("TabularData", "Data frame library."))
specs.append(swiftonly("Translation", "Translation sessions need Apple translation models."))
specs.append(swiftonly("ManagedSettings", "Screen Time settings; needs Screen Time daemons/entitlements."))
specs.append(swiftonly("ExtensionFoundation", "Extension hosting support (Swift)."))
specs.append(swiftonly("_MapKit_SwiftUI", "SwiftUI overlay glue for MapKit; MapKit itself is missing (Phase 1 stub specs/MapKit.json).", [fwpath("MapKit")]))
specs.append(swiftonly("_PhotosUI_SwiftUI", "SwiftUI overlay glue for PhotosUI; re-exports overlay-014's PhotosUI and native SwiftUI.",
                       ["/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI", fwpath("SwiftUI")]))
specs.append(swiftonly("MapKitCoreLocation", "Glue between MapKit and CoreLocation; re-exports the Phase 1 MapKit stub and native CoreLocation (never shadows them).",
                       [fwpath("MapKit"), fwpath("CoreLocation")]))

# ---------------- ObjC Tier 2 ----------------
s = base("AdServices", "objc", "AAAttribution token requires Apple's AdServices daemon; the stub returns nil + NSError.")
s["constants"] = [ns("AAAttributionErrorDomain")]
s["classes"] = [cls("AAAttribution", methods=[m("attributionTokenWithError:", "NSString *", [["NSError **", "e"]],
    body="if (e) { *e = [NSError errorWithDomain:@\"AAAttributionErrorDomain\" code:1 userInfo:@{}]; }\nreturn nil;", cls=True)])]
specs.append(s)

s = base("AdSupport", "objc", "Advertising identifier; tracking is never authorized, so the identifier is all zeros and tracking is disabled.")
s["classes"] = [cls("ASIdentifierManager", methods=[
    m("sharedManager", "ASIdentifierManager *", cls=True, body="static ASIdentifierManager *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[ASIdentifierManager alloc] init]; }); return s;"),
    m("advertisingIdentifier", "NSUUID *", body="static NSUUID *z; static dispatch_once_t o; dispatch_once(&o, ^{ unsigned char b[16] = {0}; z = [[NSUUID alloc] initWithUUIDBytes:b]; }); return z;"),
    m("isAdvertisingTrackingEnabled", "BOOL", body="return NO;")])]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("AppTrackingTransparency", "objc", "No ATT prompt exists; status is reported as denied (never authorized) and request completes with denied.")
s["constants"] = [scalar("ATTrackingManagerAuthorizationStatusNotDetermined", "NSUInteger", "0"),
                  scalar("ATTrackingManagerAuthorizationStatusRestricted", "NSUInteger", "1"),
                  scalar("ATTrackingManagerAuthorizationStatusDenied", "NSUInteger", "2"),
                  scalar("ATTrackingManagerAuthorizationStatusAuthorized", "NSUInteger", "3")]
s["classes"] = [cls("ATTrackingManager", methods=[
    m("trackingAuthorizationStatus", "NSUInteger", cls=True, body="return 2;"),
    m("requestTrackingAuthorizationWithCompletionHandler:", "void", [["id", "h"]], cls=True,
      body="if (h) { ((void (^)(NSUInteger))h)(2); }")])]
specs.append(s)

s = base("BackgroundTasks", "objc", "No background task scheduler daemon; registration returns NO and submissions fail with NSError.")
s["constants"] = [ns("BGTaskSchedulerErrorDomain")]
s["classes"] = [
  cls("BGTaskScheduler", methods=[
    m("sharedScheduler", "BGTaskScheduler *", cls=True, body="static BGTaskScheduler *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[BGTaskScheduler alloc] init]; }); return s;"),
    m("registerForTaskWithIdentifier:usingQueue:launchHandler:", "BOOL", [["NSString *", "i"], ["id", "q"], ["id", "h"]], body="(void)i; (void)q; (void)h; return NO;"),
    m("submitTaskRequest:error:", "BOOL", [["id", "r"], ["NSError **", "e"]], body="(void)r; if (e) { *e = [NSError errorWithDomain:@\"BGTaskSchedulerErrorDomain\" code:1 userInfo:@{}]; } return NO;"),
    m("cancelTaskRequestWithIdentifier:", "void", [["NSString *", "i"]]),
    m("cancelAllTaskRequests")]),
  cls("BGTaskRequest", properties=[prop("identifier", "NSString *")]),
  cls("BGAppRefreshTaskRequest", "BGTaskRequest"),
  cls("BGProcessingTaskRequest", "BGTaskRequest", properties=[prop("requiresNetworkConnectivity", "BOOL"), prop("requiresExternalPower", "BOOL")]),
  cls("BGTask", properties=[prop("identifier", "NSString *", readonly=True), prop("expirationHandler", "id")],
      methods=[m("setTaskCompletedWithSuccess:", "void", [["BOOL", "s"]])]),
]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("BusinessChat", "objc", "Deprecated Business Chat button view; renders nothing.", appkit=True)
s["constants"] = [ns("BCChatButtonStyleLight", "light"), ns("BCChatButtonStyleDark", "dark")]
s["classes"] = [cls("BCChatButton", "NSView", methods=[m("initWithStyle:", "instancetype", [["NSString *", "st"]], body="(void)st; return [super initWithFrame:NSZeroRect];")])]
specs.append(s)

s = base("ClassKit", "objc", "Schoolwork context API; no data store, contexts list is empty.")
s["constants"] = [ns("CLSErrorDomain"), ns("CLSContextTopicMath", "math"), ns("CLSContextTopicScience", "science")]
s["classes"] = [
  cls("CLSDataStore", methods=[
    m("shared", "CLSDataStore *", cls=True, body="static CLSDataStore *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[CLSDataStore alloc] init]; }); return s;"),
    m("mainAppContext", "id"),
    m("contextsMatchingIdentifierPath:completion:", "void", [["NSArray *", "p"], ["id", "h"]], body="(void)p; if (h) { ((void (^)(NSArray *, NSError *))h)([NSArray array], nil); }"),
    m("saveWithCompletion:", "void", [["id", "h"]], body="if (h) { ((void (^)(NSError *))h)(nil); }")]),
  cls("CLSContext", properties=[prop("identifier", "NSString *", readonly=True), prop("title", "NSString *"), prop("topic", "NSString *")]),
  cls("CLSActivity"), cls("CLSActivityItem"), cls("CLSScoreItem", "CLSActivityItem"), cls("CLSBinaryItem", "CLSActivityItem"), cls("CLSQuantityItem", "CLSActivityItem"),
]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("Collaboration", "objc", "Shared-document collaboration UI/popovers; no collaboration services, views are empty.", appkit=True)
s["classes"] = [cls("SWCollaborationView", "NSView"), cls("SWCollaborationMetadata"),
                cls("SWHighlightCenter", properties=[], methods=[m("highlightCenter", "SWHighlightCenter *", cls=True, body="static SWHighlightCenter *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[SWHighlightCenter alloc] init]; }); return s;")])]
s["imports"] = ["<dispatch/dispatch.h>"]
s["notes"] += " SWHighlightCenter is declared by SharedWithYou on Apple platforms; it is intentionally NOT defined here to avoid duplicate class symbols if both stubs are loaded."
s["classes"] = s["classes"][:2]
specs.append(s)

s = base("CoreMotion", "objc", "No motion sensors; availability checks return NO.")
s["constants"] = [ns("CMErrorDomain")]
s["classes"] = [
  cls("CMMotionManager", methods=[m("isDeviceMotionAvailable", "BOOL"), m("isAccelerometerAvailable", "BOOL"), m("isGyroAvailable", "BOOL"), m("isMagnetometerAvailable", "BOOL"),
                                  m("stopDeviceMotionUpdates"), m("stopAccelerometerUpdates")],
      properties=[prop("deviceMotionUpdateInterval", "NSTimeInterval", "0.1")]),
  cls("CMHeadphoneMotionManager", methods=[m("isDeviceMotionAvailable", "BOOL"), m("stopDeviceMotionUpdates")]),
  cls("CMPedometer", methods=[m("isStepCountingAvailable", "BOOL", cls=True)]),
  cls("CMMotionActivityManager", methods=[m("isActivityAvailable", "BOOL", cls=True)]),
  cls("CMAltimeter", methods=[m("isRelativeAltitudeAvailable", "BOOL", cls=True)]),
  cls("CMDeviceMotion"), cls("CMAccelerometerData"), cls("CMGyroData"),
]
specs.append(s)

s = base("CoreTelephony", "objc", "No cellular radio on the target; carrier/subscriber lists are empty.")
s["constants"] = [ns("CTRadioAccessTechnologyDidChangeNotification"), ns("CTServiceRadioAccessTechnologyDidChangeNotification")]
s["classes"] = [
  cls("CTTelephonyNetworkInfo", properties=[prop("serviceSubscriberCellularProviders", "NSDictionary *", readonly=True), prop("serviceCurrentRadioAccessTechnology", "NSDictionary *", readonly=True),
                                            prop("dataServiceIdentifier", "NSString *", readonly=True)],
      methods=[m("subscriberCellularProvider", "id")]),
  cls("CTCarrier", properties=[prop("carrierName", "NSString *", readonly=True), prop("mobileCountryCode", "NSString *", readonly=True),
                               prop("mobileNetworkCode", "NSString *", readonly=True), prop("isoCountryCode", "NSString *", readonly=True), prop("allowsVOIP", "BOOL", readonly=True)]),
  cls("CTCellularData", properties=[prop("cellularDataRestrictionDidUpdateNotifier", "id"), prop("restrictedState", "NSUInteger", "0", readonly=True)]),
]
specs.append(s)

s = base("DataDetection", "objc", "Data detector matching; the stub returns no matches.")
s["classes"] = [cls("DDMatch"), cls("DDMatchEmailAddress", "DDMatch"), cls("DDMatchPhoneNumber", "DDMatch"), cls("DDMatchLink", "DDMatch"),
                cls("DDScannerResult")]
specs.append(s)

s = base("DeviceCheck", "objc", "DeviceCheck/App Attest need Apple servers + Secure Enclave; unsupported, token generation fails with NSError.")
s["constants"] = [ns("DCErrorDomain")]
s["classes"] = [
  cls("DCDevice", methods=[m("currentDevice", "DCDevice *", cls=True, body="static DCDevice *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[DCDevice alloc] init]; }); return s;"),
                           m("isSupported", "BOOL"),
                           m("generateTokenWithCompletionHandler:", "void", [["id", "h"]], body=ERR("DCErrorDomain", 1))]),
  cls("DCAppAttestService", methods=[m("sharedService", "DCAppAttestService *", cls=True, body="static DCAppAttestService *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[DCAppAttestService alloc] init]; }); return s;"),
                                    m("isSupported", "BOOL"),
                                    m("generateKeyWithCompletionHandler:", "void", [["id", "h"]], body=ERR("DCErrorDomain", 1)),
                                    m("attestKey:clientDataHash:completionHandler:", "void", [["NSString *", "k"], ["NSData *", "d"], ["id", "h"]], body="(void)k; (void)d; " + ERR("DCErrorDomain", 1))]),
]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("EventKitUI", "objc", "Calendar/reminder UI controllers; inert view controllers (EventKit stub is specs/EventKit.json).", appkit=True)
s["classes"] = [cls("EKEventViewController", "NSViewController", properties=[prop("event", "id"), prop("delegate", "id"), prop("allowsEditing", "BOOL"), prop("allowsCalendarPreview", "BOOL")]),
                cls("EKEventEditViewController", "NSViewController", properties=[prop("event", "id"), prop("eventStore", "id"), prop("editViewDelegate", "id")]),
                cls("EKCalendarChooser", "NSViewController", properties=[prop("delegate", "id"), prop("showsDoneButton", "BOOL"), prop("showsCancelButton", "BOOL")])]
specs.append(s)

s = base("ExecutionPolicy", "c", "Private-ish execution policy queries (EP developer tools). No policy database; queries return error/unknown.")
specs.append(s)

s = base("ExposureNotification", "objc", "Deprecated COVID exposure notification; authorization reported as restricted, activation fails.")
s["constants"] = [ns("ENErrorDomain")]
s["classes"] = [cls("ENManager", properties=[prop("dispatchQueue", "id"), prop("invalidationHandler", "id"), prop("exposureNotificationStatus", "NSInteger", "2", readonly=True)],
    methods=[m("authorizationStatus", "NSInteger", cls=True, body="return 2;"),
             m("activateWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { NSError *e = [NSError errorWithDomain:@\"ENErrorDomain\" code:1 userInfo:@{}]; ((void (^)(NSError *))h)(e); }"),
             m("invalidate")])]
specs.append(s)

s = base("ExternalAccessory", "objc", "No MFi external accessories; connected accessory list is empty.")
s["constants"] = [ns("EAAccessoryDidConnectNotification"), ns("EAAccessoryDidDisconnectNotification")]
s["classes"] = [cls("EAAccessoryManager", methods=[m("sharedAccessoryManager", "EAAccessoryManager *", cls=True, body="static EAAccessoryManager *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[EAAccessoryManager alloc] init]; }); return s;"),
                                                   m("connectedAccessories", "NSArray *", body="return [NSArray array];"),
                                                   m("registerForLocalNotifications"), m("unregisterForLocalNotifications")]),
                cls("EAAccessory", properties=[prop("connected", "BOOL", readonly=True, getter="isConnected"), prop("name", "NSString *", readonly=True), prop("protocolStrings", "NSArray *", readonly=True)]),
                cls("EASession")]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("FileProvider", "objc", "File Provider domains/extensions; no provider extensions, domain listing returns empty + no error.")
s["constants"] = [ns("NSFileProviderErrorDomain"), ns("NSFileProviderDomainDidChangeNotification")]
s["classes"] = [
  cls("NSFileProviderManager", methods=[
    m("defaultManager", "NSFileProviderManager *", cls=True, body="static NSFileProviderManager *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[NSFileProviderManager alloc] init]; }); return s;"),
    m("getDomainsWithCompletionHandler:", "void", [["id", "h"]], cls=True, body="if (h) { ((void (^)(NSArray *, NSError *))h)([NSArray array], nil); }"),
    m("signalEnumeratorForContainerItemIdentifier:completionHandler:", "void", [["NSString *", "i"], ["id", "h"]], body="(void)i; if (h) { ((void (^)(NSError *))h)(nil); }")]),
  cls("NSFileProviderDomain", properties=[prop("identifier", "NSString *", readonly=True), prop("displayName", "NSString *", readonly=True)]),
  cls("NSFileProviderExtension"),
]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("FinderSync", "objc", "Finder Sync extensions; controller stores badge state in memory only (no Finder integration).", appkit=True)
s["classes"] = [cls("FIFinderSync", "NSObject", methods=[m("beginObservingDirectoryAtURL:", "void", [["NSURL *", "u"]])]),
                cls("FIFinderSyncController", methods=[m("defaultController", "FIFinderSyncController *", cls=True, body="static FIFinderSyncController *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[FIFinderSyncController alloc] init]; }); return s;"),
                                                       m("setBadgeImage:label:forBadgeIdentifier:", "void", [["id", "i"], ["NSString *", "l"], ["NSString *", "b"]]),
                                                       m("setBadgeIdentifier:forURL:", "void", [["NSString *", "b"], ["NSURL *", "u"]]),
                                                       m("selectedItemURLs", "NSArray *"), m("targetedURL", "NSURL *")],
                    properties=[prop("directoryURLs", "NSSet *")])]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("HealthKit", "objc", "No health data store; availability NO, authorization requests fail with NSError.")
s["constants"] = [ns("HKErrorDomain")]
s["classes"] = [
  cls("HKHealthStore", methods=[m("isHealthDataAvailable", "BOOL", cls=True),
                                m("requestAuthorizationToShareTypes:readTypes:completion:", "void", [["NSSet *", "s"], ["NSSet *", "r"], ["id", "h"]], body="(void)s; (void)r; if (h) { NSError *e = [NSError errorWithDomain:@\"HKErrorDomain\" code:1 userInfo:@{}]; ((void (^)(BOOL, NSError *))h)(NO, e); }"),
                                m("authorizationStatusForType:", "NSInteger", [["id", "t"]], body="(void)t; return 0;")]),
  cls("HKObjectType", methods=[m("quantityTypeForIdentifier:", "id", [["NSString *", "i"]], cls=True), m("categoryTypeForIdentifier:", "id", [["NSString *", "i"]], cls=True),
                               m("workoutType", "id", cls=True)]),
  cls("HKSampleType", "HKObjectType"), cls("HKQuantityType", "HKSampleType"), cls("HKCategoryType", "HKSampleType"), cls("HKWorkoutType", "HKSampleType"),
  cls("HKQuery"), cls("HKSampleQuery", "HKQuery"), cls("HKAnchoredObjectQuery", "HKQuery"), cls("HKObserverQuery", "HKQuery"),
  cls("HKQuantity"), cls("HKUnit", methods=[m("unitFromString:", "id", [["NSString *", "s"]], cls=True)]),
]
specs.append(s)

s = base("HomeKit", "objc", "No HomeKit accessories/homes; home list stays empty.")
s["constants"] = [ns("HMErrorDomain")]
s["classes"] = [cls("HMHomeManager", properties=[prop("delegate", "id"), prop("homes", "NSArray *", readonly=True), prop("primaryHome", "id", readonly=True)],
                    methods=[m("updatePrimaryHome:completionHandler:", "void", [["id", "h0"], ["id", "h"]], body="(void)h0; if (h) { NSError *e = [NSError errorWithDomain:@\"HMErrorDomain\" code:1 userInfo:@{}]; ((void (^)(NSError *))h)(e); }")]),
                cls("HMHome", properties=[prop("name", "NSString *", readonly=True), prop("accessories", "NSArray *", readonly=True), prop("rooms", "NSArray *", readonly=True)]),
                cls("HMAccessory", properties=[prop("name", "NSString *", readonly=True)]), cls("HMRoom"), cls("HMService"), cls("HMCharacteristic")]
specs.append(s)

s = base("IOUSBHost", "objc", "USB host objects; no device access, initializers return nil.")
s["classes"] = [cls("IOUSBHostDevice"), cls("IOUSBHostInterface"), cls("IOUSBHostPipe"), cls("IOUSBHostStream")]
specs.append(s)

s = base("IdentityLookup", "objc", "Message/call filter extension support; status reported as unknown.")
s["constants"] = [ns("ILMessageFilterErrorDomain")]
s["classes"] = [cls("ILMessageFilterExtension"),
                cls("ILMessageFilterExtensionContext"),
                cls("ILClassificationController", methods=[m("sharedInstance", "ILClassificationController *", cls=True, body="static ILClassificationController *x; static dispatch_once_t o; dispatch_once(&o, ^{ x = [[ILClassificationController alloc] init]; }); return x;")])]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("InputMethodKit", "objc", "Input method server/client classes; inert objects (no text input session integration).", appkit=True)
s["constants"] = [ns("IMKCandidatesOpacityAttributeName"), ns("IMKCandidatesSendServerKeyEventFirst")]
s["classes"] = [cls("IMKServer", methods=[m("initWithName:bundleIdentifier:", "instancetype", [["NSString *", "n"], ["NSString *", "b"]], body="(void)n; (void)b; return [super init];"),
                                          m("bundle", "NSBundle *")]),
                cls("IMKInputController", properties=[prop("server", "id", readonly=True), prop("client", "id", readonly=True)]),
                cls("IMKCandidates", "NSObject", methods=[m("initWithServer:panelType:", "instancetype", [["id", "s"], ["NSInteger", "t"]], body="(void)s; (void)t; return [super init];"),
                                                          m("show:", "void", [["NSInteger", "t"]]), m("hide"), m("isVisible", "BOOL")])]
specs.append(s)

s = base("InstallerPlugins", "objc", "Legacy Installer plug-in panes; inert pane.", appkit=True)
s["classes"] = [cls("InstallerPane", properties=[prop("nextEnabled", "BOOL", "YES"), prop("previousEnabled", "BOOL", "YES")]),
                cls("InstallerSection", properties=[prop("title", "NSString *")])]
specs.append(s)

s = base("IntentsUI", "objc", "Siri shortcut UI buttons; inert view/controller.", appkit=True)
s["classes"] = [cls("INUIAddVoiceShortcutButton", "NSButton", properties=[prop("delegate", "id"), prop("shortcut", "id"), prop("style", "NSInteger")]),
                cls("INUIAddVoiceShortcutViewController", "NSViewController", properties=[prop("delegate", "id")]),
                cls("INUIEditVoiceShortcutViewController", "NSViewController", properties=[prop("delegate", "id")])]
specs.append(s)

s = base("MLCompute", "objc", "MLCompute graph/tensor API; objects can be created but no compute device executes graphs.")
s["classes"] = [cls("MLCDevice", methods=[m("cpuDevice", "id", cls=True, body="static MLCDevice *d; static dispatch_once_t o; dispatch_once(&o, ^{ d = [[MLCDevice alloc] init]; }); return d;"),
                                          m("gpuDevice", "id", cls=True)]),
                cls("MLCTensor"), cls("MLCGraph", methods=[m("graph", "MLCGraph *", cls=True, body="return [[MLCGraph alloc] init];")]),
                cls("MLCLayer"), cls("MLCConvolutionLayer", "MLCLayer"), cls("MLCFullyConnectedLayer", "MLCLayer"), cls("MLCActivationLayer", "MLCLayer"),
                cls("MLCPoolingLayer", "MLCLayer"), cls("MLCInferenceGraph", "MLCGraph"), cls("MLCTrainingGraph", "MLCGraph"), cls("MLCTensorData")]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("MetalFX", "objc", "MetalFX upscalers need GPU support; support query returns NO and scaler creation returns nil.")
s["classes"] = [cls("MTLFXSpatialScalerDescriptor", methods=[m("supportsDevice:", "BOOL", [["id", "d"]], cls=True), m("newSpatialScalerWithDevice:", "id", [["id", "d"]])],
                    properties=[prop("inputWidth", "NSUInteger"), prop("inputHeight", "NSUInteger"), prop("outputWidth", "NSUInteger"), prop("outputHeight", "NSUInteger"),
                                prop("colorTextureFormat", "NSUInteger"), prop("outputTextureFormat", "NSUInteger"), prop("colorProcessingMode", "NSInteger")]),
                cls("MTLFXTemporalScalerDescriptor", methods=[m("supportsDevice:", "BOOL", [["id", "d"]], cls=True), m("newTemporalScalerWithDevice:", "id", [["id", "d"]])],
                    properties=[prop("inputWidth", "NSUInteger"), prop("inputHeight", "NSUInteger"), prop("outputWidth", "NSUInteger"), prop("outputHeight", "NSUInteger")])]
specs.append(s)

s = base("MetalPerformanceShadersGraph", "objc", "MPSGraph; graph objects exist but compilation/execution returns nil.")
s["classes"] = [cls("MPSGraph", methods=[m("placeholderWithShape:dataType:name:", "id", [["id", "s"], ["NSUInteger", "t"], ["NSString *", "n"]]),
                                         m("runWithFeeds:targetTensors:targetOperations:", "id", [["NSDictionary *", "f"], ["NSArray *", "t"], ["NSArray *", "o"]])]),
                cls("MPSGraphTensor"), cls("MPSGraphDevice", methods=[m("defaultDevice", "id", cls=True, body="static MPSGraphDevice *d; static dispatch_once_t o; dispatch_once(&o, ^{ d = [[MPSGraphDevice alloc] init]; }); return d;")]),
                cls("MPSGraphExecutionDescriptor"), cls("MPSGraphCompilationDescriptor"), cls("MPSGraphTensorData"), cls("MPSGraphShapedType"), cls("MPSGraphType")]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("MultipeerConnectivity", "objc", "No peer discovery/transport; sessions can be created but never connect.")
s["constants"] = [ns("MCErrorDomain")]
s["classes"] = [cls("MCPeerID", methods=[m("initWithDisplayName:", "instancetype", [["NSString *", "n"]], body="self = [super init]; if (self) { _displayName = [n copy]; } return self;")],
                    properties=[prop("displayName", "NSString *", readonly=True)]),
                cls("MCSession", methods=[m("initWithPeer:", "instancetype", [["id", "p"]], body="self = [super init]; if (self) { _myPeerID = p; } return self;"),
                                          m("connectedPeers", "NSArray *", body="return [NSArray array];"),
                                          m("disconnect"),
                                          m("sendData:toPeers:withMode:error:", "BOOL", [["NSData *", "d"], ["NSArray *", "p"], ["NSInteger", "md"], ["NSError **", "e"]],
                                            body="(void)d; (void)p; (void)md; if (e) { *e = [NSError errorWithDomain:@\"MCErrorDomain\" code:1 userInfo:@{}]; } return NO;")],
                    properties=[prop("myPeerID", "id", readonly=True), prop("delegate", "id")]),
                cls("MCNearbyServiceAdvertiser", methods=[m("startAdvertisingPeer"), m("stopAdvertisingPeer")], properties=[prop("delegate", "id")]),
                cls("MCNearbyServiceBrowser", methods=[m("startBrowsingForPeers"), m("stopBrowsingForPeers")], properties=[prop("delegate", "id")]),
                cls("MCBrowserViewController", "NSViewController", properties=[prop("delegate", "id")])]
s["link_frameworks"].append("AppKit")
specs.append(s)

s = base("MusicKit", "objc", "Mostly Swift; Apple Music authorization reported as denied, no catalog access.")
s["classes"] = [cls("MusicAuthorization", methods=[m("currentStatus", "NSInteger", cls=True, body="return 2;")])]
specs.append(s)

s = base("NearbyInteraction", "objc", "No UWB hardware; support reported as NO.")
s["constants"] = [ns("NIErrorDomain")]
s["classes"] = [cls("NISession", properties=[prop("delegate", "id"), prop("discoveryToken", "id", readonly=True)],
                    methods=[m("isSupported", "BOOL", cls=True), m("runWithConfiguration:", "void", [["id", "c"]]), m("invalidate")]),
                cls("NINearbyObject"), cls("NIConfiguration"), cls("NINearbyPeerConfiguration", "NIConfiguration"), cls("NIDiscoveryToken")]
specs.append(s)

s = base("NetworkExtension", "objc", "VPN/content-filter/hotspot configuration; loading preferences completes with empty list, nothing is installed.")
s["constants"] = [ns("NEVPNStatusDidChangeNotification"), ns("NEVPNErrorDomain")]
s["classes"] = [cls("NEVPNManager", methods=[m("sharedManager", "NEVPNManager *", cls=True, body="static NEVPNManager *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[NEVPNManager alloc] init]; }); return s;"),
                                             m("loadFromPreferencesWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { ((void (^)(NSError *))h)(nil); }"),
                                             m("saveToPreferencesWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { ((void (^)(NSError *))h)(nil); }")],
                    properties=[prop("enabled", "BOOL", getter="isEnabled"), prop("localizedDescription", "NSString *"), prop("protocolConfiguration", "id")]),
                cls("NETunnelProviderManager", "NEVPNManager", methods=[m("loadAllFromPreferencesWithCompletionHandler:", "void", [["id", "h"]], cls=True, body="if (h) { ((void (^)(NSArray *, NSError *))h)([NSArray array], nil); }")]),
                cls("NEVPNConnection", properties=[prop("status", "NSInteger", "0", readonly=True)]), cls("NETunnelProviderSession", "NEVPNConnection"),
                cls("NEVPNProtocol"), cls("NETunnelProviderProtocol", "NEVPNProtocol"), cls("NEVPNProtocolIKEv2", "NEVPNProtocol"),
                cls("NWHostEndpoint"), cls("NWEndpoint"), cls("NWPath"), cls("NEFilterManager"), cls("NEHotspotConfigurationManager"),
                cls("NEAppProxyProvider"), cls("NEPacketTunnelProvider")]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("NotificationCenter", "objc", "Deprecated Today-widget support (NCWidgetProviding protocol); no widget host. Protocol-only surface; marker class only.")
s["classes"] = [cls("NCWidgetController", methods=[m("defaultWidgetController", "id", cls=True, body="static NCWidgetController *c; static dispatch_once_t o; dispatch_once(&o, ^{ c = [[NCWidgetController alloc] init]; }); return c;"),
                                                   m("setHasContent:forWidgetWithBundleIdentifier:", "void", [["BOOL", "h"], ["NSString *", "b"]])])]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("OpenCL", "c", "OpenCL C API; no OpenCL runtime, so platform enumeration reports zero platforms (CL_SUCCESS) and other queries fail with CL_INVALID_*.")
s["typedefs"] = ["typedef int om_cl_int;", "typedef unsigned int om_cl_uint;", "typedef void *om_cl_ptr;"]
s["functions"] = [
  fn("clGetPlatformIDs", "int", [["unsigned int", "n"], ["void *", "ids"], ["unsigned int *", "num"]], body="(void)ids;\nif (n && !ids) return -30; /* CL_INVALID_VALUE */\nif (num) *num = 0;\nreturn 0;"),
  fn("clGetDeviceIDs", "int", [["void *", "p"], ["unsigned long", "t"], ["unsigned int", "n"], ["void *", "d"], ["unsigned int *", "num"]], body="(void)p; (void)t; (void)n; (void)d; if (num) *num = 0; return -1; /* CL_DEVICE_NOT_FOUND */"),
  fn("clGetPlatformInfo", "int", [["void *", "p"], ["unsigned int", "q"], ["unsigned long", "s"], ["void *", "v"], ["unsigned long *", "r"]], body="(void)p; (void)q; (void)s; (void)v; (void)r; return -32;"),
  fn("clGetDeviceInfo", "int", [["void *", "d"], ["unsigned int", "q"], ["unsigned long", "s"], ["void *", "v"], ["unsigned long *", "r"]], body="(void)d; (void)q; (void)s; (void)v; (void)r; return -33;"),
  fn("clCreateContext", "void *", [["void *", "props"], ["unsigned int", "n"], ["const void *", "d"], ["void *", "cb"], ["void *", "u"], ["int *", "err"]], body="(void)props; (void)n; (void)d; (void)cb; (void)u; if (err) *err = -34; return (void *)0;"),
  fn("clCreateCommandQueue", "void *", [["void *", "c"], ["void *", "d"], ["unsigned long", "p"], ["int *", "err"]], body="(void)c; (void)d; (void)p; if (err) *err = -34; return (void *)0;"),
  fn("clReleaseContext", "int", [["void *", "c"]], default="-34"),
  fn("clReleaseCommandQueue", "int", [["void *", "q"]], default="-36"),
  fn("clReleaseMemObject", "int", [["void *", "m"]], default="-38"),
  fn("clReleaseProgram", "int", [["void *", "p"]], default="-44"),
  fn("clReleaseKernel", "int", [["void *", "k"]], default="-48"),
]
specs.append(s)

s = base("PHASE", "objc", "Spatial audio engine; engine object exists but never renders.")
s["classes"] = [cls("PHASEEngine", methods=[m("startAndReturnError:", "BOOL", [["NSError **", "e"]]), m("stop"), m("pause"), m("update")], properties=[prop("rootObject", "id", readonly=True)]),
                cls("PHASESoundEvent"), cls("PHASEAssetRegistry"), cls("PHASESource"), cls("PHASEListener"), cls("PHASEMixer")]
specs.append(s)

s = base("PassKit", "objc", "No Wallet passes; library availability NO and pass list empty.")
s["constants"] = [ns("PKPassKitErrorDomain"), ns("PKPassLibraryDidChangeNotification")]
s["classes"] = [cls("PKPassLibrary", methods=[m("isPassLibraryAvailable", "BOOL", cls=True), m("passes", "NSArray *", body="return [NSArray array];")]),
                cls("PKPass", properties=[prop("serialNumber", "NSString *", readonly=True), prop("localizedName", "NSString *", readonly=True)]),
                cls("PKPaymentAuthorizationViewController", "NSViewController", methods=[m("canMakePayments", "BOOL", cls=True)]),
                cls("PKPaymentRequest"), cls("PKPaymentButton", "NSButton"), cls("PKAddPassButton", "NSButton")]
s["link_frameworks"].append("AppKit")
specs.append(s)

s = base("PencilKit", "objc", "Pencil drawing canvas; canvas stores empty drawing only (no stroke rendering).", appkit=True)
s["classes"] = [cls("PKCanvasView", "NSView", properties=[prop("drawing", "id"), prop("tool", "id"), prop("delegate", "id"), prop("drawingPolicy", "NSUInteger")]),
                cls("PKDrawing", methods=[m("initWithData:error:", "instancetype", [["NSData *", "d"], ["NSError **", "e"]], body="(void)d; (void)e; return [super init];"),
                                          m("dataRepresentation", "NSData *", body="return [NSData data];"), m("strokes", "NSArray *", body="return [NSArray array];")]),
                cls("PKStroke"), cls("PKTool"), cls("PKInkingTool", "PKTool"), cls("PKEraserTool", "PKTool"), cls("PKToolPicker")]
specs.append(s)

s = base("PushKit", "objc", "No APNs push registry; registry stores desired push types only.")
s["constants"] = [ns("PKPushTypeVoIP", "PKPushTypeVoIP"), ns("PKPushTypeFileProvider", "PKPushTypeFileProvider"), ns("PKPushTypeComplication", "PKPushTypeComplication")]
s["classes"] = [cls("PKPushRegistry", methods=[m("initWithQueue:", "instancetype", [["id", "q"]], body="self = [super init]; if (self) { _desiredPushTypes = nil; (void)q; } return self;")],
                    properties=[prop("delegate", "id"), prop("desiredPushTypes", "NSSet *")]),
                cls("PKPushCredentials", properties=[prop("type", "NSString *", readonly=True), prop("token", "NSData *", readonly=True)]),
                cls("PKPushPayload", properties=[prop("type", "NSString *", readonly=True), prop("dictionaryPayload", "NSDictionary *", readonly=True)])]
specs.append(s)

s = base("ReplayKit", "objc", "Screen recording unavailable; isAvailable NO, start completes with NSError.")
s["constants"] = [ns("RPRecordingErrorDomain")]
s["classes"] = [cls("RPScreenRecorder", methods=[m("sharedRecorder", "RPScreenRecorder *", cls=True, body="static RPScreenRecorder *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[RPScreenRecorder alloc] init]; }); return s;"),
                                                 m("isAvailable", "BOOL"), m("isRecording", "BOOL"),
                                                 m("startRecordingWithHandler:", "void", [["id", "h"]], body="if (h) { NSError *e = [NSError errorWithDomain:@\"RPRecordingErrorDomain\" code:-5801 userInfo:@{}]; ((void (^)(NSError *))h)(e); }")],
                    properties=[prop("delegate", "id"), prop("microphoneEnabled", "BOOL", getter="isMicrophoneEnabled")]),
                cls("RPPreviewViewController", "NSViewController", properties=[prop("previewControllerDelegate", "id")])]
s["imports"] = ["<dispatch/dispatch.h>"]
s["link_frameworks"].append("AppKit")
specs.append(s)

s = base("ScreenSaver", "objc", "Screen saver view base class; plain NSView animation hooks (no screen saver host).", appkit=True)
s["functions"] = [fn("SSRandomFloatBetween", "float", [["float", "a"], ["float", "b"]], body="return a + (b - a) * ((float)arc4random() / 4294967295.0f);"),
                  fn("SSRandomIntBetween", "int", [["int", "a"], ["int", "b"]], body="if (b <= a) return a; return a + (int)arc4random_uniform((uint32_t)(b - a + 1));"),
                  fn("SSCenteredRectInRect", "NSRect", [["NSRect", "inner"], ["NSRect", "outer"]],
                     body="NSRect r = inner; r.origin.x = outer.origin.x + (outer.size.width - inner.size.width) / 2.0; r.origin.y = outer.origin.y + (outer.size.height - inner.size.height) / 2.0; return r;")]
s["imports"] = ["<stdlib.h>"]
s["classes"] = [cls("ScreenSaverView", "NSView", methods=[m("initWithFrame:isPreview:", "instancetype", [["NSRect", "f"], ["BOOL", "p"]], body="(void)p; return [super initWithFrame:f];"),
                                                         m("animateOneFrame"), m("startAnimation"), m("stopAnimation"), m("isAnimating", "BOOL")],
                    properties=[prop("animationTimeInterval", "NSTimeInterval", "0.0333333"), prop("preview", "BOOL", readonly=True, getter="isPreview")]),
                cls("ScreenSaverDefaults", "NSUserDefaults")]
specs.append(s)

s = base("SecurityFoundation", "objc", "Authorization/identity objects; authorization requests are denied (no authd).")
s["classes"] = [cls("SFAuthorization", methods=[m("authorization", "SFAuthorization *", cls=True, body="return [[SFAuthorization alloc] init];"),
                                                m("obtainWithRight:flags:error:", "BOOL", [["const char *", "r"], ["NSUInteger", "f"], ["NSError **", "e"]], body="(void)r; (void)f; if (e) { *e = [NSError errorWithDomain:@\"SFAuthorizationErrorDomain\" code:-60005 userInfo:@{}]; } return NO;"),
                                                m("invalidateCredentials")]),
                cls("SFIdentity", properties=[prop("certificate", "id", readonly=True), prop("privateKey", "id", readonly=True)]),
                cls("SFCertificate", properties=[prop("subject", "NSString *", readonly=True)])]
specs.append(s)

s = base("SensitiveContentAnalysis", "objc", "Sensitive content analysis unavailable; policy reported as disabled and analysis returns not-sensitive.")
s["classes"] = [cls("SCSensitivityAnalyzer", methods=[m("analysisPolicy", "NSInteger"),
                                                      m("analyzeImageFile:completionHandler:", "void", [["NSURL *", "u"], ["id", "h"]], body="(void)u; if (h) { ((void (^)(id, NSError *))h)(nil, nil); }")])]
specs.append(s)

s = base("SharedWithYou", "objc", "Shared with You highlights; highlight centre has no content.")
s["classes"] = [cls("SWHighlightCenter", properties=[prop("highlightCollectionTitle", "NSString *", readonly=True)],
                    methods=[m("highlightCenter", "SWHighlightCenter *", cls=True, body="static SWHighlightCenter *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[SWHighlightCenter alloc] init]; }); return s;"),
                             m("getHighlightForURL:completionHandler:", "void", [["NSURL *", "u"], ["id", "h"]], body="(void)u; if (h) { ((void (^)(id, NSError *))h)(nil, nil); }")]),
                cls("SWHighlight"), cls("SWCollaborationHighlight", "SWHighlight"), cls("SWHighlightCenterViewController", "NSViewController")]
s["imports"] = ["<dispatch/dispatch.h>"]
s["link_frameworks"].append("AppKit")
specs.append(s)

s = base("ShazamKit", "objc", "No audio fingerprint catalogue; sessions never match.")
s["constants"] = [ns("SHErrorDomain")]
s["classes"] = [cls("SHSession", properties=[prop("delegate", "id")], methods=[m("matchStreamingBuffer:atTime:", "void", [["id", "b"], ["id", "t"]])]),
                cls("SHSignature"), cls("SHSignatureGenerator"), cls("SHCatalog"), cls("SHCustomCatalog", "SHCatalog"), cls("SHMatch"), cls("SHMatchedMediaItem"), cls("SHMediaItem")]
specs.append(s)

s = base("SoundAnalysis", "objc", "Sound classification; analyzers accept requests but produce no results.")
s["classes"] = [cls("SNAudioFileAnalyzer", methods=[m("initWithURL:error:", "instancetype", [["NSURL *", "u"], ["NSError **", "e"]], body="(void)u; (void)e; return [super init];"),
                                                    m("addRequest:withObserver:error:", "BOOL", [["id", "r"], ["id", "o"], ["NSError **", "e"]], body="(void)r; (void)o; (void)e; return YES;"),
                                                    m("analyze"), m("cancelAnalysis")]),
                cls("SNAudioStreamAnalyzer", methods=[m("addRequest:withObserver:error:", "BOOL", [["id", "r"], ["id", "o"], ["NSError **", "e"]], body="(void)r; (void)o; (void)e; return YES;"),
                                                      m("removeAllRequests")]),
                cls("SNClassifySoundRequest"), cls("SNClassificationResult"), cls("SNClassification")]
specs.append(s)

s = base("SystemExtensions", "objc", "No system extension daemon; requests are never submitted/activated.")
s["constants"] = [ns("OSSystemExtensionErrorDomain")]
s["classes"] = [cls("OSSystemExtensionManager", methods=[m("sharedManager", "OSSystemExtensionManager *", cls=True, body="static OSSystemExtensionManager *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [[OSSystemExtensionManager alloc] init]; }); return s;"),
                                                        m("submitRequest:", "void", [["id", "r"]])]),
                cls("OSSystemExtensionRequest", properties=[prop("delegate", "id"), prop("identifier", "NSString *", readonly=True)]),
                cls("OSSystemExtensionProperties")]
s["imports"] = ["<dispatch/dispatch.h>"]
specs.append(s)

s = base("UserNotificationsUI", "objc", "Notification content extension protocol surface; marker classes only.", appkit=True)
s["classes"] = [cls("UNNotificationContentExtensionContext"), cls("UNNotificationAttachment")]
s["notes"] += " UNNotificationAttachment is defined by UserNotifications on Apple platforms and is intentionally a plain holder here."
specs.append(s)

s = base("VideoSubscriberAccount", "objc", "TV provider account access; status reports access not determined, requests fail with NSError.")
s["constants"] = [ns("VSErrorDomain"), ns("VSAccountManagerAccessDidChangeNotification")]
s["classes"] = [cls("VSAccountManager", properties=[prop("delegate", "id")],
                    methods=[m("checkAccessStatusWithOptions:completionHandler:", "void", [["NSDictionary *", "o"], ["id", "h"]], body="(void)o; if (h) { NSError *e = [NSError errorWithDomain:@\"VSErrorDomain\" code:3 userInfo:@{}]; ((void (^)(NSInteger, NSError *))h)(0, e); }")]),
                cls("VSAccountMetadata"), cls("VSSubscription")]
specs.append(s)

s = base("Virtualization", "objc", "Virtualization.framework; no VM backend, support reported as NO and VM start fails.")
s["constants"] = [ns("VZErrorDomain")]
s["classes"] = [cls("VZVirtualMachine", methods=[m("isSupported", "BOOL", cls=True), m("initWithConfiguration:", "instancetype", [["id", "c"]], body="(void)c; return [super init];"),
                                                 m("startWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { NSError *e = [NSError errorWithDomain:@\"VZErrorDomain\" code:1 userInfo:@{}]; ((void (^)(NSError *))h)(e); }"),
                                                 m("stopWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { ((void (^)(NSError *))h)(nil); }")],
                    properties=[prop("state", "NSInteger", readonly=True)]),
                cls("VZVirtualMachineConfiguration", methods=[m("validateWithError:", "BOOL", [["NSError **", "e"]], body="if (e) { *e = [NSError errorWithDomain:@\"VZErrorDomain\" code:1 userInfo:@{}]; } return NO;")],
                    properties=[prop("CPUCount", "NSUInteger", "1"), prop("memorySize", "unsigned long long", "1073741824")]),
                cls("VZVirtualMachineView", "NSView", properties=[prop("virtualMachine", "id")]),
                cls("VZLinuxBootLoader"), cls("VZBootLoader")]
s["link_frameworks"].append("AppKit")
specs.append(s)

s = base("VisionKit", "objc", "Document camera / image analysis UI; unsupported, inert views.", appkit=True)
s["classes"] = [cls("VNDocumentCameraViewController", "NSViewController", methods=[m("isSupported", "BOOL", cls=True)], properties=[prop("delegate", "id")]),
                cls("ImageAnalysisOverlayView", "NSView", properties=[prop("delegate", "id")]),
                cls("ImageAnalyzer", methods=[m("isSupported", "BOOL", cls=True)])]
specs.append(s)

missing = json.load(open(os.path.join(BASE, 'framework_matrix.json')))['counts']['missing_list']
have = {f[:-5] for f in os.listdir(SPECS) if f.endswith('.json') and f != 'appkit_foundation_quartzcore_gap_audit.json'}
names = [s['framework'] for s in specs]
assert len(names) == len(set(names)), 'dup'
bad = [n for n in names if n not in missing]
assert not bad, bad
overlap = []  # re-running rewrites the Phase 2 specs
assert not overlap, overlap
MK = "/System/Library/Frameworks/MapKit.framework/Versions/A/MapKit"
for s in specs:
    if s["framework"] in ("MapKitCoreLocation", "_MapKit_SwiftUI"):
        s["reexport_link_paths"] = {MK: "../MapKit/MapKit"}
    if s["framework"] == "_PhotosUI_SwiftUI":
        # link-time stand-in only (local read-only reference copy of overlay-014 PhotosUI); never published
        s["reexport_link_paths"] = {"/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI": "../../inventory/overlay-bins/PhotosUI"}
for s in specs: write(s)
remaining = [n for n in missing if n not in have and n not in names]
print('wrote', len(specs), 'phase1 specs in missing list:', len([n for n in missing if n in have]), 'still without spec:', remaining)
