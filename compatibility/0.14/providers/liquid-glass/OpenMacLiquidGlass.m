/* OpenMacLiquidGlass.m - Liquid Glass chrome for the real OpenMacOS desktop.
 *
 * AppKit windows, including Terminal and third-party AppKit apps, draw their
 * title bars with NSThemeFrame. The Dock draws its bar with DockBarView.
 * This library redraws those surfaces as Liquid Glass: a translucent fill,
 * a light rim, and the existing title and traffic lights kept readable.
 */
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <stdio.h>

static IMP gThemeDraw;
static IMP gDockDraw;

static CGFloat om_title_height(NSView *frame)
{
    NSWindow *window = [frame window];
    if (window == nil)
        return 30;
    NSRect frameRect = [window frame];
    NSRect content = [window contentRectForFrameRect:frameRect];
    CGFloat height = NSHeight(frameRect) - NSHeight(content);
    return height > 8 ? height : 30;
}

static void om_draw_glass_titlebar(NSView *frame)
{
    NSWindow *window = [frame window];
    NSRect bounds = [frame bounds];
    CGFloat titleH = om_title_height(frame);
    NSRect titleBar = NSMakeRect(0, NSMaxY(bounds) - titleH, NSWidth(bounds), titleH);
    BOOL dark = [[[frame effectiveAppearance] name] isEqualToString:NSAppearanceNameDarkAqua];
    BOOL key = window != nil && [window isKeyWindow];

    [window setOpaque:NO];

    [[NSColor clearColor] set];
    NSRectFillUsingOperation(titleBar, NSCompositingOperationCopy);

    CGFloat white = dark ? 0.18 : 0.98;
    CGFloat alpha = key ? 0.42 : 0.30;
    [[NSColor colorWithCalibratedWhite:white alpha:alpha] set];
    NSRectFillUsingOperation(titleBar, NSCompositingOperationSourceOver);

    [[NSColor colorWithCalibratedWhite:1 alpha:dark ? 0.22 : 0.72] set];
    NSBezierPath *rim = [NSBezierPath bezierPath];
    [rim moveToPoint:NSMakePoint(NSMinX(titleBar) + 1, NSMaxY(titleBar) - 1)];
    [rim lineToPoint:NSMakePoint(NSMaxX(titleBar) - 1, NSMaxY(titleBar) - 1)];
    [rim setLineWidth:1];
    [rim stroke];

    [[NSColor colorWithCalibratedWhite:1 alpha:0.28] set];
    NSRectFill(NSMakeRect(NSMinX(titleBar), NSMinY(titleBar), NSWidth(titleBar), 1));

    NSUInteger mask = window ? [window styleMask] : 0;
    CGFloat diameter = 12;
    CGFloat spacing = 8;
    CGFloat inset = 12;
    CGFloat y = NSMidY(titleBar) - diameter / 2;
    NSColor *lights[3] = {
        [NSColor colorWithCalibratedRed:1.00 green:0.38 blue:0.35 alpha:1],
        [NSColor colorWithCalibratedRed:1.00 green:0.76 blue:0.24 alpha:1],
        [NSColor colorWithCalibratedRed:0.30 green:0.80 blue:0.38 alpha:1],
    };
    NSUInteger needed[3] = { NSWindowStyleMaskClosable, NSWindowStyleMaskMiniaturizable, NSWindowStyleMaskResizable };
    for (int i = 0; i < 3; i++) {
        if ((mask & needed[i]) == 0)
            continue;
        NSRect dot = NSMakeRect(inset + i * (diameter + spacing), y, diameter, diameter);
        [lights[i] set];
        [[NSBezierPath bezierPathWithOvalInRect:dot] fill];
    }

    NSString *title = window ? [window title] : nil;
    if (title.length > 0 && [window titleVisibility] != NSWindowTitleHidden) {
        NSColor *text = dark ? [NSColor colorWithCalibratedWhite:0.95 alpha:1]
                             : [NSColor colorWithCalibratedWhite:0.12 alpha:key ? 1 : 0.55];
        NSDictionary *attrs = @{
            NSFontAttributeName: [NSFont boldSystemFontOfSize:13],
            NSForegroundColorAttributeName: text,
        };
        NSSize size = [title sizeWithAttributes:attrs];
        NSPoint point = NSMakePoint(NSMidX(titleBar) - size.width / 2, NSMidY(titleBar) - size.height / 2);
        [title drawAtPoint:point withAttributes:attrs];
    }
}

static void om_theme_draw(id self, SEL _cmd, NSRect dirty)
{
    ((void (*)(id, SEL, NSRect))gThemeDraw)(self, _cmd, dirty);
    om_draw_glass_titlebar((NSView *)self);
}

static void om_dock_draw(id self, SEL _cmd, NSRect dirty)
{
    NSView *view = (NSView *)self;
    NSRect bounds = [view bounds];
    [[NSColor clearColor] set];
    NSRectFillUsingOperation(bounds, NSCompositingOperationCopy);

    NSBezierPath *shape = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds, 0.5, 0.5) xRadius:22 yRadius:22];
    [[NSColor colorWithCalibratedWhite:1 alpha:0.34] set];
    [shape fill];
    [[NSColor colorWithCalibratedWhite:1 alpha:0.70] set];
    [shape setLineWidth:1];
    [shape stroke];

    ((void (*)(id, SEL, NSRect))gDockDraw)(self, _cmd, dirty);
}

static void om_swizzle(Class cls, SEL sel, IMP replacement, IMP *original)
{
    if (cls == Nil)
        return;
    Method method = class_getInstanceMethod(cls, sel);
    if (method == NULL)
        return;
    *original = method_getImplementation(method);
    method_setImplementation(method, replacement);
}

static void om_swizzle_dock(void)
{
    if (gDockDraw != NULL)
        return;
    om_swizzle(objc_getClass("DockBarView"), @selector(drawRect:), (IMP)om_dock_draw, &gDockDraw);
}

@interface OpenMacLiquidGlassLoader : NSObject
@end

@implementation OpenMacLiquidGlassLoader
+ (void)load
{
    dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY);
    om_swizzle(objc_getClass("NSThemeFrame"), @selector(drawRect:), (IMP)om_theme_draw, &gThemeDraw);
    om_swizzle_dock();
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applicationDidFinishLaunching:)
                                                 name:NSApplicationDidFinishLaunchingNotification
                                               object:nil];
    fprintf(stderr, "OpenMacLiquidGlass theme=%p dock=%p\n", gThemeDraw, gDockDraw);
}

+ (void)applicationDidFinishLaunching:(NSNotification *)note
{
    (void)note;
    om_swizzle_dock();
    for (NSWindow *window in [NSApp windows])
        [[window contentView] setNeedsDisplay:YES];
}
@end
