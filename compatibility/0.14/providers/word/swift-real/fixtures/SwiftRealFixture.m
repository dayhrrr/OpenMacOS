#import <Foundation/Foundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stdint.h>
#include <stdio.h>

typedef struct {
    const void *metadata;
    uintptr_t state;
} SwiftMetadataResponse;

/* Swift x86_64 metadata accessor ABI: arg0 (request) in rdi -> returns (rax=metadata, rdx=state) */
extern SwiftMetadataResponse ma_Spring(uintptr_t req) __asm__("_$s7SwiftUI6SpringVMa");
extern SwiftMetadataResponse ma_UnitCurve(uintptr_t req) __asm__("_$s7SwiftUI9UnitCurveVMa");
extern SwiftMetadataResponse ma_Glass(uintptr_t req) __asm__("_$s7SwiftUI5GlassVMa");
extern SwiftMetadataResponse ma_KeyPressPhases(uintptr_t req) __asm__("_$s7SwiftUI8KeyPressV6PhasesVMa");
extern SwiftMetadataResponse ma_TabSearchActivation(uintptr_t req) __asm__("_$s7SwiftUI19TabSearchActivationVMa");
extern SwiftMetadataResponse ma_DefaultGlassEffectShape(uintptr_t req) __asm__("_$s7SwiftUI23DefaultGlassEffectShapeVMa");
extern SwiftMetadataResponse ma_Announcement(uintptr_t req) __asm__("_$s13Accessibility0A12NotificationO12AnnouncementVMa");
extern SwiftMetadataResponse ma_ScreenChanged(uintptr_t req) __asm__("_$s13Accessibility0A12NotificationO13ScreenChangedVMa");
extern SwiftMetadataResponse ma_HeadingLevel(uintptr_t req) __asm__("_$s10Foundation15AttributeScopesO13AccessibilityE0D10AttributesV012HeadingLevelB0O0fG0OMa");
extern SwiftMetadataResponse ma_AppKitAttributes(uintptr_t req) __asm__("_$s10Foundation15AttributeScopesO6AppKitE0dE10AttributesVMa");
extern SwiftMetadataResponse ma_WidgetRenderingMode(uintptr_t req) __asm__("_$s9WidgetKit0A13RenderingModeVMa");
extern SwiftMetadataResponse ma_TimelineReloadPolicy(uintptr_t req) __asm__("_$s9WidgetKit20TimelineReloadPolicyVMa");

extern CGColorRef cg_black(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5blackABvgZ");
extern CGColorRef cg_white(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5whiteABvgZ");
extern CGColorRef cg_clear(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ");

static int check_ma(const char *name, SwiftMetadataResponse (*fn)(uintptr_t)) {
    SwiftMetadataResponse r = fn(0 /* Complete */);
    if (!r.metadata || r.state != 0) {
        fprintf(stderr, "FAIL %s: metadata=%p state=%lu\n", name, r.metadata, (unsigned long)r.state);
        return 1;
    }
    printf("OPENMAC_SWIFT_REAL_MA %s metadata=%p state=%lu PASS\n", name, r.metadata, (unsigned long)r.state);
    return 0;
}

int main(void) {
    int fails = 0;
    fails += check_ma("SwiftUI.Spring", ma_Spring);
    fails += check_ma("SwiftUI.UnitCurve", ma_UnitCurve);
    fails += check_ma("SwiftUI.Glass", ma_Glass);
    fails += check_ma("SwiftUI.KeyPress.Phases", ma_KeyPressPhases);
    fails += check_ma("SwiftUI.TabSearchActivation", ma_TabSearchActivation);
    fails += check_ma("SwiftUI.DefaultGlassEffectShape", ma_DefaultGlassEffectShape);
    fails += check_ma("Accessibility.Announcement", ma_Announcement);
    fails += check_ma("Accessibility.ScreenChanged", ma_ScreenChanged);
    fails += check_ma("Accessibility.HeadingLevel", ma_HeadingLevel);
    fails += check_ma("AppKit.AppKitAttributes", ma_AppKitAttributes);
    fails += check_ma("WidgetKit.WidgetRenderingMode", ma_WidgetRenderingMode);
    fails += check_ma("WidgetKit.TimelineReloadPolicy", ma_TimelineReloadPolicy);

    if (!cg_black() || !cg_white() || !cg_clear()) {
        fprintf(stderr, "FAIL CGColor constants\n");
        fails++;
    } else {
        printf("OPENMAC_SWIFT_REAL_CGCOLOR PASS\n");
    }

    if (fails == 0) printf("OPENMAC_SWIFT_REAL_FIXTURE ALL PASS\n");
    return fails ? 1 : 0;
}
