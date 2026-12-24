#include <CoreGraphics/CoreGraphics.h>
#include <stddef.h>

CGColorSpaceRef CGColorSpaceCreateIndexed(CGColorSpaceRef baseSpace, size_t lastIndex, const unsigned char *colorTable)
{
    (void)lastIndex;
    (void)colorTable;
    if (baseSpace) return CGColorSpaceRetain(baseSpace);
    return CGColorSpaceCreateDeviceRGB();
}

CGContextRef CGDisplayGetDrawingContext(uint32_t display)
{
    (void)display;
    return NULL;
}

CGPathRef CGPathCreateCopyByDashingPath(CGPathRef path, const CGAffineTransform *transform,
                                        CGFloat phase, const CGFloat *lengths, size_t count)
{
    (void)transform; (void)phase; (void)lengths; (void)count;
    return path ? CGPathCreateCopy(path) : NULL;
}

CGPathRef CGPathCreateCopyByStrokingPath(CGPathRef path, const CGAffineTransform *transform,
                                         CGFloat lineWidth, CGLineCap lineCap,
                                         CGLineJoin lineJoin, CGFloat miterLimit)
{
    (void)transform; (void)lineWidth; (void)lineCap; (void)lineJoin; (void)miterLimit;
    return path ? CGPathCreateCopy(path) : NULL;
}
