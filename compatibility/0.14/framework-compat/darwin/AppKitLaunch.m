/* AppKit launch bridge: NSHostingView / NSHostingController plus a Cocoa smoke path.
 * Does not modify AppKitRuntimeFixes.m. Native PureDarwin AppKit supplies NSWindow/NSView.
 */
#import <AppKit/AppKit.h>
#import <AppKit/NSStringDrawing.h>
#include "omw_compat.h"

@interface NSHostingView : NSView {
    omw_swiftui_host *_host;
}
- (instancetype)initWithFrame:(NSRect)frame rootText:(NSString *)text;
- (omw_swiftui_host *)omwHost;
@end

@implementation NSHostingView
- (instancetype)initWithFrame:(NSRect)frame rootText:(NSString *)text {
    self = [super initWithFrame:frame];
    if (self) {
        _host = omw_swiftui_host_create(frame.size.width > 0 ? frame.size.width : 320,
                                        frame.size.height > 0 ? frame.size.height : 200);
        omw_view *stack = omw_view_stack(OMW_VIEW_VSTACK, 6);
        omw_view_add_child(stack, omw_view_text(text.UTF8String ?: "SwiftUI", 13));
        omw_swiftui_host_set_root(_host, stack);
        omw_swiftui_host_render(_host);
    }
    return self;
}
- (void)dealloc {
    omw_swiftui_host_destroy(_host);
}
- (omw_swiftui_host *)omwHost { return _host; }
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    omw_swiftui_host_render(_host);
    [[NSColor whiteColor] set];
    NSRectFill(self.bounds);
    [[NSColor blackColor] set];
    [@"SwiftUI" drawAtPoint:NSMakePoint(8, 8) withAttributes:nil];
}
@end

@interface NSHostingController : NSViewController {
    NSHostingView *_hosting;
}
- (instancetype)initWithRootText:(NSString *)text;
@end

@implementation NSHostingController
- (instancetype)initWithRootText:(NSString *)text {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _hosting = [[NSHostingView alloc] initWithFrame:NSMakeRect(0, 0, 320, 200) rootText:text];
        [self setView:_hosting];
    }
    return self;
}
@end

int omw_appkit_launch_smoke(void) {
    NSApplication *app = [NSApplication sharedApplication];
    [app setActivationPolicy:NSApplicationActivationPolicyRegular];
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(720, 160, 380, 220)
                                                   styleMask:(NSWindowStyleMaskTitled |
                                                              NSWindowStyleMaskClosable |
                                                              NSWindowStyleMaskResizable)
                                                     backing:NSBackingStoreBuffered
                                                       defer:NO];
    [window setTitle:@"OpenMac Cocoa"];
    NSHostingView *host = [[NSHostingView alloc] initWithFrame:NSMakeRect(0, 0, 360, 220)
                                                     rootText:@"Hello Mac apps"];
    [window setContentView:host];
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    return window != nil && host != nil ? 0 : 1;
}
