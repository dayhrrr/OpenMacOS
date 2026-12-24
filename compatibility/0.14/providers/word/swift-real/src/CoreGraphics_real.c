#include <CoreGraphics/CoreGraphics.h>
#include <stdint.h>

CGColorRef omw_cgcolor_black(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5blackABvgZ");
CGColorRef omw_cgcolor_clear(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ");
CGColorRef omw_cgcolor_white(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5whiteABvgZ");
CGColorRef omw_cgcolor_black(void) { return CGColorGetConstantColor(kCGColorBlack); }
CGColorRef omw_cgcolor_clear(void) { return CGColorGetConstantColor(kCGColorClear); }
CGColorRef omw_cgcolor_white(void) { return CGColorGetConstantColor(kCGColorWhite); }

/* Swift x86_64 method ABI: self (CGContextRef) in r13, CGPoint (x,y) in xmm0,xmm1 */
void omw_cgctx_move_impl(CGContextRef ctx, CGFloat x, CGFloat y) {
    if (ctx) CGContextMoveToPoint(ctx, x, y);
}
void omw_cgctx_addline_impl(CGContextRef ctx, CGFloat x, CGFloat y) {
    if (ctx) CGContextAddLineToPoint(ctx, x, y);
}
void omw_cgctx_setlinedash_impl(CGContextRef ctx, CGFloat phase, const void *swiftArray) {
    (void)swiftArray;
    if (ctx) CGContextSetLineDash(ctx, phase, NULL, 0);
}

__asm__(
".section __TEXT,__text,regular,pure_instructions\n"
".globl _$sSo12CGContextRefa12CoreGraphicsE4move2toySo7CGPointV_tF\n"
".p2align 4, 0x90\n"
"_$sSo12CGContextRefa12CoreGraphicsE4move2toySo7CGPointV_tF:\n"
"    movq %r13, %rdi\n"
"    jmp _omw_cgctx_move_impl\n"
".globl _$sSo12CGContextRefa12CoreGraphicsE7addLine2toySo7CGPointV_tF\n"
".p2align 4, 0x90\n"
"_$sSo12CGContextRefa12CoreGraphicsE7addLine2toySo7CGPointV_tF:\n"
"    movq %r13, %rdi\n"
"    jmp _omw_cgctx_addline_impl\n"
".globl _$sSo12CGContextRefa12CoreGraphicsE11setLineDash5phase7lengthsyAC7CGFloatV_SayAHGtF\n"
".p2align 4, 0x90\n"
"_$sSo12CGContextRefa12CoreGraphicsE11setLineDash5phase7lengthsyAC7CGFloatV_SayAHGtF:\n"
"    movq %rdi, %rsi\n"
"    movq %r13, %rdi\n"
"    jmp _omw_cgctx_setlinedash_impl\n"
);
