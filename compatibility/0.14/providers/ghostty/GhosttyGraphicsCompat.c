// GhosttyGraphicsCompat.c — CoreGraphics, ApplicationServices (CoreDock), and IOSurface symbols for Ghostty 1.4.0
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>
#include <stdint.h>

CGColorRef CGColorCreateGenericGrayGamma2_2(CGFloat gray, CGFloat alpha) {
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceGenericGrayGamma2_2);
    if (!cs) cs = CGColorSpaceCreateDeviceGray();
    CGFloat comps[2] = { gray, alpha };
    CGColorRef color = CGColorCreate(cs, comps);
    if (cs) CGColorSpaceRelease(cs);
    return color;
}

typedef uint64_t CGSSpaceID;

CGSConnectionID CGSDefaultConnectionForThread(void) {
    return 1;
}

CGSSpaceID CGSGetActiveSpace(CGSConnectionID cid) {
    (void)cid;
    return 1;
}

int CGSSpaceGetType(CGSConnectionID cid, CGSSpaceID sid) {
    (void)cid; (void)sid;
    return 0;
}

CFArrayRef CGSCopySpacesForWindows(CGSConnectionID cid, int selector, CFArrayRef windowIDs) {
    (void)cid; (void)selector; (void)windowIDs;
    int64_t spaceId = 1;
    CFNumberRef num = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &spaceId);
    if (!num) return CFArrayCreate(kCFAllocatorDefault, NULL, 0, &kCFTypeArrayCallBacks);
    const void *vals[1] = { num };
    CFArrayRef arr = CFArrayCreate(kCFAllocatorDefault, vals, 1, &kCFTypeArrayCallBacks);
    CFRelease(num);
    return arr;
}

CGError CGSSetWindowBackgroundBlurRadius(CGSConnectionID cid, uint32_t wid, int radius) {
    (void)cid; (void)wid; (void)radius;
    return kCGErrorSuccess;
}

static bool pdDockAutoHide = false;
bool CoreDockGetAutoHideEnabled(void) { return pdDockAutoHide; }
void CoreDockSetAutoHideEnabled(bool flag) { pdDockAutoHide = flag; }
void CoreDockGetOrientationAndPinning(int *orientation, int *pinning) {
    if (orientation) *orientation = 2;
    if (pinning) *pinning = 0;
}

const CFStringRef kIOSurfaceColorSpace = CFSTR("IOSurfaceColorSpace");
