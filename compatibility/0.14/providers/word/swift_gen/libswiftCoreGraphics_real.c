#include <CoreGraphics/CoreGraphics.h>
CGColorRef omw_cgcolor_black(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5blackABvgZ");
CGColorRef omw_cgcolor_clear(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5clearABvgZ");
CGColorRef omw_cgcolor_white(void) __asm__("_$sSo10CGColorRefa12CoreGraphicsE5whiteABvgZ");

CGColorRef omw_cgcolor_black(void) { return CGColorGetConstantColor(kCGColorBlack); }
CGColorRef omw_cgcolor_clear(void) { return CGColorGetConstantColor(kCGColorClear); }
CGColorRef omw_cgcolor_white(void) { return CGColorGetConstantColor(kCGColorWhite); }
