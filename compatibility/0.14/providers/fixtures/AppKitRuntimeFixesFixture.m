/* Native Darwin fixture for OpenMac AppKitRuntimeFixes.
 * Compile against the PureDarwin SDK and run inside the PureDarwin VM.
 * Does not load Microsoft Word or any proprietary application binary.
 */
#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static int gFails = 0;

static void expect(int cond, const char *msg) {
    if (cond) {
        fprintf(stderr, "PASS %s\n", msg);
    } else {
        fprintf(stderr, "FAIL %s\n", msg);
        gFails++;
    }
}

int main(int argc, const char **argv) {
    (void)argc; (void)argv;
    @autoreleasepool {
        [NSApplication sharedApplication];

        NSCell *cell = [[NSCell alloc] initTextCell:@"Ribbon"];
        NSSize cs = [cell cellSize];
        fprintf(stderr, "NSCell cellSize = %.1f x %.1f\n", cs.width, cs.height);
        expect(isfinite(cs.width) && isfinite(cs.height), "cellSize finite");
        expect(cs.width < 9000.0 && cs.height < 9000.0, "cellSize not 10000 sentinel");
        expect(cs.width > 8.0 && cs.height > 8.0, "cellSize measured content");

        NSRect huge = NSMakeRect(0, 0, 10000, 10000);
        NSSize cfb = [cell cellSizeForBounds:huge];
        fprintf(stderr, "NSCell cellSizeForBounds(10000) = %.1f x %.1f\n", cfb.width, cfb.height);
        expect(cfb.width < 9000.0 && cfb.height < 9000.0, "cellSizeForBounds clamps sentinel bounds");

        NSSplitView *split = [[NSSplitView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
        [split setVertical:YES];
        NSView *left = [[NSView alloc] initWithFrame:NSZeroRect];
        NSView *right = [[NSView alloc] initWithFrame:NSZeroRect];
        [split addSubview:left];
        [split addSubview:right];
        [split adjustSubviews];
        NSRect lf = [left frame];
        NSRect rf = [right frame];
        fprintf(stderr, "split left=%.1fx%.1f right=%.1fx%.1f\n", lf.size.width, lf.size.height, rf.size.width, rf.size.height);
        expect(isfinite(lf.size.width) && isfinite(lf.size.height), "left pane finite");
        expect(isfinite(rf.size.width) && isfinite(rf.size.height), "right pane finite");
        expect(lf.size.width > 2.0 && rf.size.width > 2.0, "split panes expanded from 0");
        expect(lf.size.height > 2.0 && rf.size.height > 2.0, "split panes have height");

        NSWindow *win = [[NSWindow alloc] initWithContentRect:NSMakeRect(80, 80, 1120, 720)
                                                    styleMask:(NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask)
                                                      backing:NSBackingStoreBuffered
                                                        defer:NO];
        [win setTitle:@"openmac-appkit-fixture"];
        NSView *content = [win contentView];
        [content addSubview:split];
        [split setFrame:[content bounds]];
        [win makeKeyAndOrderFront:nil];
        [win display];
        expect([win isVisible], "window visible");
        expect([win backingType] == NSBackingStoreBuffered, "buffered backing store");
        NSRect wf = [win frame];
        expect(wf.size.width >= 1120.0 - 1.0 && wf.size.height >= 720.0 - 1.0, "window keeps 1120x720 content");

        Class layerCls = NSClassFromString(@"CALayer");
        expect(layerCls != Nil, "CALayer class present");
        if (layerCls) {
            id layer = [[layerCls alloc] init];
            expect([layer respondsToSelector:@selector(renderInContext:)], "CALayer renderInContext:");
            expect([layer respondsToSelector:@selector(convertPoint:fromLayer:)], "CALayer convertPoint:fromLayer:");
        }

        fprintf(stderr, "OPENMAC_APPKIT_FIXTURE_%s fails=%d\n", gFails ? "FAIL" : "OK", gFails);
        /* Keep the window up briefly so a VM screenshot can capture it. */
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:8.0]];
        return gFails ? 1 : 0;
    }
}
