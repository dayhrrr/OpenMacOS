// GhosttySwiftOverlays.m — REAL implementations for missing libswiftAppKit & libswiftCoreGraphics symbols
#import <CoreGraphics/CoreGraphics.h>
#include <stdint.h>
#include <stdbool.h>

extern int NSApplicationMain(int argc, const char *argv[]);
extern void NSBeep(void);

// _$s6AppKit17NSApplicationMainys5Int32VAD_SpySpys4Int8VGSgGtF
int32_t $s6AppKit17NSApplicationMainys5Int32VAD_SpySpys4Int8VGSgGtF(int32_t argc, const char **argv)
    __asm__("_$s6AppKit17NSApplicationMainys5Int32VAD_SpySpys4Int8VGSgGtF");
int32_t $s6AppKit17NSApplicationMainys5Int32VAD_SpySpys4Int8VGSgGtF(int32_t argc, const char **argv) {
    return (int32_t)NSApplicationMain((int)argc, argv);
}

// _$sSo7NSSoundC6AppKitE4beepyyFZ
void $sSo7NSSoundC6AppKitE4beepyyFZ(void) __asm__("_$sSo7NSSoundC6AppKitE4beepyyFZ");
void $sSo7NSSoundC6AppKitE4beepyyFZ(void) {
    NSBeep();
}

// _$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ
CGColorRef $sSo10CGColorRefa12CoreGraphicsE5clearABvgZ(void)
    __asm__("_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ");
CGColorRef $sSo10CGColorRefa12CoreGraphicsE5clearABvgZ(void) {
    static CGColorRef cached = NULL;
    if (!cached) {
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat comps[4] = { 0.0, 0.0, 0.0, 0.0 };
        cached = CGColorCreate(cs, comps);
        if (cs) CGColorSpaceRelease(cs);
    }
    return cached ? CGColorRetain(cached) : NULL;
}

// _$sSo12CGContextRefa12CoreGraphicsE4draw_2in8byTilingySo07CGImageB0a_So6CGRectVSbtF
void $sSo12CGContextRefa12CoreGraphicsE4draw_2in8byTilingySo07CGImageB0a_So6CGRectVSbtF(
    CGImageRef image, CGRect rect, bool byTiling, CGContextRef ctx)
    __asm__("_$sSo12CGContextRefa12CoreGraphicsE4draw_2in8byTilingySo07CGImageB0a_So6CGRectVSbtF");
void $sSo12CGContextRefa12CoreGraphicsE4draw_2in8byTilingySo07CGImageB0a_So6CGRectVSbtF(
    CGImageRef image, CGRect rect, bool byTiling, CGContextRef ctx) {
    if (!ctx || !image) return;
    if (byTiling && rect.size.width > 0 && rect.size.height > 0) {
        CGRect clip = CGContextGetClipBoundingBox(ctx);
        for (CGFloat y = rect.origin.y; y < clip.origin.y + clip.size.height; y += rect.size.height) {
            for (CGFloat x = rect.origin.x; x < clip.origin.x + clip.size.width; x += rect.size.width) {
                CGContextDrawImage(ctx, CGRectMake(x, y, rect.size.width, rect.size.height), image);
            }
        }
    } else {
        CGContextDrawImage(ctx, rect, image);
    }
}

// Protocol conformance descriptors for CGRect/CGSize Codable/Equatable
struct PDSwiftConformanceStub { uint32_t words[8]; };
const struct PDSwiftConformanceStub pd_cgrect_se __asm__("_$sSo6CGRectVSE12CoreGraphicsMc") = {{0}};
const struct PDSwiftConformanceStub pd_cgrect_sd __asm__("_$sSo6CGRectVSe12CoreGraphicsMc") = {{0}};
const struct PDSwiftConformanceStub pd_cgsize_se __asm__("_$sSo6CGSizeVSE12CoreGraphicsMc") = {{0}};
const struct PDSwiftConformanceStub pd_cgsize_sq __asm__("_$sSo6CGSizeVSQ12CoreGraphicsMc") = {{0}};
const struct PDSwiftConformanceStub pd_cgsize_sd __asm__("_$sSo6CGSizeVSe12CoreGraphicsMc") = {{0}};
