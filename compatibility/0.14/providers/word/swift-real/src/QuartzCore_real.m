#import <Foundation/NSValue.h>
#include <CoreGraphics/CoreGraphics.h>

typedef struct {
    CGFloat m11, m12, m13, m14;
    CGFloat m21, m22, m23, m24;
    CGFloat m31, m32, m33, m34;
    CGFloat m41, m42, m43, m44;
} OMW_CATransform3D;

NSValue *omw_catransform3d_bridge_impl(const OMW_CATransform3D *t)
{
    if (!t) return nil;
    return [NSValue valueWithBytes:t objCType:@encode(OMW_CATransform3D)];
}

/* Swift x86_64 method ABI for indirect-self large struct: self ptr is in r13 */
__asm__(
".section __TEXT,__text,regular,pure_instructions\n"
".globl _$sSo13CATransform3DV10QuartzCoreE19_bridgeToObjectiveCSo7NSValueCyF\n"
".p2align 4, 0x90\n"
"_$sSo13CATransform3DV10QuartzCoreE19_bridgeToObjectiveCSo7NSValueCyF:\n"
"    movq %r13, %rdi\n"
"    jmp _omw_catransform3d_bridge_impl\n"
);
