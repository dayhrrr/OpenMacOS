#!/usr/bin/env python3
"""Phase 2: clean-room companion/gap specs for thin native frameworks (specs/thin-companions/)."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from phase2_spec_helpers import *

def comp(name, target, language, notes, fws):
    return {"companion": name, "target_framework": target, "install_name": f"/usr/lib/lib{name}.dylib",
            "language": language, "link_frameworks": fws, "notes": notes}

def ra(cls_, methods): return {"class": cls_, "methods": methods}
SUB = "thin-companions"
def write_c(spec):
    d = os.path.join(SPECS, SUB); os.makedirs(d, exist_ok=True)
    p = os.path.join(d, spec["target_framework"] + ".json")
    json.dump(spec, open(p, "w"), indent=2); open(p, "a").write("\n")

# ---------------- WebKit ----------------
s = comp("OMWThin_WebKit", "WebKit", "objc",
  "Native PureDarwin WebKit exports 16 classes (WKWebView, WKWebViewConfiguration, WKUserContentController, WKUserScript, WKNavigation, "
  "WKPreferences, WKProcessPool, WKSnapshotConfiguration, WKUserContentController, WKWebpagePreferences, WKWebsiteDataStore, WKContentWorld, "
  "WKContentRuleListStore, WebView, WebFrame, WebPreferences, WebUndefined) and 9 WKWebsiteDataType* constants. "
  "Read-only method inventory (tools/objc_methods.py): WKWebView implements 16 methods (loadRequest:, loadHTMLString:baseURL:, loadFileURL:allowingReadAccessToURL:, "
  "evaluateJavaScript:completionHandler:, stopLoading, isLoading, navigation/UI delegates, configuration, init...) but NOT URL, title, estimatedProgress, "
  "canGoBack/canGoForward, reload, goBack/goForward, backForwardList or customUserAgent. WKWebViewConfiguration implements only userContentController (+KVC fallback). "
  "Classes absent everywhere in PD + overlay-014: WKNavigationAction, WKNavigationResponse, WKScriptMessage, WKDownload, WKFrameInfo, WKSecurityOrigin, "
  "WKBackForwardList, WKBackForwardListItem, WKHTTPCookieStore, WKOpenPanelParameters, WKFindConfiguration, WKFindResult. "
  "overlay-014 chains libOMW_WebKit.dylib (adds only WebActionNavigationTypeKey, WebElementLinkURLKey). "
  "App evidence (Word/Chrome/Ghostty methname tables, inventory/app_objc_methnames.json): webView:decidePolicyForNavigationAction:decisionHandler:, "
  "webView:createWebViewWithConfiguration:forNavigationAction:windowFeatures:, webView:navigationAction:didBecomeDownload:, "
  "userContentController:didReceiveScriptMessage:[replyHandler:], evaluateJavaScript:completionHandler:, canGoBack, canGoForward, estimatedProgress, "
  "websiteDataStore, preferences, processPool, httpCookieStore, takeSnapshotWithConfiguration:completionHandler:. "
  "LIMIT: PureDarwin's WebKit has no web content engine in this audit's evidence; these classes/methods only stop 'unrecognized selector' crashes and give "
  "delegates well-formed argument objects. They do not render web content.",
  ["WebKit", "AppKit"])
s["classes"] = [
  cls("WKFrameInfo", properties=[prop("mainFrame", "BOOL", readonly=True, getter="isMainFrame"), prop("request", "NSURLRequest *", readonly=True),
                                 prop("securityOrigin", "id", readonly=True), prop("webView", "id", readonly=True)]),
  cls("WKSecurityOrigin", properties=[prop("protocol", "NSString *", readonly=True), prop("host", "NSString *", readonly=True), prop("port", "NSInteger", readonly=True)]),
  cls("WKNavigationAction", properties=[prop("request", "NSURLRequest *", readonly=True), prop("navigationType", "NSInteger", "-1", readonly=True),
                                        prop("sourceFrame", "id", readonly=True), prop("targetFrame", "id", readonly=True),
                                        prop("shouldPerformDownload", "BOOL", readonly=True), prop("modifierFlags", "NSUInteger", readonly=True),
                                        prop("buttonNumber", "NSInteger", "-1", readonly=True)]),
  cls("WKNavigationResponse", properties=[prop("response", "NSURLResponse *", readonly=True), prop("forMainFrame", "BOOL", readonly=True, getter="isForMainFrame"),
                                          prop("canShowMIMEType", "BOOL", readonly=True)]),
  cls("WKScriptMessage", properties=[prop("body", "id", readonly=True), prop("webView", "id", readonly=True), prop("frameInfo", "id", readonly=True),
                                     prop("name", "NSString *", readonly=True), prop("world", "id", readonly=True)]),
  cls("WKDownload", properties=[prop("delegate", "id"), prop("originalRequest", "NSURLRequest *", readonly=True), prop("progress", "NSProgress *", readonly=True),
                                prop("webView", "id", readonly=True)],
      methods=[m("cancel:", "void", [["id", "h"]], body="(void)h; if (h) { ((void (^)(NSData *))h)(nil); }")]),
  cls("WKBackForwardListItem", properties=[prop("URL", "NSURL *", readonly=True), prop("title", "NSString *", readonly=True), prop("initialURL", "NSURL *", readonly=True)]),
  cls("WKBackForwardList", properties=[prop("currentItem", "id", readonly=True), prop("backItem", "id", readonly=True), prop("forwardItem", "id", readonly=True)],
      methods=[m("backList", "NSArray *", body="return [NSArray array];"), m("forwardList", "NSArray *", body="return [NSArray array];"),
               m("itemAtIndex:", "id", [["NSInteger", "i"]])]),
  cls("WKOpenPanelParameters", properties=[prop("allowsMultipleSelection", "BOOL", readonly=True), prop("allowsDirectories", "BOOL", readonly=True)]),
  cls("WKFindConfiguration", properties=[prop("backwards", "BOOL"), prop("caseSensitive", "BOOL"), prop("wraps", "BOOL", "YES")]),
  cls("WKFindResult", properties=[prop("matchFound", "BOOL", readonly=True)]),
  cls("WKHTTPCookieStore", methods=[m("getAllCookies:", "void", [["id", "h"]], body="if (h) { ((void (^)(NSArray *))h)([NSArray array]); }"),
                                    m("setCookie:completionHandler:", "void", [["id", "c"], ["id", "h"]], body="(void)c; if (h) { ((void (^)(void))h)(); }"),
                                    m("deleteCookie:completionHandler:", "void", [["id", "c"], ["id", "h"]], body="(void)c; if (h) { ((void (^)(void))h)(); }"),
                                    m("addObserver:", "void", [["id", "o"]]), m("removeObserver:", "void", [["id", "o"]])]),
]
s["runtime_additions"] = [
  ra("WKWebView", [
    m("URL", "NSURL *"), m("title", "NSString *"), m("estimatedProgress", "double"),
    m("canGoBack", "BOOL"), m("canGoForward", "BOOL"),
    m("reload", "id"), m("reloadFromOrigin", "id"), m("goBack", "id"), m("goForward", "id"),
    m("backForwardList", "id", body="return [[NSClassFromString(@\"WKBackForwardList\") alloc] init];"),
    m("allowsBackForwardNavigationGestures", "BOOL"), m("setAllowsBackForwardNavigationGestures:", "void", [["BOOL", "v"]]),
    m("customUserAgent", "NSString *", body="return objc_getAssociatedObject(self, @selector(customUserAgent));"),
    m("setCustomUserAgent:", "void", [["NSString *", "v"]], body="objc_setAssociatedObject(self, @selector(customUserAgent), v, OBJC_ASSOCIATION_COPY_NONATOMIC);"),
    m("pageZoom", "CGFloat", default="1.0"), m("setPageZoom:", "void", [["CGFloat", "v"]]),
    m("allowsMagnification", "BOOL", default="YES"), m("setAllowsMagnification:", "void", [["BOOL", "v"]]),
    m("inspectable", "BOOL"), m("setInspectable:", "void", [["BOOL", "v"]]),
  ]),
  ra("WKWebViewConfiguration", [
    m("preferences", "id", body="id p = objc_getAssociatedObject(self, @selector(preferences)); if (!p) { p = [[NSClassFromString(@\"WKPreferences\") alloc] init]; objc_setAssociatedObject(self, @selector(preferences), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } return p;"),
    m("setPreferences:", "void", [["id", "p"]], body="objc_setAssociatedObject(self, @selector(preferences), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);"),
    m("websiteDataStore", "id", body="id d = objc_getAssociatedObject(self, @selector(websiteDataStore)); if (!d) { Class c = NSClassFromString(@\"WKWebsiteDataStore\"); if ([c respondsToSelector:@selector(defaultDataStore)]) d = ((id (*)(id, SEL))objc_msgSend)(c, @selector(defaultDataStore)); objc_setAssociatedObject(self, @selector(websiteDataStore), d, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } return d;"),
    m("setWebsiteDataStore:", "void", [["id", "d"]], body="objc_setAssociatedObject(self, @selector(websiteDataStore), d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);"),
    m("processPool", "id", body="id p = objc_getAssociatedObject(self, @selector(processPool)); if (!p) { p = [[NSClassFromString(@\"WKProcessPool\") alloc] init]; objc_setAssociatedObject(self, @selector(processPool), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } return p;"),
    m("setProcessPool:", "void", [["id", "p"]], body="objc_setAssociatedObject(self, @selector(processPool), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);"),
    m("defaultWebpagePreferences", "id", body="id p = objc_getAssociatedObject(self, @selector(defaultWebpagePreferences)); if (!p) { p = [[NSClassFromString(@\"WKWebpagePreferences\") alloc] init]; objc_setAssociatedObject(self, @selector(defaultWebpagePreferences), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } return p;"),
    m("setDefaultWebpagePreferences:", "void", [["id", "p"]], body="objc_setAssociatedObject(self, @selector(defaultWebpagePreferences), p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);"),
    m("applicationNameForUserAgent", "NSString *", body="return objc_getAssociatedObject(self, @selector(applicationNameForUserAgent));"),
    m("setApplicationNameForUserAgent:", "void", [["NSString *", "v"]], body="objc_setAssociatedObject(self, @selector(applicationNameForUserAgent), v, OBJC_ASSOCIATION_COPY_NONATOMIC);"),
    m("allowsInlineMediaPlayback", "BOOL"), m("setAllowsInlineMediaPlayback:", "void", [["BOOL", "v"]]),
    m("mediaTypesRequiringUserActionForPlayback", "NSUInteger"), m("setMediaTypesRequiringUserActionForPlayback:", "void", [["NSUInteger", "v"]]),
    m("limitsNavigationsToAppBoundDomains", "BOOL"), m("setLimitsNavigationsToAppBoundDomains:", "void", [["BOOL", "v"]]),
    m("upgradeKnownHostsToHTTPS", "BOOL", default="YES"), m("setUpgradeKnownHostsToHTTPS:", "void", [["BOOL", "v"]]),
  ]),
  ra("WKWebsiteDataStore", [
    m("httpCookieStore", "id", body="id s = objc_getAssociatedObject(self, @selector(httpCookieStore)); if (!s) { s = [[NSClassFromString(@\"WKHTTPCookieStore\") alloc] init]; objc_setAssociatedObject(self, @selector(httpCookieStore), s, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } return s;"),
  ]),
  ra("WKUserContentController", [
    m("addScriptMessageHandler:contentWorld:name:", "void", [["id", "h"], ["id", "w"], ["NSString *", "n"]],
      body="if ([self respondsToSelector:@selector(addScriptMessageHandler:name:)]) { ((void (*)(id, SEL, id, id))objc_msgSend)(self, @selector(addScriptMessageHandler:name:), h, n); }"),
    m("removeScriptMessageHandlerForName:contentWorld:", "void", [["NSString *", "n"], ["id", "w"]],
      body="if ([self respondsToSelector:@selector(removeScriptMessageHandlerForName:)]) { ((void (*)(id, SEL, id))objc_msgSend)(self, @selector(removeScriptMessageHandlerForName:), n); }"),
  ]),
]
s["imports"] = ["<objc/message.h>"]
write_c(s)

# ---------------- PDFKit ----------------
s = comp("OMWThin_PDFKit", "PDFKit", "objc",
  "Native PureDarwin PDFKit exports only PDFDocument, which implements initWithURL:, initWithData:, pageCount, documentURL, string, dataRepresentation, writeToURL:. "
  "overlay-014 chains libOMW_PDFKit.dylib which adds PDFView (document, setDocument:, autoScales, scaleFactor). "
  "Missing classes: PDFPage, PDFAnnotation, PDFSelection, PDFOutline, PDFDestination, PDFThumbnailView. "
  "App evidence (Word methnames): pageAtIndex:, currentPage, currentSelection, setCurrentSelection:, clearSelection, goToFirstPage:/goToLastPage:/goToNextPage:/goToPreviousPage:, "
  "isLocked, isEncrypted, documentAttributes, pageAtIndex:. "
  "LIMIT: no PDF parser is added; PDFPage objects are empty placeholders with geometry only if a parser exists.",
  ["PDFKit", "AppKit"])
s["classes"] = [
  cls("PDFPage", properties=[prop("document", "id", readonly=True), prop("label", "NSString *", readonly=True), prop("rotation", "NSInteger")],
      methods=[m("boundsForBox:", "NSRect", [["NSInteger", "b"]]), m("string", "NSString *"), m("attributedString", "NSAttributedString *"),
               m("numberOfCharacters", "NSUInteger"), m("annotations", "NSArray *", body="return [NSArray array];"),
               m("addAnnotation:", "void", [["id", "a"]]), m("removeAnnotation:", "void", [["id", "a"]]),
               m("thumbnailOfSize:forBox:", "id", [["NSSize", "s"], ["NSInteger", "b"]]),
               m("selectionForRange:", "id", [["NSRange", "r"]]), m("selectionForRect:", "id", [["NSRect", "r"]])]),
  cls("PDFAnnotation", properties=[prop("type", "NSString *"), prop("bounds", "NSRect"), prop("page", "id"), prop("contents", "NSString *"),
                                   prop("userName", "NSString *"), prop("shouldDisplay", "BOOL", "YES"), prop("shouldPrint", "BOOL", "YES")],
      methods=[m("initWithBounds:forType:withProperties:", "instancetype", [["NSRect", "b"], ["NSString *", "t"], ["NSDictionary *", "p"]],
                 body="self = [super init]; if (self) { _bounds = b; _type = [t copy]; (void)p; _shouldDisplay = YES; _shouldPrint = YES; } return self;")]),
  cls("PDFSelection", properties=[prop("string", "NSString *", readonly=True), prop("attributedString", "NSAttributedString *", readonly=True)],
      methods=[m("pages", "NSArray *", body="return [NSArray array];"), m("boundsForPage:", "NSRect", [["id", "p"]]),
               m("addSelection:", "void", [["id", "s"]]), m("drawForPage:withBox:active:", "void", [["id", "p"], ["NSInteger", "b"], ["BOOL", "a"]])]),
  cls("PDFOutline", properties=[prop("label", "NSString *"), prop("destination", "id"), prop("parent", "id", readonly=True)],
      methods=[m("numberOfChildren", "NSUInteger"), m("childAtIndex:", "id", [["NSUInteger", "i"]]),
               m("index", "NSUInteger"), m("isOpen", "BOOL", default="YES")]),
  cls("PDFDestination", properties=[prop("page", "id", readonly=True), prop("point", "NSPoint", readonly=True)],
      methods=[m("initWithPage:atPoint:", "instancetype", [["id", "p"], ["NSPoint", "pt"]], body="self = [super init]; if (self) { _page = p; _point = pt; } return self;")]),
  cls("PDFThumbnailView", "NSView", properties=[prop("PDFView", "id"), prop("thumbnailSize", "NSSize"), prop("backgroundColor", "id")]),
]
s["runtime_additions"] = [
  ra("PDFDocument", [
    m("pageAtIndex:", "id", [["NSUInteger", "i"]], body="(void)i; return nil; /* no PDF parser in this companion */"),
    m("indexForPage:", "NSUInteger", [["id", "p"]], body="(void)p; return (NSUInteger)NSNotFound;"),
    m("isLocked", "BOOL"), m("isEncrypted", "BOOL"),
    m("unlockWithPassword:", "BOOL", [["NSString *", "p"]]),
    m("documentAttributes", "NSDictionary *", body="return [NSDictionary dictionary];"),
    m("outlineRoot", "id"),
    m("selectionForEntireDocument", "id"),
    m("findString:withOptions:", "NSArray *", [["NSString *", "s"], ["NSUInteger", "o"]], body="return [NSArray array];"),
    m("allowsPrinting", "BOOL", default="YES"), m("allowsCopying", "BOOL", default="YES"),
    m("delegate", "id", body="return objc_getAssociatedObject(self, @selector(delegate));"),
    m("setDelegate:", "void", [["id", "d"]], body="objc_setAssociatedObject(self, @selector(delegate), d, OBJC_ASSOCIATION_ASSIGN);"),
  ]),
  ra("PDFView", [
    m("currentPage", "id"), m("currentDestination", "id"), m("currentSelection", "id", body="return objc_getAssociatedObject(self, @selector(currentSelection));"),
    m("setCurrentSelection:", "void", [["id", "s"]], body="objc_setAssociatedObject(self, @selector(currentSelection), s, OBJC_ASSOCIATION_RETAIN_NONATOMIC);"),
    m("clearSelection"),
    m("goToPage:", "void", [["id", "p"]]), m("goToFirstPage:", "void", [["id", "s"]]), m("goToLastPage:", "void", [["id", "s"]]),
    m("goToNextPage:", "void", [["id", "s"]]), m("goToPreviousPage:", "void", [["id", "s"]]),
    m("canGoToNextPage", "BOOL"), m("canGoToPreviousPage", "BOOL"),
    m("displayMode", "NSInteger", default="1"), m("setDisplayMode:", "void", [["NSInteger", "v"]]),
    m("displayDirection", "NSInteger"), m("setDisplayDirection:", "void", [["NSInteger", "v"]]),
    m("displaysPageBreaks", "BOOL", default="YES"), m("setDisplaysPageBreaks:", "void", [["BOOL", "v"]]),
    m("minScaleFactor", "CGFloat", default="0.25"), m("setMinScaleFactor:", "void", [["CGFloat", "v"]]),
    m("maxScaleFactor", "CGFloat", default="4.0"), m("setMaxScaleFactor:", "void", [["CGFloat", "v"]]),
    m("delegate", "id", body="return objc_getAssociatedObject(self, @selector(delegate));"),
    m("setDelegate:", "void", [["id", "d"]], body="objc_setAssociatedObject(self, @selector(delegate), d, OBJC_ASSOCIATION_ASSIGN);"),
  ]),
]
write_c(s)

# ---------------- AVFAudio / AVFoundation ----------------
s = comp("OMWThin_AVFAudio", "AVFAudio", "objc",
  "Native AVFAudio re-exports AVFoundation and exports 11 constants; AVFoundation exports AVAudioEngine, AVAudioRecorder, AVAudioSession and players' "
  "asset classes, but AVAudioPlayer is not exported by AVFAudio or AVFoundation (checked _OBJC_CLASS_$_AVAudioPlayer across pd-bins and overlay-bins). "
  "Also absent: AVAudioPlayerNode, AVAudioFormat, AVAudioPCMBuffer, AVAudioFile, AVAudioUnit, AVAudioMixerNode. "
  "LIMIT: no audio decoding/output is implemented. AVAudioPlayer reports failure to initialise (returns nil + NSError) rather than pretending to play.",
  ["AVFAudio", "AVFoundation"])
s["constants"] = [ns("AVAudioPlayerDidFinishPlayingNotification")]
s["classes"] = [
  cls("AVAudioPlayer", properties=[prop("delegate", "id"), prop("volume", "float", "1.0"), prop("pan", "float"), prop("rate", "float", "1.0"),
                                   prop("enableRate", "BOOL"), prop("numberOfLoops", "NSInteger"), prop("currentTime", "NSTimeInterval"),
                                   prop("meteringEnabled", "BOOL", getter="isMeteringEnabled"),
                                   prop("playing", "BOOL", readonly=True, getter="isPlaying"), prop("numberOfChannels", "NSUInteger", readonly=True),
                                   prop("duration", "NSTimeInterval", readonly=True), prop("url", "NSURL *", readonly=True), prop("data", "NSData *", readonly=True),
                                   prop("settings", "NSDictionary *", readonly=True)],
      methods=[m("initWithContentsOfURL:error:", "id", [["NSURL *", "u"], ["NSError **", "e"]],
                 body="(void)u; if (e) { *e = [NSError errorWithDomain:@\"OMWThinAVFAudio\" code:-1 userInfo:@{@\"NSLocalizedDescriptionKey\": @\"audio playback is not implemented\"}]; } [self release]; return nil;"),
               m("initWithData:error:", "id", [["NSData *", "d"], ["NSError **", "e"]],
                 body="(void)d; if (e) { *e = [NSError errorWithDomain:@\"OMWThinAVFAudio\" code:-1 userInfo:@{@\"NSLocalizedDescriptionKey\": @\"audio playback is not implemented\"}]; } [self release]; return nil;"),
               m("prepareToPlay", "BOOL"), m("play", "BOOL"), m("playAtTime:", "BOOL", [["NSTimeInterval", "t"]]),
               m("pause"), m("stop"),
               m("setVolume:fadeDuration:", "void", [["float", "v"], ["NSTimeInterval", "d"]], body="(void)d; _volume = v;"),
               m("updateMeters"), m("averagePowerForChannel:", "float", [["NSUInteger", "c"]], default="-160.0"),
               m("peakPowerForChannel:", "float", [["NSUInteger", "c"]], default="-160.0"),
               m("deviceCurrentTime", "NSTimeInterval")]),
  cls("AVAudioFormat", properties=[prop("sampleRate", "double", readonly=True), prop("channelCount", "unsigned int", readonly=True)],
      methods=[m("initStandardFormatWithSampleRate:channels:", "instancetype", [["double", "sr"], ["unsigned int", "ch"]],
                 body="self = [super init]; if (self) { _sampleRate = sr; _channelCount = ch; } return self;")]),
  cls("AVAudioPCMBuffer", properties=[prop("format", "id", readonly=True), prop("frameCapacity", "unsigned int", readonly=True), prop("frameLength", "unsigned int")],
      methods=[m("initWithPCMFormat:frameCapacity:", "instancetype", [["id", "f"], ["unsigned int", "c"]], body="self = [super init]; if (self) { _format = f; _frameCapacity = c; } return self;")]),
  cls("AVAudioFile", properties=[prop("url", "NSURL *", readonly=True), prop("length", "long long", readonly=True)]),
]
write_c(s)

# ---------------- AVKit ----------------
s = comp("OMWThin_AVKit", "AVKit", "objc",
  "Native AVKit exports only AVPlayerView, which implements player, controlsStyle, videoGravity, showsFullScreenToggleButton, allowsPictureInPicturePlayback. "
  "Missing: AVRoutePickerView, AVCaptureView, AVPlayerView picture-in-picture delegate accessors. "
  "LIMIT: no video rendering is added.",
  ["AVKit", "AppKit"])
s["classes"] = [cls("AVRoutePickerView", "NSView", properties=[prop("delegate", "id"), prop("routePickerButtonColorForStateNormal", "id")])]
s["runtime_additions"] = [
  ra("AVPlayerView", [
    m("updatesNowPlayingInfoCenter", "BOOL", default="YES"), m("setUpdatesNowPlayingInfoCenter:", "void", [["BOOL", "v"]]),
    m("showsSharingServiceButton", "BOOL"), m("setShowsSharingServiceButton:", "void", [["BOOL", "v"]]),
    m("pictureInPictureDelegate", "id", body="return objc_getAssociatedObject(self, @selector(pictureInPictureDelegate));"),
    m("setPictureInPictureDelegate:", "void", [["id", "d"]], body="objc_setAssociatedObject(self, @selector(pictureInPictureDelegate), d, OBJC_ASSOCIATION_ASSIGN);"),
    m("delegate", "id", body="return objc_getAssociatedObject(self, @selector(delegate));"),
    m("setDelegate:", "void", [["id", "d"]], body="objc_setAssociatedObject(self, @selector(delegate), d, OBJC_ASSOCIATION_ASSIGN);"),
    m("videoBounds", "NSRect", body="return [(NSView *)self bounds];"),
    m("isReadyForDisplay", "BOOL"),
    m("contentOverlayView", "id"),
    m("canBeginTrimming", "BOOL"),
  ]),
]
write_c(s)

# ---------------- ColorSync ----------------
s = comp("OMWThin_ColorSync", "ColorSync", "c",
  "Native ColorSync exports 8 symbols: CGDisplayCreateUUIDFromDisplayID, CGDisplayGetDisplayIDFromUUID, ColorSyncDeviceCopyDeviceInfo and 5 kColorSync* constants. "
  "Ghostty imports CGDisplayCreateUUIDFromDisplayID (inventory/app_imports_all.json). No ColorSyncProfileRef/ColorSyncTransform API is exported. "
  "The companion adds profile/transform entry points with documented failure behaviour: profile creation returns NULL, transforms return false, "
  "iterators call nothing. No ICC profile parsing is implemented.",
  ["ColorSync", "CoreFoundation"])
s["typedefs"] = ["typedef const void *om_cs_ref;", "typedef unsigned int om_uint32;", "typedef unsigned char om_bool;"]
s["functions"] = [
  fn("ColorSyncProfileCreateWithURL", "const void *", [["const void *", "url"], ["void **", "err"]], body="(void)url; if (err) *(void **)err = (void *)0; return (const void *)0;"),
  fn("ColorSyncProfileCreateWithData", "const void *", [["const void *", "data"], ["void **", "err"]], body="(void)data; if (err) *(void **)err = (void *)0; return (const void *)0;"),
  fn("ColorSyncProfileCreate", "const void *", [["const void *", "data"]], body="(void)data; return (const void *)0;"),
  fn("ColorSyncProfileCreateWithName", "const void *", [["const void *", "name"]], default="(const void *)0"),
  fn("ColorSyncProfileCreateDeviceProfile", "const void *", [["const void *", "cls"], ["const void *", "dev"], ["const void *", "prof"]]),
  fn("ColorSyncProfileCopyData", "const void *", [["const void *", "prof"], ["void **", "err"]], body="(void)prof; if (err) *(void **)err = (void *)0; return (const void *)0;"),
  fn("ColorSyncProfileCopyHeader", "const void *", [["const void *", "prof"]]),
  fn("ColorSyncProfileCopyDescriptionString", "const void *", [["const void *", "prof"]]),
  fn("ColorSyncProfileVerify", "unsigned char", [["const void *", "prof"], ["void **", "errs"], ["void **", "warns"]], body="(void)prof; if (errs) *errs = (void *)0; if (warns) *warns = (void *)0; return 0;"),
  fn("ColorSyncProfileIsWideGamut", "unsigned char", [["const void *", "prof"]]),
  fn("ColorSyncProfileIsMatrixBased", "unsigned char", [["const void *", "prof"]]),
  fn("ColorSyncProfileIsPQBased", "unsigned char", [["const void *", "prof"]]),
  fn("ColorSyncProfileIsHLGBased", "unsigned char", [["const void *", "prof"]]),
  fn("ColorSyncProfileGetMD5", "void", [["const void *", "prof"]], body="(void)prof; /* returns a 16-byte struct by value on x86_64; cannot be expressed safely without the real type; intentionally omitted from behaviour */"),
  fn("ColorSyncTransformCreate", "const void *", [["const void *", "arr"], ["const void *", "opts"]]),
  fn("ColorSyncTransformConvert", "unsigned char", [["const void *", "t"], ["unsigned long", "w"], ["unsigned long", "h"], ["void *", "dst"], ["unsigned int", "df"], ["unsigned int", "dl"], ["unsigned long", "dbpr"], ["const void *", "src"], ["unsigned int", "sf"], ["unsigned int", "sl"], ["unsigned long", "sbpr"], ["const void *", "opts"]]),
  fn("ColorSyncIterateInstalledProfiles", "void", [["void *", "cb"], ["void *", "seed"], ["void *", "info"], ["unsigned char *", "stop"]], body="(void)cb; (void)seed; (void)info; if (stop) *stop = 1;"),
  fn("ColorSyncProfileGetTypeID", "unsigned long"),
  fn("ColorSyncTransformGetTypeID", "unsigned long"),
]
s["notes"] += " ColorSyncProfileGetMD5 really returns a 16-byte CFUUIDBytes struct; the stub declares it void and is therefore NOT ABI-compatible for callers. It is listed only as a known gap and must not be relied on."
write_c(s)

# ---------------- CloudKit ----------------
s = comp("OMWThin_CloudKit", "CloudKit", "objc",
  "Native CloudKit exports 6 symbols: CKContainer, CKDatabase, CKErrorDomain, CKAccountChangedNotification (+ metaclass symbols). "
  "CKContainer implements defaultContainer, containerWithIdentifier:, containerIdentifier, private/public/sharedCloudDatabase, accountStatusWithCompletionHandler:; "
  "CKDatabase implements no methods. Missing: CKRecord, CKRecordID, CKRecordZone, CKRecordZoneID, CKQuery, CKShare, CKOperation subclasses. "
  "OFFLINE/UNAUTHENTICATED ONLY: there is no iCloud access. Every database operation completes with CKErrorDomain code 1 "
  "(CKErrorInternalError is not used; 1 is CKErrorInternalError? see note) ... "
  "Account status is left to the native CKContainer. No CloudKit app usage was found in Word/Chrome/Ghostty imports.",
  ["CloudKit"])
s["notes"] = s["notes"].replace("code 1 (CKErrorInternalError is not used; 1 is CKErrorInternalError? see note) ... ", "code 9 (CKErrorNotAuthenticated) ")
s["constants"] = [ns("CKRecordChangedErrorKey"), scalar("OMWThinCloudKitOfflineOnly", "int", "1")]
ERRCK = "if (h) { NSError *e = [NSError errorWithDomain:@\"CKErrorDomain\" code:9 userInfo:@{@\"NSLocalizedDescriptionKey\": @\"CloudKit is unavailable: no iCloud access in this compatibility layer\"}];"
s["classes"] = [
  cls("CKRecordID", properties=[prop("recordName", "NSString *", readonly=True), prop("zoneID", "id", readonly=True)],
      methods=[m("initWithRecordName:", "instancetype", [["NSString *", "n"]], body="self = [super init]; if (self) { _recordName = [n copy]; } return self;"),
               m("initWithRecordName:zoneID:", "instancetype", [["NSString *", "n"], ["id", "z"]], body="self = [super init]; if (self) { _recordName = [n copy]; _zoneID = z; } return self;")]),
  cls("CKRecordZoneID", properties=[prop("zoneName", "NSString *", readonly=True), prop("ownerName", "NSString *", readonly=True)],
      methods=[m("initWithZoneName:ownerName:", "instancetype", [["NSString *", "z"], ["NSString *", "o"]], body="self = [super init]; if (self) { _zoneName = [z copy]; _ownerName = [o copy]; } return self;"),
               m("defaultRecordZoneID", "id", cls=True, body="return [[CKRecordZoneID alloc] initWithZoneName:@\"_defaultZone\" ownerName:@\"__defaultOwner__\"];")]),
  cls("CKRecordZone", properties=[prop("zoneID", "id", readonly=True)],
      methods=[m("initWithZoneName:", "instancetype", [["NSString *", "z"]], body="self = [super init]; if (self) { _zoneID = [[CKRecordZoneID alloc] initWithZoneName:z ownerName:@\"__defaultOwner__\"]; } return self;"),
               m("defaultRecordZone", "id", cls=True, body="return [[CKRecordZone alloc] initWithZoneName:@\"_defaultZone\"];")]),
  cls("CKRecord", properties=[prop("recordID", "id", readonly=True), prop("recordType", "NSString *", readonly=True), prop("creationDate", "NSDate *", readonly=True),
                              prop("modificationDate", "NSDate *", readonly=True), prop("recordChangeTag", "NSString *", readonly=True)],
      methods=[m("initWithRecordType:", "instancetype", [["NSString *", "t"]], body="self = [super init]; if (self) { _recordType = [t copy]; _fields = [[NSMutableDictionary alloc] init]; } return self;"),
               m("initWithRecordType:recordID:", "instancetype", [["NSString *", "t"], ["id", "r"]], body="self = [super init]; if (self) { _recordType = [t copy]; _recordID = r; _fields = [[NSMutableDictionary alloc] init]; } return self;"),
               m("objectForKey:", "id", [["id", "k"]], body="return [_fields objectForKey:k];"),
               m("setObject:forKey:", "void", [["id", "o"], ["id", "k"]], body="if (o) [_fields setObject:o forKey:k]; else [_fields removeObjectForKey:k];"),
               m("objectForKeyedSubscript:", "id", [["id", "k"]], body="return [_fields objectForKey:k];"),
               m("setObject:forKeyedSubscript:", "void", [["id", "o"], ["id", "k"]], body="if (o) [_fields setObject:o forKey:k]; else [_fields removeObjectForKey:k];"),
               m("allKeys", "NSArray *", body="return [_fields allKeys];")]),
  cls("CKQuery", properties=[prop("recordType", "NSString *", readonly=True), prop("predicate", "NSPredicate *", readonly=True), prop("sortDescriptors", "NSArray *")],
      methods=[m("initWithRecordType:predicate:", "instancetype", [["NSString *", "t"], ["NSPredicate *", "p"]], body="self = [super init]; if (self) { _recordType = [t copy]; _predicate = p; } return self;")]),
  cls("CKShare"),
  cls("CKOperation", properties=[prop("configuration", "id")]),
  cls("CKDatabaseOperation", "CKOperation"),
]
# CKRecord needs ivar _fields; generator supports ivars per class
next(c for c in s["classes"] if c["name"]=="CKRecord")["ivars"] = [["NSMutableDictionary *", "_fields"]]
s["runtime_additions"] = [
  ra("CKDatabase", [
    m("fetchRecordWithID:completionHandler:", "void", [["id", "r"], ["id", "h"]], body="(void)r; " + ERRCK + " ((void (^)(id, NSError *))h)(nil, e); }"),
    m("saveRecord:completionHandler:", "void", [["id", "r"], ["id", "h"]], body="(void)r; " + ERRCK + " ((void (^)(id, NSError *))h)(nil, e); }"),
    m("deleteRecordWithID:completionHandler:", "void", [["id", "r"], ["id", "h"]], body="(void)r; " + ERRCK + " ((void (^)(id, NSError *))h)(nil, e); }"),
    m("performQuery:inZoneWithID:completionHandler:", "void", [["id", "q"], ["id", "z"], ["id", "h"]], body="(void)q; (void)z; " + ERRCK + " ((void (^)(id, NSError *))h)(nil, e); }"),
    m("fetchAllRecordZonesWithCompletionHandler:", "void", [["id", "h"]], body=ERRCK + " ((void (^)(id, NSError *))h)(nil, e); }"),
    m("addOperation:", "void", [["id", "op"]], body="(void)op; /* offline: operations are not executed */"),
  ]),
  ra("CKContainer", [
    m("accountStatusWithCompletionHandler:", "void", [["id", "h"]], body="if (h) { NSError *e = [NSError errorWithDomain:@\"CKErrorDomain\" code:9 userInfo:@{@\"NSLocalizedDescriptionKey\": @\"No iCloud account: CloudKit compatibility layer is offline only\"}]; ((void (^)(NSInteger, NSError *))h)(3, e); }", cls=False),
  ]),
]
write_c(s)
_cs = json.load(open(os.path.join(SPECS, SUB, "ColorSync.json")))
_csp = os.path.join(SPECS, SUB, "ColorSync.json")
for f in _cs["functions"]:
    if f["ret"].strip().endswith("*") and "body" not in f and "default" not in f:
        f["default"] = "(const void *)0"
    if f["name"] == "ColorSyncProfileGetMD5":
        f["body"] = "(void)prof; /* GAP: real ColorSyncProfileGetMD5 returns a 16-byte CFUUIDBytes struct by value; this stub returns nothing and is NOT ABI-compatible. Do not call. */"
json.dump(_cs, open(_csp, "w"), indent=2); open(_csp, "a").write("\n")
print("thin companion specs written:", sorted(os.listdir(os.path.join(SPECS, SUB))))
