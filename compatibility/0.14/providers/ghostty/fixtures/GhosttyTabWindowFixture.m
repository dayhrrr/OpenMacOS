// GhosttyTabWindowFixture.m — Native verification fixture for Ghostty 1.4.0 providers
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>
#include <stdbool.h>

extern CGColorRef CGColorCreateGenericGrayGamma2_2(CGFloat gray, CGFloat alpha);
extern int32_t CGSDefaultConnectionForThread(void);
extern uint64_t CGSGetActiveSpace(int32_t cid);
extern CFArrayRef CGSCopySpacesForWindows(int32_t cid, int selector, CFArrayRef windowIDs);
extern CGError CGSSetWindowBackgroundBlurRadius(int32_t cid, uint32_t wid, int radius);
extern int CGSSpaceGetType(int32_t cid, uint64_t sid);
extern bool CoreDockGetAutoHideEnabled(void);
extern void CoreDockSetAutoHideEnabled(bool flag);
extern void CoreDockGetOrientationAndPinning(int *orientation, int *pinning);
extern const CFStringRef kIOSurfaceColorSpace;

int main(void) {
    @autoreleasepool {
        int failures = 0;
        Class tabCls = objc_getClass("NSWindowTab");
        Class grpCls = objc_getClass("NSWindowTabGroup");
        Class winCls = objc_getClass("NSWindow");
        Class tbCls  = objc_getClass("NSToolbar");
        Class mfCls  = objc_getClass("NSMeasurementFormatter");
        if (!tabCls || !grpCls || !winCls || !tbCls || !mfCls) {
            fprintf(stderr, "FAIL: missing class (tab=%p grp=%p win=%p tb=%p mf=%p)\n", tabCls, grpCls, winCls, tbCls, mfCls);
            return 1;
        }
        SEL userPrefSel = sel_registerName("userTabbingPreference");
        if (!class_respondsToSelector(object_getClass((id)winCls), userPrefSel)) {
            fprintf(stderr, "FAIL: NSWindow missing +userTabbingPreference\n"); failures++;
        } else {
            NSInteger pref = ((NSInteger (*)(id, SEL))objc_msgSend)((id)winCls, userPrefSel);
            printf("OK: +[NSWindow userTabbingPreference] = %ld\n", (long)pref);
        }
        const char *winSels[] = { "tab", "tabGroup", "tabbedWindows", "addTabbedWindow:ordered:", "selectNextTab:", "selectPreviousTab:", "mergeAllWindows:", "moveTabToNewWindow:", "toggleTabBar:", "toggleTabOverview:" };
        for (size_t i = 0; i < sizeof(winSels)/sizeof(winSels[0]); i++) {
            if (!class_respondsToSelector(winCls, sel_registerName(winSels[i]))) {
                fprintf(stderr, "FAIL: NSWindow missing -%s\n", winSels[i]); failures++;
            }
        }
        if (!class_respondsToSelector(tbCls, sel_registerName("centeredItemIdentifiers")) || !class_respondsToSelector(tbCls, sel_registerName("setCenteredItemIdentifiers:"))) {
            fprintf(stderr, "FAIL: NSToolbar missing centeredItemIdentifiers\n"); failures++;
        }
        Class ctrlCls = objc_getClass("NSControl");
        if (!ctrlCls || !class_respondsToSelector(ctrlCls, sel_registerName("sizeThatFits:"))) {
            fprintf(stderr, "FAIL: NSControl missing -sizeThatFits:\n"); failures++;
        }
        Class colorCls = objc_getClass("NSColor");
        if (!colorCls || !class_respondsToSelector(object_getClass((id)colorCls), sel_registerName("systemMintColor"))) {
            fprintf(stderr, "FAIL: NSColor missing +systemMintColor\n"); failures++;
        }
        id w1 = [[NSObject alloc] init];
        id w2 = [[NSObject alloc] init];
        id grp = [[grpCls alloc] init];
        ((void (*)(id, SEL, id))objc_msgSend)(grp, sel_registerName("addWindow:"), w1);
        ((void (*)(id, SEL, id))objc_msgSend)(grp, sel_registerName("addWindow:"), w2);
        NSArray *wins = ((NSArray *(*)(id, SEL))objc_msgSend)(grp, sel_registerName("windows"));
        BOOL tabBarVis = ((BOOL (*)(id, SEL))objc_msgSend)(grp, sel_registerName("isTabBarVisible"));
        if ([wins count] != 2 || !tabBarVis) { fprintf(stderr, "FAIL: NSWindowTabGroup\n"); failures++; }
        else printf("OK: NSWindowTabGroup 2 tabs, isTabBarVisible=%d\n", tabBarVis);
        ((void (*)(id, SEL, id))objc_msgSend)(grp, sel_registerName("removeWindow:"), w2);
        [grp release]; [w1 release]; [w2 release];
        CGColorRef gray = CGColorCreateGenericGrayGamma2_2(0.5, 1.0);
        if (!gray) { fprintf(stderr, "FAIL: CGColorCreateGenericGrayGamma2_2\n"); failures++; } else CGColorRelease(gray);
        int32_t cid = CGSDefaultConnectionForThread();
        uint64_t sid = CGSGetActiveSpace(cid);
        CFArrayRef spaces = CGSCopySpacesForWindows(cid, 0, NULL);
        int orient = 0, pin = 0; CoreDockGetOrientationAndPinning(&orient, &pin);
        if (cid == 0 || sid == 0 || !spaces || !kIOSurfaceColorSpace || orient != 2) { fprintf(stderr, "FAIL: Graphics\n"); failures++; }
        else printf("OK: CGS cid=%d sid=%llu spaces=%ld orient=%d\n", cid, (unsigned long long)sid, (long)CFArrayGetCount(spaces), orient);
        if (spaces) CFRelease(spaces);
        if (failures == 0) { printf("ALL GHOSTTY PROVIDER CHECKS PASSED\n"); return 0; }
        return 1;
    }
}
