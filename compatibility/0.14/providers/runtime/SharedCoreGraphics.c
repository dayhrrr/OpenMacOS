#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <stddef.h>
#include <stdint.h>

CGColorSpaceRef CGColorSpaceCreateIndexed(CGColorSpaceRef baseSpace, size_t lastIndex, const unsigned char *colorTable) {
    (void)lastIndex;
    (void)colorTable;
    if (baseSpace) {
        return CGColorSpaceRetain(baseSpace);
    }
    return CGColorSpaceCreateDeviceRGB();
}

CGPathRef CGPathCreateCopyByDashingPath(
    CGPathRef path,
    const CGAffineTransform *transform,
    CGFloat phase,
    const CGFloat *lengths,
    size_t count
) {
    (void)transform;
    (void)phase;
    (void)lengths;
    (void)count;
    if (!path) return NULL;
    return CGPathCreateCopy(path);
}

CGPathRef CGPathCreateCopyByStrokingPath(
    CGPathRef path,
    const CGAffineTransform *transform,
    CGFloat lineWidth,
    CGLineCap lineCap,
    CGLineJoin lineJoin,
    CGFloat miterLimit
) {
    (void)transform;
    (void)lineWidth;
    (void)lineCap;
    (void)lineJoin;
    (void)miterLimit;
    if (!path) return NULL;
    return CGPathCreateCopy(path);
}
