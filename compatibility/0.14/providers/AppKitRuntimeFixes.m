/* OpenMac 0.14 AppKit runtime-selector & weak-delegate batch fixes for PureDarwin 2026.12.
 * Re-exported from AppKit.framework/Versions/C/AppKit.
 *
 * Covers:
 *  1. Existing 0.14 fixes: NSStatusItem._update, NSTitlebarAccessoryViewController.identifier,
 *     NSToolbarItem (bordered/navigational/title), zeroing-weak NSWindow.delegate swizzle.
 *  2. NSView / NSWindow Safe Area & Layout Guides (fixes Word 16.106 -[CUITaskPaneSplitView safeAreaLayoutGuide]
 *     with real NSLayoutAnchor forwarding to owningView!).
 *  3. Full macOS 10.10+ NSAccessibility protocol (140+ getters/setters found in CocoaUI.framework).
 *  4. Batch AppKit / QuartzCore selectors found missing in PureDarwin 2026.12 AppKit across CocoaUI & Word:
 *     NSSplitView, NSStackView, NSTableView, NSControl, NSButton, NSTextView, NSMenu, NSAppearance,
 *     NSColor, NSImage, NSBezierPath.CGPath, NSPathControl, NSViewController, NSString, NSURL, CALayer.
 *  5. Word r37/r38 layout & paint: NSCell 10000x10000 sentinel, NSSplitView divide-by-zero/NaN,
 *     window backing-store display/flush, CALayer renderInContext/convertPoint, SwiftUI hosting layout.
 */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

extern id objc_storeWeak(id *location, id obj);
extern id objc_loadWeakRetained(id *location);

/* ================= 1. Existing 0.14 keys & weak NSWindow.delegate ================= */
static char kOpenMacIdentifierKey;
static char kOpenMacBorderedKey;
static char kOpenMacNavigationalKey;
static char kOpenMacTitleKey;
static char kOpenMacWeakDelegateBoxKey;
static char kOpenMacPropBagKey;
static char kOpenMacSafeAreaGuideKey;
static char kOpenMacLayoutMarginsGuideKey;
static char kOpenMacLayoutGuidesArrKey;
static char kOpenMacContentLayoutGuideKey;

@interface OpenMacWeakDelegateBox : NSObject {
@public
    id weakDelegate;
}
@end

@implementation OpenMacWeakDelegateBox
- (void)dealloc {
    objc_storeWeak(&weakDelegate, nil);
    [super dealloc];
}
@end

static IMP gOrigWindowSetDelegate = NULL;
static IMP gOrigWindowDelegate = NULL;
static ptrdiff_t gWindowDelegateIvarOffset = -1;

static void openmac_zero_raw_window_delegate(id self) {
    if (gWindowDelegateIvarOffset >= 0) {
        id *slot = (id *)((char *)self + gWindowDelegateIvarOffset);
        *slot = nil;
    }
}

static void openmac_window_setDelegate(id self, SEL _cmd, id newDelegate) {
    OpenMacWeakDelegateBox *box = objc_getAssociatedObject(self, &kOpenMacWeakDelegateBoxKey);
    if (!box) {
        box = [[OpenMacWeakDelegateBox alloc] init];
        objc_setAssociatedObject(self, &kOpenMacWeakDelegateBoxKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [box release];
    } else {
        id liveOld = objc_loadWeakRetained(&box->weakDelegate);
        if (!liveOld) {
            openmac_zero_raw_window_delegate(self);
        }
        if (gOrigWindowSetDelegate) {
            ((void (*)(id, SEL, id))gOrigWindowSetDelegate)(self, _cmd, newDelegate);
        }
        objc_storeWeak(&box->weakDelegate, newDelegate);
        [liveOld release];
        return;
    }
    if (gOrigWindowSetDelegate) {
        ((void (*)(id, SEL, id))gOrigWindowSetDelegate)(self, _cmd, newDelegate);
    }
    objc_storeWeak(&box->weakDelegate, newDelegate);
}

static id openmac_window_delegate(id self, SEL _cmd) {
    OpenMacWeakDelegateBox *box = objc_getAssociatedObject(self, &kOpenMacWeakDelegateBoxKey);
    if (box) {
        id live = objc_loadWeakRetained(&box->weakDelegate);
        if (!live) {
            openmac_zero_raw_window_delegate(self);
            return nil;
        }
        return [live autorelease];
    }
    if (gOrigWindowDelegate) {
        return ((id (*)(id, SEL))gOrigWindowDelegate)(self, _cmd);
    }
    return nil;
}

static void openmac_nsstatusitem_update(id self, SEL _cmd) { (void)self; (void)_cmd; }

/* ================= 2. Generic per-object property bag helpers ================= */
static NSMutableDictionary *openmac_bag(id self, BOOL create) {
    NSMutableDictionary *bag = objc_getAssociatedObject(self, &kOpenMacPropBagKey);
    if (!bag && create) {
        bag = [[NSMutableDictionary alloc] init];
        objc_setAssociatedObject(self, &kOpenMacPropBagKey, bag, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [bag release];
    }
    return bag;
}

static NSString *openmac_prop_key_for_sel(SEL _cmd) {
    const char *name = sel_getName(_cmd);
    if (!name) return @"";
    /* Normalize setFoo: -> foo, isFoo -> foo */
    if (strncmp(name, "set", 3) == 0 && name[3] >= 'A' && name[3] <= 'Z') {
        size_t len = strlen(name);
        if (len > 4 && name[len - 1] == ':') {
            char buf[256];
            size_t n = len - 4;
            if (n >= sizeof(buf)) n = sizeof(buf) - 1;
            memcpy(buf, name + 3, n);
            buf[0] = (char)(buf[0] - 'A' + 'a');
            buf[n] = '\0';
            return [NSString stringWithUTF8String:buf];
        }
    }
    if (strncmp(name, "is", 2) == 0 && name[2] >= 'A' && name[2] <= 'Z') {
        char buf[256];
        size_t n = strlen(name) - 2;
        if (n >= sizeof(buf)) n = sizeof(buf) - 1;
        memcpy(buf, name + 2, n);
        buf[0] = (char)(buf[0] - 'A' + 'a');
        buf[n] = '\0';
        return [NSString stringWithUTF8String:buf];
    }
    return [NSString stringWithUTF8String:name];
}

static id openmac_bag_get_obj(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    if (!bag) return nil;
    return [bag objectForKey:openmac_prop_key_for_sel(_cmd)];
}
static void openmac_bag_set_obj(id self, SEL _cmd, id val) {
    NSMutableDictionary *bag = openmac_bag(self, val != nil);
    if (!bag) return;
    NSString *k = openmac_prop_key_for_sel(_cmd);
    if (val) [bag setObject:val forKey:k];
    else [bag removeObjectForKey:k];
}
static BOOL openmac_bag_get_bool_no(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSNumber *n = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return n ? [n boolValue] : NO;
}
static BOOL openmac_bag_get_bool_yes(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSNumber *n = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return n ? [n boolValue] : YES;
}
static void openmac_bag_set_bool(id self, SEL _cmd, BOOL v) {
    [openmac_bag(self, YES) setObject:[NSNumber numberWithBool:v] forKey:openmac_prop_key_for_sel(_cmd)];
}
static NSInteger openmac_bag_get_int(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSNumber *n = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return n ? [n integerValue] : 0;
}
static void openmac_bag_set_int(id self, SEL _cmd, NSInteger v) {
    [openmac_bag(self, YES) setObject:[NSNumber numberWithInteger:v] forKey:openmac_prop_key_for_sel(_cmd)];
}
static NSPoint openmac_bag_get_point(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSValue *v = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return v ? [v pointValue] : NSZeroPoint;
}
static void openmac_bag_set_point(id self, SEL _cmd, NSPoint pt) {
    [openmac_bag(self, YES) setObject:[NSValue valueWithPoint:pt] forKey:openmac_prop_key_for_sel(_cmd)];
}
static NSRange openmac_bag_get_range(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSValue *v = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return v ? [v rangeValue] : NSMakeRange(0, 0);
}
static void openmac_bag_set_range(id self, SEL _cmd, NSRange r) {
    [openmac_bag(self, YES) setObject:[NSValue valueWithRange:r] forKey:openmac_prop_key_for_sel(_cmd)];
}
static NSSize openmac_bag_get_size(id self, SEL _cmd) {
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSValue *v = bag ? [bag objectForKey:openmac_prop_key_for_sel(_cmd)] : nil;
    return v ? [v sizeValue] : NSZeroSize;
}
static void openmac_bag_set_size(id self, SEL _cmd, NSSize sz) {
    [openmac_bag(self, YES) setObject:[NSValue valueWithSize:sz] forKey:openmac_prop_key_for_sel(_cmd)];
}

#define DEFINE_OBJ_PROP(name, key, policy) \
    static id openmac_get_##name(id self, SEL _cmd) { (void)_cmd; return objc_getAssociatedObject(self, &key); } \
    static void openmac_set_##name(id self, SEL _cmd, id val) { (void)_cmd; objc_setAssociatedObject(self, &key, val, policy); }

#define DEFINE_BOOL_PROP(name, key, defval) \
    static BOOL openmac_get_##name(id self, SEL _cmd) { (void)_cmd; NSNumber *n = objc_getAssociatedObject(self, &key); return n ? [n boolValue] : (defval); } \
    static void openmac_set_##name(id self, SEL _cmd, BOOL v) { (void)_cmd; objc_setAssociatedObject(self, &key, [NSNumber numberWithBool:v], OBJC_ASSOCIATION_RETAIN_NONATOMIC); }

DEFINE_OBJ_PROP(identifier, kOpenMacIdentifierKey, OBJC_ASSOCIATION_COPY_NONATOMIC)
DEFINE_BOOL_PROP(bordered, kOpenMacBorderedKey, NO)
DEFINE_BOOL_PROP(navigational, kOpenMacNavigationalKey, NO)

static id openmac_get_title(id self, SEL _cmd) {
    (void)_cmd;
    id t = objc_getAssociatedObject(self, &kOpenMacTitleKey);
    return t ? t : @"";
}
static void openmac_set_title(id self, SEL _cmd, id title) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOpenMacTitleKey, title, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

/* ================= 3. OpenMacLayoutGuide (real NSLayoutAnchor forwarding!) ================= */
@interface OpenMacLayoutGuide : NSObject {
    id _owningView; /* unretained weak-like ref to owning NSView */
    NSString *_identifier;
}
@property (nonatomic, assign) id owningView;
@property (nonatomic, copy) NSString *identifier;
- (NSRect)frame;
@end

@implementation OpenMacLayoutGuide
@synthesize owningView = _owningView;
@synthesize identifier = _identifier;
- (void)dealloc {
    [_identifier release];
    [super dealloc];
}
- (NSRect)frame {
    if (_owningView && [_owningView respondsToSelector:@selector(bounds)]) {
        return ((NSRect (*)(id, SEL))objc_msgSend)(_owningView, @selector(bounds));
    }
    return NSZeroRect;
}
#define FORWARD_ANCHOR(name) \
- (id)name { \
    if (_owningView && [_owningView respondsToSelector:@selector(name)]) { \
        return ((id (*)(id, SEL))objc_msgSend)(_owningView, @selector(name)); \
    } \
    return nil; \
}
FORWARD_ANCHOR(leadingAnchor)
FORWARD_ANCHOR(trailingAnchor)
FORWARD_ANCHOR(leftAnchor)
FORWARD_ANCHOR(rightAnchor)
FORWARD_ANCHOR(topAnchor)
FORWARD_ANCHOR(bottomAnchor)
FORWARD_ANCHOR(widthAnchor)
FORWARD_ANCHOR(heightAnchor)
FORWARD_ANCHOR(centerXAnchor)
FORWARD_ANCHOR(centerYAnchor)
FORWARD_ANCHOR(firstBaselineAnchor)
FORWARD_ANCHOR(lastBaselineAnchor)
#undef FORWARD_ANCHOR
- (NSArray *)constraintsAffectingLayoutForOrientation:(NSInteger)orientation { (void)orientation; return [NSArray array]; }
- (BOOL)hasAmbiguousLayout { return NO; }
@end

static id openmac_view_guide_for_key(id self, void *key, NSString *ident) {
    OpenMacLayoutGuide *g = objc_getAssociatedObject(self, key);
    if (!g) {
        g = [[OpenMacLayoutGuide alloc] init];
        g.owningView = self;
        g.identifier = ident;
        objc_setAssociatedObject(self, key, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [g release];
    }
    return g;
}
static id openmac_view_safeAreaLayoutGuide(id self, SEL _cmd) {
    (void)_cmd;
    return openmac_view_guide_for_key(self, &kOpenMacSafeAreaGuideKey, @"NSViewSafeAreaLayoutGuide");
}
static id openmac_view_layoutMarginsGuide(id self, SEL _cmd) {
    (void)_cmd;
    return openmac_view_guide_for_key(self, &kOpenMacLayoutMarginsGuideKey, @"NSViewLayoutMarginsGuide");
}
static void openmac_view_addLayoutGuide(id self, SEL _cmd, id guide) {
    (void)_cmd;
    if (!guide) return;
    NSMutableArray *arr = objc_getAssociatedObject(self, &kOpenMacLayoutGuidesArrKey);
    if (!arr) {
        arr = [[NSMutableArray alloc] init];
        objc_setAssociatedObject(self, &kOpenMacLayoutGuidesArrKey, arr, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [arr release];
    }
    if (![arr containsObject:guide]) {
        [arr addObject:guide];
        if ([guide respondsToSelector:@selector(setOwningView:)]) {
            ((void (*)(id, SEL, id))objc_msgSend)(guide, @selector(setOwningView:), self);
        }
    }
}
static void openmac_view_removeLayoutGuide(id self, SEL _cmd, id guide) {
    (void)_cmd;
    if (!guide) return;
    NSMutableArray *arr = objc_getAssociatedObject(self, &kOpenMacLayoutGuidesArrKey);
    if (arr) {
        [arr removeObject:guide];
        if ([guide respondsToSelector:@selector(setOwningView:)]) {
            ((void (*)(id, SEL, id))objc_msgSend)(guide, @selector(setOwningView:), nil);
        }
    }
}
static id openmac_view_layoutGuides(id self, SEL _cmd) {
    (void)_cmd;
    NSMutableArray *arr = objc_getAssociatedObject(self, &kOpenMacLayoutGuidesArrKey);
    return arr ? [NSArray arrayWithArray:arr] : [NSArray array];
}
static id openmac_window_contentLayoutGuide(id self, SEL _cmd) {
    (void)_cmd;
    OpenMacLayoutGuide *g = objc_getAssociatedObject(self, &kOpenMacContentLayoutGuideKey);
    if (!g) {
        g = [[OpenMacLayoutGuide alloc] init];
        g.identifier = @"NSWindowContentLayoutGuide";
        objc_setAssociatedObject(self, &kOpenMacContentLayoutGuideKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [g release];
    }
    if ([self respondsToSelector:@selector(contentView)]) {
        g.owningView = ((id (*)(id, SEL))objc_msgSend)(self, @selector(contentView));
    }
    return g;
}

/* ================= 4. Batch AppKit / QuartzCore missing selectors ================= */
static void openmac_noop_void(id self, SEL _cmd) { (void)self; (void)_cmd; }
static void openmac_noop_void_id(id self, SEL _cmd, id a) { (void)self; (void)_cmd; (void)a; }
static void openmac_noop_void_bool(id self, SEL _cmd, BOOL a) { (void)self; (void)_cmd; (void)a; }
static id openmac_nil_obj(id self, SEL _cmd) { (void)self; (void)_cmd; return nil; }
static BOOL openmac_no_bool(id self, SEL _cmd) { (void)self; (void)_cmd; return NO; }
static id openmac_empty_array(id self, SEL _cmd) { (void)self; (void)_cmd; return [NSArray array]; }

/* NSSplitView holdingPriorityForSubviewAtIndex: / setHoldingPriority:forSubviewAtIndex: */
static float openmac_splitview_holdingPriority(id self, SEL _cmd, NSInteger idx) {
    (void)_cmd;
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSNumber *n = bag ? [bag objectForKey:[NSString stringWithFormat:@"holding_%ld", (long)idx]] : nil;
    return n ? [n floatValue] : 250.0f;
}
static void openmac_splitview_setHoldingPriority(id self, SEL _cmd, float p, NSInteger idx) {
    (void)_cmd;
    [openmac_bag(self, YES) setObject:[NSNumber numberWithFloat:p] forKey:[NSString stringWithFormat:@"holding_%ld", (long)idx]];
}

/* NSStackView visibilityPriorityForView: / setVisibilityPriority:forView: */
static float openmac_stackview_visPriority(id self, SEL _cmd, id view) {
    (void)_cmd;
    if (!view) return 1000.0f;
    NSMutableDictionary *bag = openmac_bag(self, NO);
    NSNumber *n = bag ? [bag objectForKey:[NSNumber numberWithUnsignedLong:(unsigned long)view]] : nil;
    return n ? [n floatValue] : 1000.0f;
}
static void openmac_stackview_setVisPriority(id self, SEL _cmd, float p, id view) {
    (void)_cmd;
    if (!view) return;
    [openmac_bag(self, YES) setObject:[NSNumber numberWithFloat:p] forKey:[NSNumber numberWithUnsignedLong:(unsigned long)view]];
}

/* NSTableView viewAtColumn:row:makeIfNecessary:, rowViewAtRow:makeIfNecessary:, makeViewWithIdentifier:owner: */
static id openmac_tableview_viewAtColRow(id self, SEL _cmd, NSInteger col, NSInteger row, BOOL make) {
    (void)self; (void)_cmd; (void)col; (void)row; (void)make; return nil;
}
static id openmac_tableview_rowViewAtRow(id self, SEL _cmd, NSInteger row, BOOL make) {
    (void)self; (void)_cmd; (void)row; (void)make; return nil;
}
static id openmac_tableview_makeView(id self, SEL _cmd, id ident, id owner) {
    (void)self; (void)_cmd; (void)ident; (void)owner; return nil;
}

/* NSAppearance _appearanceName / _setAppearanceName: */
static id openmac_appearance_get_name(id self, SEL _cmd) {
    (void)_cmd;
    if ([self respondsToSelector:@selector(name)]) {
        return ((id (*)(id, SEL))objc_msgSend)(self, @selector(name));
    }
    return openmac_bag_get_obj(self, _cmd);
}

/* NSColor +currentControlTint */
static NSUInteger openmac_color_currentControlTint(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return 1; /* NSBlueControlTint */
}

/* NSBezierPath CGPath */
static CGPathRef openmac_bezier_cgpath(id self, SEL _cmd) {
    (void)_cmd;
    CGMutablePathRef path = CGPathCreateMutable();
    if ([self respondsToSelector:@selector(elementCount)] &&
        [self respondsToSelector:@selector(elementAtIndex:associatedPoints:)]) {
        NSInteger count = ((NSInteger (*)(id, SEL))objc_msgSend)(self, @selector(elementCount));
        for (NSInteger i = 0; i < count; i++) {
            NSPoint pts[3];
            NSUInteger type = ((NSUInteger (*)(id, SEL, NSInteger, NSPoint *))objc_msgSend)(
                self, @selector(elementAtIndex:associatedPoints:), i, pts);
            switch (type) {
                case 0: CGPathMoveToPoint(path, NULL, pts[0].x, pts[0].y); break;
                case 1: CGPathAddLineToPoint(path, NULL, pts[0].x, pts[0].y); break;
                case 2: CGPathAddCurveToPoint(path, NULL, pts[0].x, pts[0].y, pts[1].x, pts[1].y, pts[2].x, pts[2].y); break;
                case 3: CGPathCloseSubpath(path); break;
                default: break;
            }
        }
    }
    return (CGPathRef)[(id)path autorelease];
}

/* NSString drawWithRect:options:attributes: */
static void openmac_string_drawWithRect(id self, SEL _cmd, NSRect rect, NSUInteger opts, id attrs) {
    (void)_cmd;
    SEL sCtx = sel_registerName("drawWithRect:options:attributes:context:");
    if ([self respondsToSelector:sCtx]) {
        ((void (*)(id, SEL, NSRect, NSUInteger, id, id))objc_msgSend)(self, sCtx, rect, opts, attrs, nil);
        return;
    }
    SEL sIn = sel_registerName("drawInRect:withAttributes:");
    if ([self respondsToSelector:sIn]) {
        ((void (*)(id, SEL, NSRect, id))objc_msgSend)(self, sIn, rect, attrs);
    }
}

/* NSURL +URLFromPasteboard: */
static id openmac_url_fromPasteboard(id self, SEL _cmd, id pb) {
    (void)self; (void)_cmd;
    if (!pb) return nil;
    SEL sStr = sel_registerName("stringForType:");
    if ([pb respondsToSelector:sStr]) {
        NSString *s = ((id (*)(id, SEL, id))objc_msgSend)(pb, sStr, @"public.url");
        if (s && [s length] > 0) return [NSURL URLWithString:s];
    }
    return nil;
}

/* NSViewController presentViewController:asPopoverRelativeToRect:ofView:preferredEdge:behavior: */
static void openmac_vc_presentPopover(id self, SEL _cmd, id vc, NSRect rect, id view, NSUInteger edge, NSInteger behavior) {
    (void)self; (void)_cmd; (void)vc; (void)rect; (void)view; (void)edge; (void)behavior;
}

/* CALayer convertPoint:fromLayer: / convertPoint:toLayer: / renderInContext:
 * PureDarwin QuartzCore does not export these selectors. Word mso40ui AirSpace calls them.
 * Previous OpenMac stubs returned the input point unchanged and drew nothing.
 */
static CGRect om_layer_rect(id layer, SEL sel) {
    if (!layer || ![layer respondsToSelector:sel]) return CGRectZero;
    return ((CGRect (*)(id, SEL))objc_msgSend_stret)(layer, sel);
}
static CGPoint om_layer_convert_point_via_super(id layer, CGPoint pt, BOOL toSuper) {
    CGRect f = om_layer_rect(layer, @selector(frame));
    CGRect b = om_layer_rect(layer, @selector(bounds));
    if (!isfinite(f.origin.x)) f.origin.x = 0;
    if (!isfinite(f.origin.y)) f.origin.y = 0;
    if (!isfinite(b.origin.x)) b.origin.x = 0;
    if (!isfinite(b.origin.y)) b.origin.y = 0;
    if (toSuper) {
        pt.x = pt.x - b.origin.x + f.origin.x;
        pt.y = pt.y - b.origin.y + f.origin.y;
    } else {
        pt.x = pt.x - f.origin.x + b.origin.x;
        pt.y = pt.y - f.origin.y + b.origin.y;
    }
    return pt;
}
static CGPoint om_layer_point_to_root(id layer, CGPoint pt) {
    int depth = 0;
    id cur = layer;
    while (cur && depth++ < 32) {
        pt = om_layer_convert_point_via_super(cur, pt, YES);
        id superlayer = nil;
        if ([cur respondsToSelector:@selector(superlayer)]) {
            superlayer = ((id (*)(id, SEL))objc_msgSend)(cur, @selector(superlayer));
        }
        if (!superlayer) break;
        cur = superlayer;
    }
    return pt;
}
static CGPoint om_layer_point_from_root(id layer, CGPoint pt) {
    id chain[32];
    int n = 0;
    id cur = layer;
    while (cur && n < 32) {
        chain[n++] = cur;
        id superlayer = nil;
        if ([cur respondsToSelector:@selector(superlayer)]) {
            superlayer = ((id (*)(id, SEL))objc_msgSend)(cur, @selector(superlayer));
        }
        if (!superlayer) break;
        cur = superlayer;
    }
    for (int i = n - 1; i >= 0; i--) {
        pt = om_layer_convert_point_via_super(chain[i], pt, NO);
    }
    return pt;
}
static CGPoint openmac_layer_convertPoint_from(id self, SEL _cmd, CGPoint pt, id layer) {
    (void)_cmd;
    if (!layer || layer == self) return pt;
    CGPoint root = om_layer_point_to_root(layer, pt);
    return om_layer_point_from_root(self, root);
}
static CGPoint openmac_layer_convertPoint_to(id self, SEL _cmd, CGPoint pt, id layer) {
    (void)_cmd;
    if (!layer || layer == self) return pt;
    CGPoint root = om_layer_point_to_root(self, pt);
    return om_layer_point_from_root(layer, root);
}
static CGPoint openmac_layer_convertPoint(id self, SEL _cmd, CGPoint pt, id layer) {
    /* Kept for the original registration table; from/to now have distinct implementations. */
    return openmac_layer_convertPoint_from(self, _cmd, pt, layer);
}
static void om_layer_render_in_context_depth(id layer, CGContextRef ctx, int depth) {
    if (!layer || !ctx || depth > 24) return;
    if ([layer respondsToSelector:@selector(isHidden)] &&
        ((BOOL (*)(id, SEL))objc_msgSend)(layer, @selector(isHidden))) {
        return;
    }
    CGRect bounds = om_layer_rect(layer, @selector(bounds));
    if (!isfinite(bounds.size.width) || !isfinite(bounds.size.height) ||
        bounds.size.width <= 0.0 || bounds.size.height <= 0.0) {
        return;
    }
    CGContextSaveGState(ctx);
    CGRect frame = om_layer_rect(layer, @selector(frame));
    if (isfinite(frame.origin.x) && isfinite(frame.origin.y)) {
        CGContextTranslateCTM(ctx, frame.origin.x - bounds.origin.x, frame.origin.y - bounds.origin.y);
    }
    if ([layer respondsToSelector:@selector(backgroundColor)]) {
        CGColorRef bg = ((CGColorRef (*)(id, SEL))objc_msgSend)(layer, @selector(backgroundColor));
        if (bg) {
            CGContextSetFillColorWithColor(ctx, bg);
            CGContextFillRect(ctx, bounds);
        }
    }
    if ([layer respondsToSelector:@selector(contents)]) {
        id contents = ((id (*)(id, SEL))objc_msgSend)(layer, @selector(contents));
        if (contents) {
            /* PureDarwin CoreGraphics does not export CGImageGetTypeID. */
            size_t iw = CGImageGetWidth((CGImageRef)contents);
            size_t ih = CGImageGetHeight((CGImageRef)contents);
            if (iw > 0 && ih > 0 && iw < 16384 && ih < 16384) {
                CGContextDrawImage(ctx, bounds, (CGImageRef)contents);
            }
        }
    }
    if ([layer respondsToSelector:@selector(sublayers)]) {
        NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(layer, @selector(sublayers));
        for (id sub in subs) {
            om_layer_render_in_context_depth(sub, ctx, depth + 1);
        }
    }
    CGContextRestoreGState(ctx);
}
static void openmac_layer_renderInContext(id self, SEL _cmd, CGContextRef ctx) {
    (void)_cmd;
    if (!ctx) return;
    /* Render this layer at the origin of the destination context. */
    CGContextSaveGState(ctx);
    CGRect bounds = om_layer_rect(self, @selector(bounds));
    if ([self respondsToSelector:@selector(backgroundColor)]) {
        CGColorRef bg = ((CGColorRef (*)(id, SEL))objc_msgSend)(self, @selector(backgroundColor));
        if (bg && isfinite(bounds.size.width) && isfinite(bounds.size.height)) {
            CGContextSetFillColorWithColor(ctx, bg);
            CGContextFillRect(ctx, bounds);
        }
    }
    if ([self respondsToSelector:@selector(contents)]) {
        id contents = ((id (*)(id, SEL))objc_msgSend)(self, @selector(contents));
        if (contents && isfinite(bounds.size.width) && isfinite(bounds.size.height)) {
            size_t iw = CGImageGetWidth((CGImageRef)contents);
            size_t ih = CGImageGetHeight((CGImageRef)contents);
            if (iw > 0 && ih > 0 && iw < 16384 && ih < 16384) {
                CGContextDrawImage(ctx, bounds, (CGImageRef)contents);
            }
        }
    }
    if ([self respondsToSelector:@selector(sublayers)]) {
        NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(sublayers));
        for (id sub in subs) {
            om_layer_render_in_context_depth(sub, ctx, 1);
        }
    }
    CGContextRestoreGState(ctx);
}

/* ================= 5. Registration helpers ================= */
static void add_if_missing(Class cls, const char *selName, IMP imp, const char *types) {
    if (!cls) return;
    SEL sel = sel_registerName(selName);
    if (!class_respondsToSelector(cls, sel)) {
        class_addMethod(cls, sel, imp, types);
    }
}

static void add_class_if_missing(Class cls, const char *selName, IMP imp, const char *types) {
    if (!cls) return;
    Class meta = object_getClass((id)cls);
    add_if_missing(meta, selName, imp, types);
}

static void install_full_a11y_on_class(Class cls) {
    if (!cls) return;

    /* Object-valued NSAccessibility properties (getter + setter) */
    static const char *const kObjProps[] = {
        "accessibilityLabel", "setAccessibilityLabel:",
        "accessibilityHelp", "setAccessibilityHelp:",
        "accessibilityTitle", "setAccessibilityTitle:",
        "accessibilityValue", "setAccessibilityValue:",
        "accessibilityValueDescription", "setAccessibilityValueDescription:",
        "accessibilityIdentifier", "setAccessibilityIdentifier:",
        "accessibilityRole", "setAccessibilityRole:",
        "accessibilityRoleDescription", "setAccessibilityRoleDescription:",
        "accessibilitySubrole", "setAccessibilitySubrole:",
        "accessibilityChildren", "setAccessibilityChildren:",
        "accessibilityChildrenInNavigationOrder", "setAccessibilityChildrenInNavigationOrder:",
        "accessibilityVisibleChildren", "setAccessibilityVisibleChildren:",
        "accessibilityParent", "setAccessibilityParent:",
        "accessibilityWindow", "setAccessibilityWindow:",
        "accessibilityTopLevelUIElement", "setAccessibilityTopLevelUIElement:",
        "accessibilityAllowedValues", "setAccessibilityAllowedValues:",
        "accessibilityApplicationFocusedUIElement", "setAccessibilityApplicationFocusedUIElement:",
        "accessibilityAttributedUserInputLabels", "setAccessibilityAttributedUserInputLabels:",
        "accessibilityCancelButton", "setAccessibilityCancelButton:",
        "accessibilityClearButton", "setAccessibilityClearButton:",
        "accessibilityCloseButton", "setAccessibilityCloseButton:",
        "accessibilityColumnHeaderUIElements", "setAccessibilityColumnHeaderUIElements:",
        "accessibilityColumnTitles", "setAccessibilityColumnTitles:",
        "accessibilityColumns", "setAccessibilityColumns:",
        "accessibilityContents", "setAccessibilityContents:",
        "accessibilityCriticalValue", "setAccessibilityCriticalValue:",
        "accessibilityCustomActions", "setAccessibilityCustomActions:",
        "accessibilityCustomRotors", "setAccessibilityCustomRotors:",
        "accessibilityDecrementButton", "setAccessibilityDecrementButton:",
        "accessibilityDefaultButton", "setAccessibilityDefaultButton:",
        "accessibilityDisclosedByRow", "setAccessibilityDisclosedByRow:",
        "accessibilityDisclosedRows", "setAccessibilityDisclosedRows:",
        "accessibilityDocument", "setAccessibilityDocument:",
        "accessibilityExtrasMenuBar", "setAccessibilityExtrasMenuBar:",
        "accessibilityFilename", "setAccessibilityFilename:",
        "accessibilityFocusedWindow", "setAccessibilityFocusedWindow:",
        "accessibilityFullScreenButton", "setAccessibilityFullScreenButton:",
        "accessibilityGrowArea", "setAccessibilityGrowArea:",
        "accessibilityHandles", "setAccessibilityHandles:",
        "accessibilityHeader", "setAccessibilityHeader:",
        "accessibilityHorizontalScrollBar", "setAccessibilityHorizontalScrollBar:",
        "accessibilityHorizontalUnitDescription", "setAccessibilityHorizontalUnitDescription:",
        "accessibilityIncrementButton", "setAccessibilityIncrementButton:",
        "accessibilityLabelUIElements", "setAccessibilityLabelUIElements:",
        "accessibilityLabelValue", "setAccessibilityLabelValue:",
        "accessibilityLinkedUIElements", "setAccessibilityLinkedUIElements:",
        "accessibilityMainWindow", "setAccessibilityMainWindow:",
        "accessibilityMarkerGroupUIElement", "setAccessibilityMarkerGroupUIElement:",
        "accessibilityMarkerTypeDescription", "setAccessibilityMarkerTypeDescription:",
        "accessibilityMarkerUIElements", "setAccessibilityMarkerUIElements:",
        "accessibilityMarkerValues", "setAccessibilityMarkerValues:",
        "accessibilityMaxValue", "setAccessibilityMaxValue:",
        "accessibilityMenuBar", "setAccessibilityMenuBar:",
        "accessibilityMinValue", "setAccessibilityMinValue:",
        "accessibilityMinimizeButton", "setAccessibilityMinimizeButton:",
        "accessibilityNextContents", "setAccessibilityNextContents:",
        "accessibilityOverflowButton", "setAccessibilityOverflowButton:",
        "accessibilityPreviousContents", "setAccessibilityPreviousContents:",
        "accessibilityProxy", "setAccessibilityProxy:",
        "accessibilityRowHeaderUIElements", "setAccessibilityRowHeaderUIElements:",
        "accessibilityRows", "setAccessibilityRows:",
        "accessibilitySearchButton", "setAccessibilitySearchButton:",
        "accessibilitySearchMenu", "setAccessibilitySearchMenu:",
        "accessibilitySelectedColumns", "setAccessibilitySelectedColumns:",
        "accessibilitySelectedTextRanges", "setAccessibilitySelectedTextRanges:",
        "accessibilityServesAsTitleForUIElements", "setAccessibilityServesAsTitleForUIElements:",
        "accessibilitySharedTextUIElements", "setAccessibilitySharedTextUIElements:",
        "accessibilityShownMenu", "setAccessibilityShownMenu:",
        "accessibilitySplitters", "setAccessibilitySplitters:",
        "accessibilityTabs", "setAccessibilityTabs:",
        "accessibilityToolbarButton", "setAccessibilityToolbarButton:",
        "accessibilityURL", "setAccessibilityURL:",
        "accessibilityUnitDescription", "setAccessibilityUnitDescription:",
        "accessibilityUserInputLabels", "setAccessibilityUserInputLabels:",
        "accessibilityVerticalScrollBar", "setAccessibilityVerticalScrollBar:",
        "accessibilityVerticalUnitDescription", "setAccessibilityVerticalUnitDescription:",
        "accessibilityVisibleCells", "setAccessibilityVisibleCells:",
        "accessibilityVisibleColumns", "setAccessibilityVisibleColumns:",
        "accessibilityVisibleRows", "setAccessibilityVisibleRows:",
        "accessibilityWarningValue", "setAccessibilityWarningValue:",
        "accessibilityWindows", "setAccessibilityWindows:",
        "accessibilityZoomButton", "setAccessibilityZoomButton:",
        NULL
    };
    for (int i = 0; kObjProps[i] != NULL; i += 2) {
        add_if_missing(cls, kObjProps[i],     (IMP)openmac_bag_get_obj, "@@:");
        add_if_missing(cls, kObjProps[i + 1], (IMP)openmac_bag_set_obj, "v@:@");
    }

    /* BOOL NSAccessibility properties (default YES for Enabled/Element, NO for rest) */
    add_if_missing(cls, "isAccessibilityEnabled",    (IMP)openmac_bag_get_bool_yes, "c@:");
    add_if_missing(cls, "setAccessibilityEnabled:",  (IMP)openmac_bag_set_bool,     "v@:c");
    add_if_missing(cls, "isAccessibilityElement",    (IMP)openmac_bag_get_bool_yes, "c@:");
    add_if_missing(cls, "setAccessibilityElement:",  (IMP)openmac_bag_set_bool,     "v@:c");

    static const char *const kBoolProps[] = {
        "isAccessibilitySelected",           "setAccessibilitySelected:",
        "isAccessibilityFocused",            "setAccessibilityFocused:",
        "isAccessibilityAlternateUIVisible", "setAccessibilityAlternateUIVisible:",
        "isAccessibilityEdited",             "setAccessibilityEdited:",
        "isAccessibilityFrontmost",          "setAccessibilityFrontmost:",
        "isAccessibilityHidden",             "setAccessibilityHidden:",
        "isAccessibilityMain",               "setAccessibilityMain:",
        "isAccessibilityMinimized",          "setAccessibilityMinimized:",
        "isAccessibilityModal",              "setAccessibilityModal:",
        "isAccessibilityOrderedByRow",       "setAccessibilityOrderedByRow:",
        "isAccessibilityProtectedContent",   "setAccessibilityProtectedContent:",
        "isAccessibilityRequired",           "setAccessibilityRequired:",
        NULL
    };
    for (int i = 0; kBoolProps[i] != NULL; i += 2) {
        add_if_missing(cls, kBoolProps[i],     (IMP)openmac_bag_get_bool_no, "c@:");
        add_if_missing(cls, kBoolProps[i + 1], (IMP)openmac_bag_set_bool,    "v@:c");
    }

    /* Integer/Enum NSAccessibility properties */
    static const char *const kIntProps[] = {
        "accessibilityColumnCount",              "setAccessibilityColumnCount:",
        "accessibilityDisclosureLevel",          "setAccessibilityDisclosureLevel:",
        "accessibilityHorizontalUnits",          "setAccessibilityHorizontalUnits:",
        "accessibilityInsertionPointLineNumber", "setAccessibilityInsertionPointLineNumber:",
        "accessibilityNumberOfCharacters",       "setAccessibilityNumberOfCharacters:",
        "accessibilityOrientation",              "setAccessibilityOrientation:",
        "accessibilityRowCount",                 "setAccessibilityRowCount:",
        "accessibilityRulerMarkerType",          "setAccessibilityRulerMarkerType:",
        "accessibilitySortDirection",            "setAccessibilitySortDirection:",
        "accessibilityUnits",                    "setAccessibilityUnits:",
        "accessibilityVerticalUnits",            "setAccessibilityVerticalUnits:",
        NULL
    };
    for (int i = 0; kIntProps[i] != NULL; i += 2) {
        add_if_missing(cls, kIntProps[i],     (IMP)openmac_bag_get_int, "q@:");
        add_if_missing(cls, kIntProps[i + 1], (IMP)openmac_bag_set_int, "v@:q");
    }

    /* Struct NSAccessibility properties */
    add_if_missing(cls, "accessibilityActivationPoint",          (IMP)openmac_bag_get_point, "{CGPoint=dd}@:");
    add_if_missing(cls, "setAccessibilityActivationPoint:",      (IMP)openmac_bag_set_point, "v@:{CGPoint=dd}");
    add_if_missing(cls, "accessibilitySharedCharacterRange",     (IMP)openmac_bag_get_range, "{_NSRange=QQ}@:");
    add_if_missing(cls, "setAccessibilitySharedCharacterRange:", (IMP)openmac_bag_set_range, "v@:{_NSRange=QQ}");
}

__attribute__((constructor))
static void openmac_install_appkit_runtime_fixes(void) {
    /* 1. Existing 0.14 fixes */
    add_if_missing(objc_getClass("NSStatusItem"), "_update", (IMP)openmac_nsstatusitem_update, "v@:");

    Class tbCls = objc_getClass("NSTitlebarAccessoryViewController");
    add_if_missing(tbCls, "identifier", (IMP)openmac_get_identifier, "@@:");
    add_if_missing(tbCls, "setIdentifier:", (IMP)openmac_set_identifier, "v@:@");

    Class itemCls = objc_getClass("NSToolbarItem");
    add_if_missing(itemCls, "isBordered", (IMP)openmac_get_bordered, "c@:");
    add_if_missing(itemCls, "setBordered:", (IMP)openmac_set_bordered, "v@:c");
    add_if_missing(itemCls, "isNavigational", (IMP)openmac_get_navigational, "c@:");
    add_if_missing(itemCls, "setNavigational:", (IMP)openmac_set_navigational, "v@:c");
    add_if_missing(itemCls, "title", (IMP)openmac_get_title, "@@:");
    add_if_missing(itemCls, "setTitle:", (IMP)openmac_set_title, "v@:@");

    /* 2. Full NSAccessibility protocol on NSObject/NSCell/NSView/NSWindow */
    install_full_a11y_on_class(objc_getClass("NSObject"));
    install_full_a11y_on_class(objc_getClass("NSCell"));
    install_full_a11y_on_class(objc_getClass("NSView"));
    install_full_a11y_on_class(objc_getClass("NSWindow"));

    /* 3. NSView safeAreaLayoutGuide + layoutGuides + lifecycle helpers */
    Class viewCls = objc_getClass("NSView");
    add_if_missing(viewCls, "safeAreaLayoutGuide",             (IMP)openmac_view_safeAreaLayoutGuide, "@@:");
    add_if_missing(viewCls, "layoutMarginsGuide",              (IMP)openmac_view_layoutMarginsGuide,  "@@:");
    add_if_missing(viewCls, "addLayoutGuide:",                 (IMP)openmac_view_addLayoutGuide,      "v@:@");
    add_if_missing(viewCls, "removeLayoutGuide:",              (IMP)openmac_view_removeLayoutGuide,   "v@:@");
    add_if_missing(viewCls, "layoutGuides",                    (IMP)openmac_view_layoutGuides,        "@@:");
    add_if_missing(viewCls, "needsLayout",                     (IMP)openmac_no_bool,                  "c@:");
    add_if_missing(viewCls, "prepareForReuse",                 (IMP)openmac_noop_void,                "v@:");
    add_if_missing(viewCls, "viewDidChangeEffectiveAppearance",(IMP)openmac_noop_void,                "v@:");
    add_if_missing(viewCls, "shouldSkipOcclusionCheck:",       (IMP)openmac_noop_void_bool,           "v@:c");
    add_if_missing(viewCls, "setAppearanceSource:",            (IMP)openmac_bag_set_obj,              "v@:@");

    /* 4. NSWindow contentLayoutGuide + subtitle + weak delegate swizzle */
    Class winCls = objc_getClass("NSWindow");
    if (winCls) {
        add_if_missing(winCls, "contentLayoutGuide",        (IMP)openmac_window_contentLayoutGuide, "@@:");
        add_if_missing(winCls, "subtitle",                  (IMP)openmac_bag_get_obj,               "@@:");
        add_if_missing(winCls, "setSubtitle:",              (IMP)openmac_bag_set_obj,               "v@:@");
        add_if_missing(winCls, "shouldSkipOcclusionCheck:", (IMP)openmac_noop_void_bool,            "v@:c");
        add_if_missing(winCls, "setAppearanceSource:",      (IMP)openmac_bag_set_obj,               "v@:@");

        Ivar ivar = class_getInstanceVariable(winCls, "_delegate");
        if (ivar) {
            gWindowDelegateIvarOffset = ivar_getOffset(ivar);
        }
        Method mSet = class_getInstanceMethod(winCls, sel_registerName("setDelegate:"));
        if (mSet) {
            gOrigWindowSetDelegate = method_setImplementation(mSet, (IMP)openmac_window_setDelegate);
        }
        Method mGet = class_getInstanceMethod(winCls, sel_registerName("delegate"));
        if (mGet) {
            gOrigWindowDelegate = method_setImplementation(mGet, (IMP)openmac_window_delegate);
        }
    }

    /* 5. Batch AppKit classes missing selectors in PureDarwin 2026.12 */
    Class splitCls = objc_getClass("NSSplitView");
    add_if_missing(splitCls, "holdingPriorityForSubviewAtIndex:",    (IMP)openmac_splitview_holdingPriority,    "f@:q");
    add_if_missing(splitCls, "setHoldingPriority:forSubviewAtIndex:",(IMP)openmac_splitview_setHoldingPriority, "v@:fq");

    Class stackCls = objc_getClass("NSStackView");
    add_if_missing(stackCls, "visibilityPriorityForView:",     (IMP)openmac_stackview_visPriority,    "f@:@");
    add_if_missing(stackCls, "setVisibilityPriority:forView:", (IMP)openmac_stackview_setVisPriority, "v@:f@");

    Class tblCls = objc_getClass("NSTableView");
    add_if_missing(tblCls, "viewAtColumn:row:makeIfNecessary:", (IMP)openmac_tableview_viewAtColRow, "@@:qqc");
    add_if_missing(tblCls, "rowViewAtRow:makeIfNecessary:",     (IMP)openmac_tableview_rowViewAtRow, "@@:qc");
    add_if_missing(tblCls, "makeViewWithIdentifier:owner:",     (IMP)openmac_tableview_makeView,     "@@:@@");
    add_if_missing(tblCls, "columnAutoresizingStyle",           (IMP)openmac_bag_get_int,            "q@:");
    add_if_missing(tblCls, "setColumnAutoresizingStyle:",       (IMP)openmac_bag_set_int,            "v@:q");
    add_if_missing(tblCls, "usesAutomaticRowHeights",           (IMP)openmac_bag_get_bool_no,        "c@:");
    add_if_missing(tblCls, "setUsesAutomaticRowHeights:",       (IMP)openmac_bag_set_bool,           "v@:c");
    add_if_missing(tblCls, "rowSizeStyle",                      (IMP)openmac_bag_get_int,            "q@:");
    add_if_missing(tblCls, "setRowSizeStyle:",                  (IMP)openmac_bag_set_int,            "v@:q");

    Class ctrlCls = objc_getClass("NSControl");
    add_if_missing(ctrlCls, "ignoresMultiClick",     (IMP)openmac_bag_get_bool_no, "c@:");
    add_if_missing(ctrlCls, "setIgnoresMultiClick:", (IMP)openmac_bag_set_bool,    "v@:c");
    add_if_missing(ctrlCls, "isHighlighted",         (IMP)openmac_bag_get_bool_no, "c@:");
    add_if_missing(ctrlCls, "setHighlighted:",       (IMP)openmac_bag_set_bool,    "v@:c");

    Class btnCls = objc_getClass("NSButton");
    add_if_missing(btnCls, "symbolConfiguration",     (IMP)openmac_bag_get_obj, "@@:");
    add_if_missing(btnCls, "setSymbolConfiguration:", (IMP)openmac_bag_set_obj, "v@:@");

    Class tvCls = objc_getClass("NSTextView");
    add_if_missing(tvCls, "displaysLinkToolTips",                        (IMP)openmac_bag_get_bool_no, "c@:");
    add_if_missing(tvCls, "setDisplaysLinkToolTips:",                    (IMP)openmac_bag_set_bool,    "v@:c");
    add_if_missing(tvCls, "linkTextAttributes",                          (IMP)openmac_bag_get_obj,     "@@:");
    add_if_missing(tvCls, "setLinkTextAttributes:",                      (IMP)openmac_bag_set_obj,     "v@:@");
    add_if_missing(tvCls, "usesAdaptiveColorMappingForDarkAppearance",   (IMP)openmac_no_bool,         "c@:");

    Class menuCls = objc_getClass("NSMenu");
    add_if_missing(menuCls, "highlightedItem", (IMP)openmac_nil_obj, "@@:");

    Class appCls = objc_getClass("NSAppearance");
    add_if_missing(appCls, "_appearanceName",     (IMP)openmac_appearance_get_name, "@@:");
    add_if_missing(appCls, "_setAppearanceName:", (IMP)openmac_bag_set_obj,         "v@:@");

    Class colorCls = objc_getClass("NSColor");
    add_class_if_missing(colorCls, "currentControlTint", (IMP)openmac_color_currentControlTint, "Q@:");

    Class imgCls = objc_getClass("NSImage");
    add_if_missing(imgCls, "isSymbolImage",       (IMP)openmac_no_bool, "c@:");
    add_if_missing(imgCls, "symbolConfiguration", (IMP)openmac_nil_obj, "@@:");

    Class bezCls = objc_getClass("NSBezierPath");
    add_if_missing(bezCls, "CGPath", (IMP)openmac_bezier_cgpath, "^{CGPath=}@:");

    Class pathCls = objc_getClass("NSPathControl");
    add_if_missing(pathCls, "clickedPathItem", (IMP)openmac_nil_obj,     "@@:");
    add_if_missing(pathCls, "pathItems",       (IMP)openmac_empty_array, "@@:");
    add_if_missing(pathCls, "setPathItems:",   (IMP)openmac_noop_void_id,"v@:@");

    Class vcCls = objc_getClass("NSViewController");
    add_if_missing(vcCls, "transitionOptions",     (IMP)openmac_bag_get_int,  "q@:");
    add_if_missing(vcCls, "setTransitionOptions:", (IMP)openmac_bag_set_int,  "v@:q");
    add_if_missing(vcCls, "preferredContentSize",  (IMP)openmac_bag_get_size, "{CGSize=dd}@:");
    add_if_missing(vcCls, "setPreferredContentSize:", (IMP)openmac_bag_set_size, "v@:{CGSize=dd}");
    add_if_missing(vcCls, "presentViewController:asPopoverRelativeToRect:ofView:preferredEdge:behavior:",
                   (IMP)openmac_vc_presentPopover, "v@:@{CGRect={CGPoint=dd}{CGSize=dd}}@Qq");

    Class strCls = objc_getClass("NSString");
    add_if_missing(strCls, "drawWithRect:options:attributes:", (IMP)openmac_string_drawWithRect, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}Q@");

    Class urlCls = objc_getClass("NSURL");
    add_class_if_missing(urlCls, "URLFromPasteboard:", (IMP)openmac_url_fromPasteboard, "@@:@");

    Class layerCls = objc_getClass("CALayer");
    add_if_missing(layerCls, "convertPoint:fromLayer:", (IMP)openmac_layer_convertPoint_from, "{CGPoint=dd}@:{CGPoint=dd}@");
    add_if_missing(layerCls, "convertPoint:toLayer:",   (IMP)openmac_layer_convertPoint_to, "{CGPoint=dd}@:{CGPoint=dd}@");
    add_if_missing(layerCls, "renderInContext:",        (IMP)openmac_layer_renderInContext, "v@:^{CGContext=}");
}


/* ---- CALayer affineTransform / setAffineTransform: (fixes Word mso40ui ASLayerTexture) ---- */
typedef struct { double a, b, c, d, tx, ty; } OM_CGAffineTransform;
typedef struct {
    double m11, m12, m13, m14;
    double m21, m22, m23, m24;
    double m31, m32, m33, m34;
    double m41, m42, m43, m44;
} OM_CATransform3D;

static void om_calayer_setAffineTransform(id self, SEL _cmd, OM_CGAffineTransform m) {
    (void)_cmd;
    OM_CATransform3D t = {
        m.a,  m.b,  0.0, 0.0,
        m.c,  m.d,  0.0, 0.0,
        0.0,  0.0,  1.0, 0.0,
        m.tx, m.ty, 0.0, 1.0
    };
    SEL s = sel_registerName("setTransform:");
    if ([self respondsToSelector:s]) {
        ((void (*)(id, SEL, OM_CATransform3D))objc_msgSend)(self, s, t);
    }
}

static OM_CGAffineTransform om_calayer_affineTransform(id self, SEL _cmd) {
    (void)_cmd;
    OM_CGAffineTransform m = { 1.0, 0.0, 0.0, 1.0, 0.0, 0.0 };
    SEL s = sel_registerName("transform");
    if ([self respondsToSelector:s]) {
        OM_CATransform3D t = ((OM_CATransform3D (*)(id, SEL))objc_msgSend_stret)(self, s);
        m.a = t.m11; m.b = t.m12;
        m.c = t.m21; m.d = t.m22;
        m.tx = t.m41; m.ty = t.m42;
    }
    return m;
}

static char kOMLayerActionsKey;
static id om_calayer_actions(id self, SEL _cmd) { (void)_cmd; return objc_getAssociatedObject(self, &kOMLayerActionsKey); }
static void om_calayer_setActions(id self, SEL _cmd, id a) { (void)_cmd; objc_setAssociatedObject(self, &kOMLayerActionsKey, a, OBJC_ASSOCIATION_COPY_NONATOMIC); }
static BOOL om_calayer_retNO(id self, SEL _cmd) { (void)self; (void)_cmd; return NO; }
static void om_calayer_setBoolNoop(id self, SEL _cmd, BOOL v) { (void)self; (void)_cmd; (void)v; }

__attribute__((constructor))
static void om_install_calayer_compat(void) {
    Class caCls = objc_getClass("CALayer");
    if (!caCls) return;
    SEL sSet = sel_registerName("setAffineTransform:");
    if (!class_respondsToSelector(caCls, sSet)) {
        class_addMethod(caCls, sSet, (IMP)om_calayer_setAffineTransform, "v@:{CGAffineTransform=dddddd}");
    }
    SEL sGet = sel_registerName("affineTransform");
    if (!class_respondsToSelector(caCls, sGet)) {
        class_addMethod(caCls, sGet, (IMP)om_calayer_affineTransform, "{CGAffineTransform=dddddd}@:");
    }
    SEL sAct = sel_registerName("actions");
    if (!class_respondsToSelector(caCls, sAct)) {
        class_addMethod(caCls, sAct, (IMP)om_calayer_actions, "@@:");
    }
    SEL sSetAct = sel_registerName("setActions:");
    if (!class_respondsToSelector(caCls, sSetAct)) {
        class_addMethod(caCls, sSetAct, (IMP)om_calayer_setActions, "v@:@");
    }
    SEL sAsync = sel_registerName("drawsAsynchronously");
    if (!class_respondsToSelector(caCls, sAsync)) {
        class_addMethod(caCls, sAsync, (IMP)om_calayer_retNO, "c@:");
    }
    SEL sSetAsync = sel_registerName("setDrawsAsynchronously:");
    if (!class_respondsToSelector(caCls, sSetAsync)) {
        class_addMethod(caCls, sSetAsync, (IMP)om_calayer_setBoolNoop, "v@:c");
    }
    SEL sAA = sel_registerName("allowsEdgeAntialiasing");
    if (!class_respondsToSelector(caCls, sAA)) {
        class_addMethod(caCls, sAA, (IMP)om_calayer_retNO, "c@:");
    }
    SEL sSetAA = sel_registerName("setAllowsEdgeAntialiasing:");
    if (!class_respondsToSelector(caCls, sSetAA)) {
        class_addMethod(caCls, sSetAA, (IMP)om_calayer_setBoolNoop, "v@:c");
    }
}


/* ---- NSWindow isZoomed / zoomedFrame swizzle (PureDarwin zoomedFrame throws unimplemented NSException, aborting Word!) ---- */
static BOOL om_window_isZoomed(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return NO;
}

static NSRect om_window_zoomedFrame(id self, SEL _cmd) {
    (void)_cmd;
    id scr = nil;
    if ([self respondsToSelector:@selector(screen)]) {
        scr = ((id (*)(id, SEL))objc_msgSend)(self, @selector(screen));
    }
    if (scr && [scr respondsToSelector:@selector(visibleFrame)]) {
        return ((NSRect (*)(id, SEL))objc_msgSend_stret)(scr, @selector(visibleFrame));
    }
    return NSMakeRect(0, 0, 1280, 775);
}

__attribute__((constructor))
static void om_install_window_zoom_compat(void) {
    Class winCls = objc_getClass("NSWindow");
    if (!winCls) return;
    Method mZoomed = class_getInstanceMethod(winCls, sel_registerName("isZoomed"));
    if (mZoomed) {
        method_setImplementation(mZoomed, (IMP)om_window_isZoomed);
    } else {
        class_addMethod(winCls, sel_registerName("isZoomed"), (IMP)om_window_isZoomed, "c@:");
    }
    Method mZFrame = class_getInstanceMethod(winCls, sel_registerName("zoomedFrame"));
    if (mZFrame) {
        method_setImplementation(mZFrame, (IMP)om_window_zoomedFrame);
    } else {
        class_addMethod(winCls, sel_registerName("zoomedFrame"), (IMP)om_window_zoomedFrame, "{CGRect={CGPoint=dd}{CGSize=dd}}@:");
    }
}


/* ── NSAccessibility legacy & override compat (Word MsgBarViewId / NSButtonCell) ── */
static BOOL om_acc_set_override(id self, SEL _cmd, id val, NSString *attr) {
    (void)self; (void)_cmd; (void)val; (void)attr;
    return YES;
}
static id om_acc_attr_val(id self, SEL _cmd, NSString *attr) {
    (void)self; (void)_cmd; (void)attr;
    return nil;
}
static NSArray *om_acc_attr_names(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return @[];
}
static BOOL om_acc_is_settable(id self, SEL _cmd, NSString *attr) {
    (void)self; (void)_cmd; (void)attr;
    return NO;
}
static void om_acc_set_val(id self, SEL _cmd, id val, NSString *attr) {
    (void)self; (void)_cmd; (void)val; (void)attr;
}
static BOOL om_acc_is_ignored(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return NO;
}
static NSArray *om_acc_action_names(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return @[];
}
static NSString *om_acc_action_desc(id self, SEL _cmd, NSString *action) {
    (void)self; (void)_cmd; (void)action;
    return @"";
}
static void om_acc_perform_action(id self, SEL _cmd, NSString *action) {
    (void)self; (void)_cmd; (void)action;
}
static id om_acc_focused_ui_elem(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return nil;
}
static id om_acc_hit_test(id self, SEL _cmd, NSPoint pt) {
    (void)self; (void)_cmd; (void)pt;
    return self;
}

__attribute__((constructor))
static void om_install_accessibility_compat(void) {
    Class cls = objc_getClass("NSObject");
    if (!cls) return;
    class_addMethod(cls, sel_registerName("accessibilitySetOverrideValue:forAttribute:"), (IMP)om_acc_set_override, "B@:@@");
    class_addMethod(cls, sel_registerName("accessibilityAttributeValue:"), (IMP)om_acc_attr_val, "@@:@");
    class_addMethod(cls, sel_registerName("accessibilityAttributeNames"), (IMP)om_acc_attr_names, "@@:");
    class_addMethod(cls, sel_registerName("accessibilityIsAttributeSettable:"), (IMP)om_acc_is_settable, "B@:@");
    class_addMethod(cls, sel_registerName("accessibilitySetValue:forAttribute:"), (IMP)om_acc_set_val, "v@:@@");
    class_addMethod(cls, sel_registerName("accessibilityIsIgnored"), (IMP)om_acc_is_ignored, "B@:");
    class_addMethod(cls, sel_registerName("accessibilityActionNames"), (IMP)om_acc_action_names, "@@:");
    class_addMethod(cls, sel_registerName("accessibilityActionDescription:"), (IMP)om_acc_action_desc, "@@:@");
    class_addMethod(cls, sel_registerName("accessibilityPerformAction:"), (IMP)om_acc_perform_action, "v@:@");
    class_addMethod(cls, sel_registerName("accessibilityFocusedUIElement"), (IMP)om_acc_focused_ui_elem, "@@:");
    class_addMethod(cls, sel_registerName("accessibilityHitTest:"), (IMP)om_acc_hit_test, "@@:{CGPoint=dd}");
}

/* macOS 26.0 AppKit constant weak-imported by Word mso99 */
NSString *const NSAccessibilityHeadingRole = @"AXHeading";

/* ── NSColor macOS 10.14+ / FluentUI compat (Word SetupUI) ── */
static id om_color_with_system_effect(id self, SEL _cmd, NSInteger effect) {
    (void)_cmd; (void)effect;
    return self;
}
static id om_color_using_type(id self, SEL _cmd, NSInteger type) {
    (void)_cmd; (void)type;
    return self;
}
static NSInteger om_color_type(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return 0; /* NSColorTypeComponentBased */
}
__attribute__((constructor))
static void om_install_nscolor_compat(void) {
    Class cls = objc_getClass("NSColor");
    if (!cls) return;
    class_addMethod(cls, sel_registerName("colorWithSystemEffect:"), (IMP)om_color_with_system_effect, "@@:q");
    class_addMethod(cls, sel_registerName("colorUsingType:"), (IMP)om_color_using_type, "@@:q");
    class_addMethod(cls, sel_registerName("type"), (IMP)om_color_type, "q@:");
}

/* ── NSLocale macOS 10.12+/13+ compat (Word SetupUI / mso99 -[NSLocale regionCode]) ── */
static NSString *om_locale_regionCode(id self, SEL _cmd) {
    (void)_cmd;
    if ([self respondsToSelector:@selector(countryCode)]) {
        NSString *cc = ((NSString *(*)(id, SEL))objc_msgSend)(self, @selector(countryCode));
        if (cc) return cc;
    }
    return @"US";
}
static NSString *om_locale_calendarIdentifier(id self, SEL _cmd) {
    (void)_cmd;
    if ([self respondsToSelector:@selector(objectForKey:)]) {
        id cal = ((id (*)(id, SEL, id))objc_msgSend)(self, @selector(objectForKey:), NSLocaleCalendar);
        if ([cal isKindOfClass:[NSString class]]) return cal;
        if (cal && [cal respondsToSelector:@selector(calendarIdentifier)]) {
            return ((NSString *(*)(id, SEL))objc_msgSend)(cal, @selector(calendarIdentifier));
        }
    }
    return @"gregorian";
}
static NSString *om_locale_measurementSystem(id self, SEL _cmd) {
    (void)_cmd;
    if ([self respondsToSelector:@selector(objectForKey:)]) {
        id ms = ((id (*)(id, SEL, id))objc_msgSend)(self, @selector(objectForKey:), NSLocaleMeasurementSystem);
        if ([ms isKindOfClass:[NSString class]]) return ms;
    }
    return @"U.S.";
}
static NSString *om_locale_localized_for_key(id self, NSString *key, NSString *val) {
    if (!val) return nil;
    if ([self respondsToSelector:@selector(displayNameForKey:value:)]) {
        NSString *r = ((NSString *(*)(id, SEL, id, id))objc_msgSend)(self, @selector(displayNameForKey:value:), key, val);
        if (r) return r;
    }
    return val;
}
static NSString *om_locale_locIdentifier(id self, SEL _cmd, NSString *v) { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleIdentifier, v); }
static NSString *om_locale_locLang(id self, SEL _cmd, NSString *v)       { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleLanguageCode, v); }
static NSString *om_locale_locCountry(id self, SEL _cmd, NSString *v)    { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleCountryCode, v); }
static NSString *om_locale_locScript(id self, SEL _cmd, NSString *v)     { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleScriptCode, v); }
static NSString *om_locale_locVariant(id self, SEL _cmd, NSString *v)    { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleVariantCode, v); }
static NSString *om_locale_locCalendar(id self, SEL _cmd, NSString *v)   { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleCalendar, v); }
static NSString *om_locale_locCurrency(id self, SEL _cmd, NSString *v)   { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleCurrencyCode, v); }
static NSString *om_locale_locCollation(id self, SEL _cmd, NSString *v)  { (void)_cmd; return om_locale_localized_for_key(self, NSLocaleCollationIdentifier, v); }
static NSString *om_locale_languageIdentifier(id self, SEL _cmd) {
    (void)_cmd;
    if ([self respondsToSelector:@selector(localeIdentifier)]) {
        return ((NSString *(*)(id, SEL))objc_msgSend)(self, @selector(localeIdentifier));
    }
    return @"en_US";
}
static id om_locale_preferredLocale(id self, SEL _cmd) {
    (void)_cmd;
    return ((id (*)(id, SEL))objc_msgSend)(self, @selector(currentLocale));
}

/* ── NSColor dynamicProvider & semantic colors (FluentUI / SetupUI) ── */
static id om_color_with_name_provider(id self, SEL _cmd, NSString *name, id (^provider)(id)) {
    (void)_cmd; (void)name;
    if (provider) {
        Class appCls = objc_getClass("NSAppearance");
        id cur = nil;
        if (appCls && [appCls respondsToSelector:@selector(currentAppearance)]) {
            cur = ((id (*)(id, SEL))objc_msgSend)(appCls, @selector(currentAppearance));
        }
        id c = provider(cur);
        if (c) return c;
    }
    return ((id (*)(id, SEL))objc_msgSend)(self, @selector(blackColor));
}
static id om_color_fallback_gray(id self, SEL _cmd)  { (void)_cmd; return ((id (*)(id, SEL))objc_msgSend)(self, @selector(grayColor)); }
static id om_color_fallback_blue(id self, SEL _cmd)  { (void)_cmd; return ((id (*)(id, SEL))objc_msgSend)(self, @selector(blueColor)); }
static id om_color_fallback_black(id self, SEL _cmd) { (void)_cmd; return ((id (*)(id, SEL))objc_msgSend)(self, @selector(blackColor)); }
static id om_color_fallback_white(id self, SEL _cmd) { (void)_cmd; return ((id (*)(id, SEL))objc_msgSend)(self, @selector(whiteColor)); }

/* ── NSProcessInfo Catalyst/iOS compat ── */
static BOOL om_procinfo_no(id self, SEL _cmd) { (void)self; (void)_cmd; return NO; }

__attribute__((constructor))
static void om_install_locale_and_color_batch(void) {
    Class locCls = objc_getClass("NSLocale");
    if (locCls) {
        class_addMethod(locCls, sel_registerName("regionCode"), (IMP)om_locale_regionCode, "@@:");
        class_addMethod(locCls, sel_registerName("calendarIdentifier"), (IMP)om_locale_calendarIdentifier, "@@:");
        class_addMethod(locCls, sel_registerName("measurementSystem"), (IMP)om_locale_measurementSystem, "@@:");
        class_addMethod(locCls, sel_registerName("languageIdentifier"), (IMP)om_locale_languageIdentifier, "@@:");
        class_addMethod(locCls, sel_registerName("localizedStringForLocaleIdentifier:"), (IMP)om_locale_locIdentifier, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForLanguageCode:"), (IMP)om_locale_locLang, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForCountryCode:"), (IMP)om_locale_locCountry, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForRegionCode:"), (IMP)om_locale_locCountry, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForScriptCode:"), (IMP)om_locale_locScript, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForVariantCode:"), (IMP)om_locale_locVariant, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForCalendarIdentifier:"), (IMP)om_locale_locCalendar, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForCurrencyCode:"), (IMP)om_locale_locCurrency, "@@:@");
        class_addMethod(locCls, sel_registerName("localizedStringForCollationIdentifier:"), (IMP)om_locale_locCollation, "@@:@");
        Class locMeta = object_getClass((id)locCls);
        if (locMeta) {
            class_addMethod(locMeta, sel_registerName("preferredLocale"), (IMP)om_locale_preferredLocale, "@@:");
        }
    }
    Class colCls = objc_getClass("NSColor");
    if (colCls) {
        Class colMeta = object_getClass((id)colCls);
        if (colMeta) {
            class_addMethod(colMeta, sel_registerName("colorWithName:dynamicProvider:"), (IMP)om_color_with_name_provider, "@@:@@?");
            const char *graySels[] = {
                "separatorColor", "placeholderTextColor", "secondaryLabelColor", "tertiaryLabelColor",
                "quaternaryLabelColor", "underPageBackgroundColor", "unemphasizedSelectedTextBackgroundColor",
                "unemphasizedSelectedContentBackgroundColor", "systemGrayColor", NULL
            };
            for (int i = 0; graySels[i]; i++) {
                class_addMethod(colMeta, sel_registerName(graySels[i]), (IMP)om_color_fallback_gray, "@@:");
            }
            const char *blueSels[] = { "linkColor", "controlAccentColor", "systemBlueColor", "systemIndigoColor", "systemTealColor", "systemCyanColor", NULL };
            for (int i = 0; blueSels[i]; i++) {
                class_addMethod(colMeta, sel_registerName(blueSels[i]), (IMP)om_color_fallback_blue, "@@:");
            }
            class_addMethod(colMeta, sel_registerName("labelColor"), (IMP)om_color_fallback_black, "@@:");
            class_addMethod(colMeta, sel_registerName("unemphasizedSelectedTextColor"), (IMP)om_color_fallback_black, "@@:");
            class_addMethod(colMeta, sel_registerName("textBackgroundColor"), (IMP)om_color_fallback_white, "@@:");
        }
    }
    Class piCls = objc_getClass("NSProcessInfo");
    if (piCls) {
        class_addMethod(piCls, sel_registerName("isMacCatalystApp"), (IMP)om_procinfo_no, "B@:");
        class_addMethod(piCls, sel_registerName("isiOSAppOnMac"), (IMP)om_procinfo_no, "B@:");
    }
}

/* ── Immortalize +[NSColor colorWithCatalogName:colorName:] (prevents zombie NSColor in Word +[NSGraphicsStyle initialize]) ── */
#import <pthread.h>
static IMP gOrigColorWithCatalogName = NULL;
static pthread_mutex_t gCatalogColorLock = PTHREAD_MUTEX_INITIALIZER;
static NSMutableDictionary *gImmortalCatalogColors = nil;

static id om_color_with_catalog_name(id self, SEL _cmd, NSString *cat, NSString *name) {
    NSString *key = [NSString stringWithFormat:@"%@::%@", cat ? cat : @"", name ? name : @""];
    pthread_mutex_lock(&gCatalogColorLock);
    if (!gImmortalCatalogColors) {
        gImmortalCatalogColors = [[NSMutableDictionary alloc] init];
    }
    id cached = [gImmortalCatalogColors objectForKey:key];
    if (cached) {
        /* Guard against callers over-releasing singleton system colors */
        id ret = [[cached retain] autorelease];
        pthread_mutex_unlock(&gCatalogColorLock);
        return ret;
    }
    pthread_mutex_unlock(&gCatalogColorLock);

    id c = nil;
    if (gOrigColorWithCatalogName) {
        c = ((id (*)(id, SEL, id, id))gOrigColorWithCatalogName)(self, _cmd, cat, name);
    }
    if (c) {
        pthread_mutex_lock(&gCatalogColorLock);
        if (![gImmortalCatalogColors objectForKey:key]) {
            [gImmortalCatalogColors setObject:c forKey:key];
            /* Bump retain count generously so singleton catalog colors cannot be freed by over-release */
            for (int i = 0; i < 64; i++) {
                [c retain];
            }
        }
        id ret = [[c retain] autorelease];
        pthread_mutex_unlock(&gCatalogColorLock);
        return ret;
    }
    return nil;
}

__attribute__((constructor))
static void om_install_catalog_color_guard(void) {
    Class colCls = objc_getClass("NSColor");
    if (!colCls) return;
    Class colMeta = object_getClass((id)colCls);
    if (!colMeta) return;
    Method m = class_getInstanceMethod(colMeta, sel_registerName("colorWithCatalogName:colorName:"));
    if (m) {
        gOrigColorWithCatalogName = method_setImplementation(m, (IMP)om_color_with_catalog_name);
    }
}

/* ── NSFileManager macOS compat (Word MRU background thread -[NSFileManager componentsToDisplayForPath:]) ── */
static NSArray *om_fm_componentsToDisplayForPath(id self, SEL _cmd, NSString *path) {
    (void)self; (void)_cmd;
    if (!path) return nil;
    return [path pathComponents];
}
static NSString *om_fm_displayNameAtPath(id self, SEL _cmd, NSString *path) {
    (void)self; (void)_cmd;
    if (!path) return nil;
    return [path lastPathComponent];
}
static NSArray *om_fm_mountedVolumeURLs(id self, SEL _cmd, NSArray *keys, NSUInteger opts) {
    (void)self; (void)_cmd; (void)keys; (void)opts;
    return @[[NSURL fileURLWithPath:@"/"]];
}
static NSURL *om_fm_homeDirectoryForCurrentUser(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return [NSURL fileURLWithPath:NSHomeDirectory() ?: @"/var/root"];
}
static NSURL *om_fm_temporaryDirectory(id self, SEL _cmd) {
    (void)self; (void)_cmd;
    return [NSURL fileURLWithPath:NSTemporaryDirectory() ?: @"/tmp"];
}
__attribute__((constructor))
static void om_install_filemanager_compat(void) {
    Class cls = objc_getClass("NSFileManager");
    if (!cls) return;
    class_addMethod(cls, sel_registerName("componentsToDisplayForPath:"), (IMP)om_fm_componentsToDisplayForPath, "@@:@");
    class_addMethod(cls, sel_registerName("displayNameAtPath:"), (IMP)om_fm_displayNameAtPath, "@@:@");
    class_addMethod(cls, sel_registerName("mountedVolumeURLsIncludingResourceValuesForKeys:options:"), (IMP)om_fm_mountedVolumeURLs, "@@:@Q");
    class_addMethod(cls, sel_registerName("homeDirectoryForCurrentUser"), (IMP)om_fm_homeDirectoryForCurrentUser, "@@:");
    class_addMethod(cls, sel_registerName("temporaryDirectory"), (IMP)om_fm_temporaryDirectory, "@@:");
}

/* ── NSString legacy macOS percent-escape compat (Word MRU mso99 PlaceItemParser) ── */
static NSString *om_str_addingPercentEscapes(id self, SEL _cmd, NSUInteger encoding) {
    (void)_cmd; (void)encoding;
    NSString *s = (NSString *)self;
    if (!s) return nil;
    if ([s respondsToSelector:@selector(stringByAddingPercentEncodingWithAllowedCharacters:)]) {
        NSCharacterSet *allowed = [NSCharacterSet URLFragmentAllowedCharacterSet];
        NSString *res = ((NSString *(*)(id, SEL, id))objc_msgSend)(
            s, @selector(stringByAddingPercentEncodingWithAllowedCharacters:), allowed);
        if (res) return res;
    }
    const char *utf8 = [s UTF8String];
    if (!utf8) return s;
    NSMutableString *out = [NSMutableString stringWithCapacity:strlen(utf8) * 3];
    static const char hex[] = "0123456789ABCDEF";
    for (const unsigned char *p = (const unsigned char *)utf8; *p; p++) {
        unsigned char c = *p;
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
            c == '-' || c == '_' || c == '.' || c == '~' || c == '/' || c == ':') {
            [out appendFormat:@"%c", (char)c];
        } else {
            [out appendFormat:@"%%%c%c", hex[c >> 4], hex[c & 0xF]];
        }
    }
    return out;
}
static NSString *om_str_replacingPercentEscapes(id self, SEL _cmd, NSUInteger encoding) {
    (void)_cmd; (void)encoding;
    NSString *s = (NSString *)self;
    if (!s) return nil;
    if ([s respondsToSelector:@selector(stringByRemovingPercentEncoding)]) {
        NSString *res = ((NSString *(*)(id, SEL))objc_msgSend)(s, @selector(stringByRemovingPercentEncoding));
        if (res) return res;
    }
    return s;
}
__attribute__((constructor))
static void om_install_string_percent_compat(void) {
    Class cls = objc_getClass("NSString");
    if (!cls) return;
    class_addMethod(cls, sel_registerName("stringByAddingPercentEscapesUsingEncoding:"), (IMP)om_str_addingPercentEscapes, "@@:Q");
    class_addMethod(cls, sel_registerName("stringByReplacingPercentEscapesUsingEncoding:"), (IMP)om_str_replacingPercentEscapes, "@@:Q");
}

/* ── NSBitmapImageRep copyWithZone: deep-copy fix (PureDarwin AppKit inherits shallow NSCopyObject -> double-free in dealloc) ── */
static id om_bitmaprep_copyWithZone(id self, SEL _cmd, NSZone *zone) {
    struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
    id copy = ((id (*)(struct objc_super *, SEL, NSZone *))objc_msgSendSuper)(&sup, _cmd, zone);
    if (!copy || copy == self) return copy;

    Class bmCls = objc_getClass("NSBitmapImageRep");
    Ivar ivPlanes = class_getInstanceVariable(bmCls, "_bitmapPlanes");
    Ivar ivFree = class_getInstanceVariable(bmCls, "_freeWhenDone");
    Ivar ivCGImg = class_getInstanceVariable(bmCls, "_cgImage");

    if (ivCGImg) {
        CGImageRef *cgPtr = (CGImageRef *)((uint8_t *)copy + ivar_getOffset(ivCGImg));
        if (*cgPtr) {
            CGImageRetain(*cgPtr);
        }
    }
    if (ivPlanes) {
        unsigned char ***planesField = (unsigned char ***)((uint8_t *)copy + ivar_getOffset(ivPlanes));
        unsigned char **origPlanes = *planesField;
        if (origPlanes) {
            NSInteger numPlanes = 1;
            if ([self respondsToSelector:@selector(numberOfPlanes)]) {
                numPlanes = ((NSInteger (*)(id, SEL))objc_msgSend)(self, @selector(numberOfPlanes));
                if (numPlanes < 1) numPlanes = 1;
            }
            BOOL freeWhenDone = NO;
            if (ivFree) {
                freeWhenDone = *(BOOL *)((uint8_t *)copy + ivar_getOffset(ivFree));
            }
            NSInteger bytesPerPlane = 0;
            if (freeWhenDone && [self respondsToSelector:@selector(bytesPerPlane)]) {
                bytesPerPlane = ((NSInteger (*)(id, SEL))objc_msgSend)(self, @selector(bytesPerPlane));
            }
            unsigned char **newPlanes = (unsigned char **)calloc((size_t)numPlanes, sizeof(unsigned char *));
            if (newPlanes) {
                for (NSInteger i = 0; i < numPlanes; i++) {
                    if (origPlanes[i]) {
                        if (freeWhenDone && bytesPerPlane > 0) {
                            unsigned char *buf = (unsigned char *)malloc((size_t)bytesPerPlane);
                            if (buf) {
                                memcpy(buf, origPlanes[i], (size_t)bytesPerPlane);
                            }
                            newPlanes[i] = buf;
                        } else {
                            newPlanes[i] = origPlanes[i];
                        }
                    }
                }
            }
            *planesField = newPlanes;
            if (freeWhenDone && bytesPerPlane <= 0 && ivFree) {
                /* Couldn't determine plane size to deep-copy; don't double-free caller's planes */
                *(BOOL *)((uint8_t *)copy + ivar_getOffset(ivFree)) = NO;
            }
        }
    }
    return copy;
}
__attribute__((constructor))
static void om_install_bitmaprep_copy_fix(void) {
    Class cls = objc_getClass("NSBitmapImageRep");
    if (!cls) return;
    /* Add directly on NSBitmapImageRep (only if not already overridden on NSBitmapImageRep itself) */
    class_addMethod(cls, sel_registerName("copyWithZone:"), (IMP)om_bitmaprep_copyWithZone, "@@:^{_NSZone=}");
}

/* ── NSStackView & NSSplitView AutoLayout collapse fix (Word 16.106 WDWindow / CocoaUI) ──
 * PureDarwin's -[NSStackView _wantedSize:] caches initial {0,0} frames in _naturalSizes for
 * AutoLayout subviews and centers them at x=W/2 with 0x0 size (collapsing Word's Ribbon,
 * BusinessBar, and CUISplitViewContainerView/WDFlipView/ASInternalDocumentLayer to 0x0),
 * and leaves placeholder 10000/10002 heights unclamped.
 *
 * Uses proper @interface declarations so Clang emits objc_msgSend_stret for CGRect/CGSize/NSEdgeInsets on x86_64.
 */
typedef struct {
    CGFloat top;
    CGFloat left;
    CGFloat bottom;
    CGFloat right;
} OM_EdgeInsets;

@interface NSObject (OMStackLayoutDecl)
- (CGRect)om_frame;
- (CGRect)om_bounds;
- (void)om_setFrame:(CGRect)f;
- (CGSize)om_intrinsicContentSize;
- (OM_EdgeInsets)om_edgeInsets;
- (NSArray *)om_arrangedSubviews;
- (NSArray *)om_subviews;
- (BOOL)om_isHidden;
- (BOOL)om_isFlipped;
- (NSInteger)om_orientation;
- (CGFloat)om_spacing;
- (BOOL)om_isVertical;
- (CGFloat)om_dividerThickness;
- (void)om_setNeedsLayout:(BOOL)flag;
- (void)om_setNeedsDisplay:(BOOL)flag;
- (void)om_layoutSubtreeIfNeeded;
@end

static inline CGRect om_view_frame(id v) {
    return ((CGRect (*)(id, SEL))objc_msgSend_stret)(v, @selector(frame));
}
static inline CGRect om_view_bounds(id v) {
    return ((CGRect (*)(id, SEL))objc_msgSend_stret)(v, @selector(bounds));
}
static inline void om_view_setFrame(id v, CGRect f) {
    ((void (*)(id, SEL, CGRect))objc_msgSend)(v, @selector(setFrame:), f);
}
static inline CGSize om_view_intrinsicSize(id v) {
    if (![v respondsToSelector:@selector(intrinsicContentSize)]) return CGSizeMake(-1.0, -1.0);
    return ((CGSize (*)(id, SEL))objc_msgSend)(v, @selector(intrinsicContentSize));
}
static inline OM_EdgeInsets om_stack_edgeInsets(id v) {
    OM_EdgeInsets z = {0, 0, 0, 0};
    if (![v respondsToSelector:@selector(edgeInsets)]) return z;
    return ((OM_EdgeInsets (*)(id, SEL))objc_msgSend_stret)(v, @selector(edgeInsets));
}
static inline BOOL om_is_sane_dim(CGFloat d) {
    return isfinite(d) && d > 2.0 && d < 9000.0;
}
static inline BOOL om_is_collapsed_or_bogus(CGRect f) {
    return !isfinite(f.size.width) || !isfinite(f.size.height) ||
           f.size.width <= 2.0 || f.size.height <= 2.0 ||
           f.size.width >= 9000.0 || f.size.height >= 9000.0;
}

/* Estimate a reasonable natural height for a collapsed vertical container (e.g. Word's Toolbar+Ribbon stack). */
static CGFloat om_estimate_collapsed_height(id v, int depth, CGFloat maxH) {
    if (!v || depth > 5) return 0.0;
    CGRect f = om_view_frame(v);
    if (om_is_sane_dim(f.size.height) && f.size.height <= maxH) {
        return f.size.height;
    }
    CGSize intr = om_view_intrinsicSize(v);
    if (om_is_sane_dim(intr.height) && intr.height <= maxH) {
        return intr.height;
    }
    const char *cname = class_getName(object_getClass(v));
    if (cname) {
        if (strstr(cname, "ToolbarView") != NULL) return 38.0;
        if (strstr(cname, "RibbonTabBar") != NULL) return 28.0;
        if (strstr(cname, "StatusBar") != NULL) return 22.0;
    }
    if (![v respondsToSelector:@selector(subviews)]) return 0.0;
    NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(v, @selector(subviews));
    if (!subs || [subs count] == 0) return 0.0;
    BOOL isStack = [v isKindOfClass:objc_getClass("NSStackView")];
    CGFloat sum = 0.0;
    CGFloat mx = 0.0;
    for (id sub in subs) {
        if ([sub respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(sub, @selector(isHidden))) {
            continue;
        }
        CGFloat sh = om_estimate_collapsed_height(sub, depth + 1, maxH);
        if (sh > 0.0) {
            sum += sh;
            if (sh > mx) mx = sh;
        }
    }
    CGFloat est = isStack ? sum : (sum > mx && sum <= maxH ? sum : mx);
    if (est > maxH) est = maxH;
    return est;
}

static IMP gOrigStackViewArrange = NULL;
static IMP gOrigSplitViewAdjustSubviews = NULL;
static int gOMStackLayoutDepth = 0;
static int gOMSplitLayoutDepth = 0;

static void om_stackview_arrange(id self, SEL _cmd) {
    if (gOrigStackViewArrange) {
        ((void (*)(id, SEL))gOrigStackViewArrange)(self, _cmd);
    }
    if (gOMStackLayoutDepth > 6) return;

    CGRect b = om_view_bounds(self);
    if (!om_is_sane_dim(b.size.width) || !om_is_sane_dim(b.size.height)) return;

    NSArray *arranged = nil;
    if ([self respondsToSelector:@selector(arrangedSubviews)]) {
        arranged = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(arrangedSubviews));
    }
    if (!arranged || [arranged count] == 0) {
        if ([self respondsToSelector:@selector(subviews)]) {
            arranged = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(subviews));
        }
    }
    if (!arranged || [arranged count] == 0) return;

    /* Collect visible children and check if ANY child is collapsed or has bogus >9000 dimensions. */
    NSMutableArray *vis = [NSMutableArray arrayWithCapacity:[arranged count]];
    BOOL needsFix = NO;
    for (id v in arranged) {
        if ([v respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(isHidden))) {
            continue;
        }
        [vis addObject:v];
        CGRect f = om_view_frame(v);
        if (om_is_collapsed_or_bogus(f)) {
            needsFix = YES;
        }
    }
    NSUInteger n = [vis count];
    if (n == 0 || !needsFix) return;

    OM_EdgeInsets ins = om_stack_edgeInsets(self);
    if (!isfinite(ins.top) || ins.top < 0 || ins.top > b.size.height * 0.5) ins.top = 0;
    if (!isfinite(ins.bottom) || ins.bottom < 0 || ins.bottom > b.size.height * 0.5) ins.bottom = 0;
    if (!isfinite(ins.left) || ins.left < 0 || ins.left > b.size.width * 0.5) ins.left = 0;
    if (!isfinite(ins.right) || ins.right < 0 || ins.right > b.size.width * 0.5) ins.right = 0;

    CGFloat availW = b.size.width - ins.left - ins.right;
    CGFloat availH = b.size.height - ins.top - ins.bottom;
    if (availW <= 2.0 || availH <= 2.0) return;

    CGFloat spacing = 0.0;
    if ([self respondsToSelector:@selector(spacing)]) {
        spacing = ((CGFloat (*)(id, SEL))objc_msgSend)(self, @selector(spacing));
        if (!isfinite(spacing) || spacing < 0.0 || spacing > 64.0) spacing = 0.0;
    }
    NSInteger orient = 0; /* 0 = Horizontal, 1 = Vertical */
    if ([self respondsToSelector:@selector(orientation)]) {
        orient = ((NSInteger (*)(id, SEL))objc_msgSend)(self, @selector(orientation));
    }
    BOOL flipped = NO;
    if ([self respondsToSelector:@selector(isFlipped)]) {
        flipped = ((BOOL (*)(id, SEL))objc_msgSend)(self, @selector(isFlipped));
    }

    gOMStackLayoutDepth++;

    if (orient == 1) {
        /* Vertical NSStackView: stretch cross-axis width to availW, keep sane fixed heights,
         * estimate collapsed header/ribbon/bar heights, and give remaining height to flexible views. */
        CGFloat *heights = (CGFloat *)calloc(n, sizeof(CGFloat));
        BOOL *isFlex = (BOOL *)calloc(n, sizeof(BOOL));
        if (heights && isFlex) {
            CGFloat fixedSum = 0.0;
            NSUInteger flexCount = 0;
            CGFloat maxEst = availH * 0.35;
            if (maxEst < 48.0) maxEst = availH * 0.5;

            for (NSUInteger i = 0; i < n; i++) {
                id v = [vis objectAtIndex:i];
                CGRect f = om_view_frame(v);
                const char *cname = class_getName(object_getClass(v));
                BOOL looksMainContent = (cname && (strstr(cname, "SplitViewContainer") != NULL ||
                                                   strstr(cname, "SplitView") != NULL ||
                                                   strstr(cname, "ScrollView") != NULL ||
                                                   strstr(cname, "Document") != NULL));
                if (!looksMainContent && om_is_sane_dim(f.size.height) && f.size.height < availH * 0.85) {
                    heights[i] = f.size.height;
                    fixedSum += heights[i];
                } else if (!looksMainContent) {
                    CGFloat est = om_estimate_collapsed_height(v, 0, maxEst);
                    if (om_is_sane_dim(est)) {
                        heights[i] = est;
                        fixedSum += est;
                    } else {
                        isFlex[i] = YES;
                        flexCount++;
                    }
                } else {
                    isFlex[i] = YES;
                    flexCount++;
                }
            }

            CGFloat totalSpacing = (n > 1) ? spacing * (CGFloat)(n - 1) : 0.0;
            CGFloat remH = availH - fixedSum - totalSpacing;
            if (remH < 0.0) remH = 0.0;
            if (flexCount > 0) {
                CGFloat each = floor(remH / (CGFloat)flexCount);
                if (each < 1.0 && availH > 0.0) each = floor(availH / (CGFloat)n);
                for (NSUInteger i = 0; i < n; i++) {
                    if (isFlex[i]) heights[i] = each;
                }
            }

            CGFloat cursorY = flipped ? ins.top : (b.size.height - ins.top);
            for (NSUInteger i = 0; i < n; i++) {
                id v = [vis objectAtIndex:i];
                CGFloat h = heights[i];
                if (!isfinite(h) || h < 0.0) h = 0.0;
                CGFloat y = flipped ? cursorY : (cursorY - h);
                CGRect nf = CGRectMake(ins.left, y, availW, h);
                om_view_setFrame(v, nf);
                if ([v respondsToSelector:@selector(setNeedsLayout:)]) {
                    ((void (*)(id, SEL, BOOL))objc_msgSend)(v, @selector(setNeedsLayout:), YES);
                }
                if ([v respondsToSelector:@selector(setNeedsDisplay:)]) {
                    ((void (*)(id, SEL, BOOL))objc_msgSend)(v, @selector(setNeedsDisplay:), YES);
                }
                if (flipped) cursorY += h + spacing;
                else cursorY -= (h + spacing);
            }
        }
        free(heights);
        free(isFlex);
    } else {
        /* Horizontal NSStackView: clamp bogus heights, fill cross-axis height if collapsed, distribute flexible widths. */
        CGFloat *widths = (CGFloat *)calloc(n, sizeof(CGFloat));
        BOOL *isFlex = (BOOL *)calloc(n, sizeof(BOOL));
        if (widths && isFlex) {
            CGFloat fixedSum = 0.0;
            NSUInteger flexCount = 0;
            for (NSUInteger i = 0; i < n; i++) {
                id v = [vis objectAtIndex:i];
                CGRect f = om_view_frame(v);
                CGSize intr = om_view_intrinsicSize(v);
                if (om_is_sane_dim(f.size.width) && f.size.width < availW) {
                    widths[i] = f.size.width;
                    fixedSum += widths[i];
                } else if (om_is_sane_dim(intr.width) && intr.width < availW) {
                    widths[i] = intr.width;
                    fixedSum += widths[i];
                } else {
                    isFlex[i] = YES;
                    flexCount++;
                }
            }
            CGFloat totalSpacing = (n > 1) ? spacing * (CGFloat)(n - 1) : 0.0;
            CGFloat remW = availW - fixedSum - totalSpacing;
            if (remW < 0.0) remW = 0.0;
            if (flexCount > 0) {
                CGFloat each = floor(remW / (CGFloat)flexCount);
                if (each < 1.0 && availW > 0.0) each = floor(availW / (CGFloat)n);
                for (NSUInteger i = 0; i < n; i++) {
                    if (isFlex[i]) widths[i] = each;
                }
            }
            CGFloat cursorX = ins.left;
            for (NSUInteger i = 0; i < n; i++) {
                id v = [vis objectAtIndex:i];
                CGRect f = om_view_frame(v);
                CGFloat h = om_is_sane_dim(f.size.height) && f.size.height <= availH ? f.size.height : availH;
                CGFloat y = ins.bottom + floor((availH - h) * 0.5);
                CGRect nf = CGRectMake(cursorX, y, widths[i], h);
                om_view_setFrame(v, nf);
                if ([v respondsToSelector:@selector(setNeedsDisplay:)]) {
                    ((void (*)(id, SEL, BOOL))objc_msgSend)(v, @selector(setNeedsDisplay:), YES);
                }
                cursorX += widths[i] + spacing;
            }
        }
        free(widths);
        free(isFlex);
    }

    gOMStackLayoutDepth--;
}

/* NSSplitView safety post-pass: if a visible NSSplitView has positive bounds but ALL its visible
 * subviews collapsed to 0x0 (e.g. CUITaskPaneSplitView / WDSplitView / WDDocumentSplitView),
 * expand visible subviews to fill bounds cleanly. */
static void om_splitview_adjustSubviews(id self, SEL _cmd) {
    if (gOrigSplitViewAdjustSubviews) {
        ((void (*)(id, SEL))gOrigSplitViewAdjustSubviews)(self, _cmd);
    }
    if (gOMSplitLayoutDepth > 6) return;

    CGRect b = om_view_bounds(self);
    if (!om_is_sane_dim(b.size.width) || !om_is_sane_dim(b.size.height)) return;
    if (![self respondsToSelector:@selector(subviews)]) return;
    NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(subviews));
    if (!subs || [subs count] == 0) return;

    NSMutableArray *vis = [NSMutableArray arrayWithCapacity:[subs count]];
    BOOL allCollapsed = YES;
    BOOL anyBogus = NO;
    for (id v in subs) {
        if ([v respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(isHidden))) {
            continue;
        }
        [vis addObject:v];
        CGRect f = om_view_frame(v);
        if (!isfinite(f.origin.x) || !isfinite(f.origin.y) ||
            !isfinite(f.size.width) || !isfinite(f.size.height) ||
            om_is_collapsed_or_bogus(f)) {
            anyBogus = YES;
        }
        if (om_is_sane_dim(f.size.width) && om_is_sane_dim(f.size.height)) {
            allCollapsed = NO;
        }
    }
    NSUInteger n = [vis count];
    if (n == 0 || (!allCollapsed && !anyBogus)) return;

    BOOL isVert = YES;
    if ([self respondsToSelector:@selector(isVertical)]) {
        isVert = ((BOOL (*)(id, SEL))objc_msgSend)(self, @selector(isVertical));
    }
    CGFloat div = 1.0;
    if ([self respondsToSelector:@selector(dividerThickness)]) {
        div = ((CGFloat (*)(id, SEL))objc_msgSend)(self, @selector(dividerThickness));
        if (!isfinite(div) || div < 0.0 || div > 16.0) div = 1.0;
    }

    gOMSplitLayoutDepth++;
    if (isVert) {
        CGFloat availW = b.size.width - div * (CGFloat)(n > 1 ? n - 1 : 0);
        if (availW < 1.0) availW = b.size.width;
        CGFloat eachW = floor(availW / (CGFloat)n);
        CGFloat x = 0.0;
        for (NSUInteger i = 0; i < n; i++) {
            id v = [vis objectAtIndex:i];
            CGFloat w = (i == n - 1) ? (b.size.width - x) : eachW;
            if (w < 1.0) w = 1.0;
            om_view_setFrame(v, CGRectMake(x, 0.0, w, b.size.height));
            if ([v respondsToSelector:@selector(setNeedsDisplay:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(v, @selector(setNeedsDisplay:), YES);
            }
            x += w + div;
        }
    } else {
        CGFloat availH = b.size.height - div * (CGFloat)(n > 1 ? n - 1 : 0);
        if (availH < 1.0) availH = b.size.height;
        CGFloat eachH = floor(availH / (CGFloat)n);
        CGFloat y = 0.0;
        for (NSUInteger i = 0; i < n; i++) {
            id v = [vis objectAtIndex:i];
            CGFloat h = (i == n - 1) ? (b.size.height - y) : eachH;
            if (h < 1.0) h = 1.0;
            om_view_setFrame(v, CGRectMake(0.0, y, b.size.width, h));
            if ([v respondsToSelector:@selector(setNeedsDisplay:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(v, @selector(setNeedsDisplay:), YES);
            }
            y += h + div;
        }
    }
    gOMSplitLayoutDepth--;
}

__attribute__((constructor))
static void om_install_stack_and_split_layout_fix(void) {
    Class stackCls = objc_getClass("NSStackView");
    if (stackCls) {
        Method m = class_getInstanceMethod(stackCls, sel_registerName("_arrange"));
        if (m) {
            gOrigStackViewArrange = method_setImplementation(m, (IMP)om_stackview_arrange);
        }
    }
    Class splitCls = objc_getClass("NSSplitView");
    if (splitCls) {
        Method m = class_getInstanceMethod(splitCls, sel_registerName("adjustSubviews"));
        if (m) {
            gOrigSplitViewAdjustSubviews = method_setImplementation(m, (IMP)om_splitview_adjustSubviews);
        }
    }
    fprintf(stderr, "[OpenMac] Installed NSStackView & NSSplitView layout collapse fix\n");
}

/* ── CALayer struct-subfield KVC fix (Word 16.106 mso40ui AirSpace) ──
 * PureDarwin's CALayer inherits NSObject(NSKeyValueCoding), which cannot traverse struct subfields
 * like "bounds.size.width", "position.x", "transform.scale.x", "transform.rotation.z", etc.
 * Declaring proper @interface prototypes ensures Clang emits objc_msgSend_stret for CGRect (32 B)
 * and OM_CATransform3D (128 B) on x86_64 macOS, and objc_msgSend (xmm0/xmm1) for CGPoint/CGSize (16 B).
 */

@interface NSObject (OMCALayerKVCAPI)
- (CGRect)bounds;
- (void)setBounds:(CGRect)r;
- (CGRect)frame;
- (void)setFrame:(CGRect)r;
- (CGPoint)position;
- (void)setPosition:(CGPoint)p;
- (CGPoint)anchorPoint;
- (void)setAnchorPoint:(CGPoint)p;
- (CGSize)shadowOffset;
- (void)setShadowOffset:(CGSize)s;
- (CGRect)contentsRect;
- (void)setContentsRect:(CGRect)r;
- (CGRect)contentsCenter;
- (void)setContentsCenter:(CGRect)r;
- (OM_CATransform3D)transform;
- (void)setTransform:(OM_CATransform3D)t;
- (OM_CATransform3D)sublayerTransform;
- (void)setSublayerTransform:(OM_CATransform3D)t;
@end

static inline double om_kvc_double(id val) {
    if (!val) return 0.0;
    if ([val respondsToSelector:@selector(doubleValue)]) {
        double d = [val doubleValue];
        return isfinite(d) ? d : 0.0;
    }
    return 0.0;
}

/* Decompose / update 4x4 CATransform3D for CoreAnimation transform.{scale,rotation,translation}[.{x,y,z}] */
static BOOL om_t3d_get_subfield(OM_CATransform3D t, const char *sub, id *outVal) {
    double sx = sqrt(t.m11*t.m11 + t.m12*t.m12 + t.m13*t.m13);
    double sy = sqrt(t.m21*t.m21 + t.m22*t.m22 + t.m23*t.m23);
    double sz = sqrt(t.m31*t.m31 + t.m32*t.m32 + t.m33*t.m33);
    if (strcmp(sub, "scale") == 0) {
        *outVal = [NSNumber numberWithDouble:(sx + sy + sz) / 3.0];
        return YES;
    }
    if (strcmp(sub, "scale.x") == 0) { *outVal = [NSNumber numberWithDouble:sx]; return YES; }
    if (strcmp(sub, "scale.y") == 0) { *outVal = [NSNumber numberWithDouble:sy]; return YES; }
    if (strcmp(sub, "scale.z") == 0) { *outVal = [NSNumber numberWithDouble:sz]; return YES; }
    if (strcmp(sub, "translation") == 0) {
        *outVal = [NSValue valueWithSize:NSMakeSize(t.m41, t.m42)];
        return YES;
    }
    if (strcmp(sub, "translation.x") == 0) { *outVal = [NSNumber numberWithDouble:t.m41]; return YES; }
    if (strcmp(sub, "translation.y") == 0) { *outVal = [NSNumber numberWithDouble:t.m42]; return YES; }
    if (strcmp(sub, "translation.z") == 0) { *outVal = [NSNumber numberWithDouble:t.m43]; return YES; }
    if (strcmp(sub, "rotation") == 0 || strcmp(sub, "rotation.z") == 0) {
        *outVal = [NSNumber numberWithDouble:atan2(t.m12, t.m11)];
        return YES;
    }
    if (strcmp(sub, "rotation.x") == 0) {
        *outVal = [NSNumber numberWithDouble:atan2(t.m23, t.m33)];
        return YES;
    }
    if (strcmp(sub, "rotation.y") == 0) {
        *outVal = [NSNumber numberWithDouble:atan2(-t.m13, sqrt(t.m23*t.m23 + t.m33*t.m33))];
        return YES;
    }
    return NO;
}

static BOOL om_t3d_set_subfield(OM_CATransform3D *t, const char *sub, id val) {
    if (strcmp(sub, "translation") == 0) {
        if (val && [val isKindOfClass:[NSValue class]]) {
            NSSize sz = [val sizeValue];
            t->m41 = isfinite(sz.width) ? sz.width : 0.0;
            t->m42 = isfinite(sz.height) ? sz.height : 0.0;
        }
        return YES;
    }
    double d = om_kvc_double(val);
    if (strcmp(sub, "translation.x") == 0) { t->m41 = d; return YES; }
    if (strcmp(sub, "translation.y") == 0) { t->m42 = d; return YES; }
    if (strcmp(sub, "translation.z") == 0) { t->m43 = d; return YES; }

    double sx = sqrt(t->m11*t->m11 + t->m12*t->m12 + t->m13*t->m13);
    double sy = sqrt(t->m21*t->m21 + t->m22*t->m22 + t->m23*t->m23);
    double sz = sqrt(t->m31*t->m31 + t->m32*t->m32 + t->m33*t->m33);

    if (strcmp(sub, "scale") == 0) {
        double fx = (sx > 1e-6) ? (d / sx) : d;
        double fy = (sy > 1e-6) ? (d / sy) : d;
        double fz = (sz > 1e-6) ? (d / sz) : d;
        if (sx > 1e-6) { t->m11 *= fx; t->m12 *= fx; t->m13 *= fx; } else { t->m11 = d; t->m12 = 0; t->m13 = 0; }
        if (sy > 1e-6) { t->m21 *= fy; t->m22 *= fy; t->m23 *= fy; } else { t->m21 = 0; t->m22 = d; t->m23 = 0; }
        if (sz > 1e-6) { t->m31 *= fz; t->m32 *= fz; t->m33 *= fz; } else { t->m31 = 0; t->m32 = 0; t->m33 = d; }
        return YES;
    }
    if (strcmp(sub, "scale.x") == 0) {
        if (sx > 1e-6) { double f = d / sx; t->m11 *= f; t->m12 *= f; t->m13 *= f; }
        else { t->m11 = d; t->m12 = 0; t->m13 = 0; }
        return YES;
    }
    if (strcmp(sub, "scale.y") == 0) {
        if (sy > 1e-6) { double f = d / sy; t->m21 *= f; t->m22 *= f; t->m23 *= f; }
        else { t->m21 = 0; t->m22 = d; t->m23 = 0; }
        return YES;
    }
    if (strcmp(sub, "scale.z") == 0) {
        if (sz > 1e-6) { double f = d / sz; t->m31 *= f; t->m32 *= f; t->m33 *= f; }
        else { t->m31 = 0; t->m32 = 0; t->m33 = d; }
        return YES;
    }
    if (strcmp(sub, "rotation") == 0 || strcmp(sub, "rotation.z") == 0) {
        double c = cos(d), s = sin(d);
        double curSx = (sx > 1e-6) ? sx : 1.0;
        double curSy = (sy > 1e-6) ? sy : 1.0;
        t->m11 =  c * curSx; t->m12 = s * curSx; t->m13 = 0.0;
        t->m21 = -s * curSy; t->m22 = c * curSy; t->m23 = 0.0;
        return YES;
    }
    if (strcmp(sub, "rotation.x") == 0) {
        double c = cos(d), s = sin(d);
        double curSy = (sy > 1e-6) ? sy : 1.0;
        double curSz = (sz > 1e-6) ? sz : 1.0;
        t->m22 =  c * curSy; t->m23 = s * curSy;
        t->m32 = -s * curSz; t->m33 = c * curSz;
        return YES;
    }
    if (strcmp(sub, "rotation.y") == 0) {
        double c = cos(d), s = sin(d);
        double curSx = (sx > 1e-6) ? sx : 1.0;
        double curSz = (sz > 1e-6) ? sz : 1.0;
        t->m11 =  c * curSx; t->m13 = -s * curSx;
        t->m31 =  s * curSz; t->m33 =  c * curSz;
        return YES;
    }
    return NO;
}

static BOOL om_rect_get_subfield(CGRect r, const char *sub, id *outVal) {
    if (strcmp(sub, "origin.x") == 0)    { *outVal = [NSNumber numberWithDouble:r.origin.x]; return YES; }
    if (strcmp(sub, "origin.y") == 0)    { *outVal = [NSNumber numberWithDouble:r.origin.y]; return YES; }
    if (strcmp(sub, "size.width") == 0)  { *outVal = [NSNumber numberWithDouble:r.size.width]; return YES; }
    if (strcmp(sub, "size.height") == 0) { *outVal = [NSNumber numberWithDouble:r.size.height]; return YES; }
    if (strcmp(sub, "origin") == 0)      { *outVal = [NSValue valueWithPoint:NSMakePoint(r.origin.x, r.origin.y)]; return YES; }
    if (strcmp(sub, "size") == 0)        { *outVal = [NSValue valueWithSize:NSMakeSize(r.size.width, r.size.height)]; return YES; }
    return NO;
}

static BOOL om_rect_set_subfield(CGRect *r, const char *sub, id val) {
    if (strcmp(sub, "origin.x") == 0)    { r->origin.x = om_kvc_double(val); return YES; }
    if (strcmp(sub, "origin.y") == 0)    { r->origin.y = om_kvc_double(val); return YES; }
    if (strcmp(sub, "size.width") == 0)  { r->size.width = om_kvc_double(val); return YES; }
    if (strcmp(sub, "size.height") == 0) { r->size.height = om_kvc_double(val); return YES; }
    if (strcmp(sub, "origin") == 0) {
        if (val && [val isKindOfClass:[NSValue class]]) {
            NSPoint p = [val pointValue];
            r->origin.x = isfinite(p.x) ? p.x : 0.0;
            r->origin.y = isfinite(p.y) ? p.y : 0.0;
        }
        return YES;
    }
    if (strcmp(sub, "size") == 0) {
        if (val && [val isKindOfClass:[NSValue class]]) {
            NSSize s = [val sizeValue];
            r->size.width = isfinite(s.width) ? s.width : 0.0;
            r->size.height = isfinite(s.height) ? s.height : 0.0;
        }
        return YES;
    }
    return NO;
}

static IMP gOrigCALayerSetValueForKeyPath = NULL;
static IMP gOrigCALayerValueForKeyPath = NULL;
static BOOL gOMCALayerKVCFirstHitLogged = NO;

static void om_calayer_setValueForKeyPath(id self, SEL _cmd, id value, NSString *keyPath) {
    if (keyPath && [keyPath isKindOfClass:[NSString class]]) {
        const char *kp = [keyPath UTF8String];
        if (kp && strchr(kp, '.') != NULL) {
            BOOL handled = NO;
            if (strncmp(kp, "bounds.", 7) == 0 && [self respondsToSelector:@selector(bounds)] && [self respondsToSelector:@selector(setBounds:)]) {
                CGRect r = [self bounds];
                if (om_rect_set_subfield(&r, kp + 7, value)) { [self setBounds:r]; handled = YES; }
            } else if (strncmp(kp, "frame.", 6) == 0 && [self respondsToSelector:@selector(frame)] && [self respondsToSelector:@selector(setFrame:)]) {
                CGRect r = [self frame];
                if (om_rect_set_subfield(&r, kp + 6, value)) { [self setFrame:r]; handled = YES; }
            } else if (strncmp(kp, "contentsRect.", 13) == 0 && [self respondsToSelector:@selector(contentsRect)] && [self respondsToSelector:@selector(setContentsRect:)]) {
                CGRect r = [self contentsRect];
                if (om_rect_set_subfield(&r, kp + 13, value)) { [self setContentsRect:r]; handled = YES; }
            } else if (strncmp(kp, "contentsCenter.", 15) == 0 && [self respondsToSelector:@selector(contentsCenter)] && [self respondsToSelector:@selector(setContentsCenter:)]) {
                CGRect r = [self contentsCenter];
                if (om_rect_set_subfield(&r, kp + 15, value)) { [self setContentsCenter:r]; handled = YES; }
            } else if (strncmp(kp, "position.", 9) == 0 && [self respondsToSelector:@selector(position)] && [self respondsToSelector:@selector(setPosition:)]) {
                CGPoint p = [self position];
                if (strcmp(kp + 9, "x") == 0)      { p.x = om_kvc_double(value); [self setPosition:p]; handled = YES; }
                else if (strcmp(kp + 9, "y") == 0) { p.y = om_kvc_double(value); [self setPosition:p]; handled = YES; }
            } else if (strncmp(kp, "anchorPoint.", 12) == 0 && [self respondsToSelector:@selector(anchorPoint)] && [self respondsToSelector:@selector(setAnchorPoint:)]) {
                CGPoint p = [self anchorPoint];
                if (strcmp(kp + 12, "x") == 0)      { p.x = om_kvc_double(value); [self setAnchorPoint:p]; handled = YES; }
                else if (strcmp(kp + 12, "y") == 0) { p.y = om_kvc_double(value); [self setAnchorPoint:p]; handled = YES; }
            } else if (strncmp(kp, "shadowOffset.", 13) == 0 && [self respondsToSelector:@selector(shadowOffset)] && [self respondsToSelector:@selector(setShadowOffset:)]) {
                CGSize s = [self shadowOffset];
                if (strcmp(kp + 13, "width") == 0)       { s.width = om_kvc_double(value); [self setShadowOffset:s]; handled = YES; }
                else if (strcmp(kp + 13, "height") == 0) { s.height = om_kvc_double(value); [self setShadowOffset:s]; handled = YES; }
            } else if (strncmp(kp, "transform.", 10) == 0 && [self respondsToSelector:@selector(transform)] && [self respondsToSelector:@selector(setTransform:)]) {
                OM_CATransform3D t = [self transform];
                if (om_t3d_set_subfield(&t, kp + 10, value)) { [self setTransform:t]; handled = YES; }
            } else if (strncmp(kp, "sublayerTransform.", 18) == 0 && [self respondsToSelector:@selector(sublayerTransform)] && [self respondsToSelector:@selector(setSublayerTransform:)]) {
                OM_CATransform3D t = [self sublayerTransform];
                if (om_t3d_set_subfield(&t, kp + 18, value)) { [self setSublayerTransform:t]; handled = YES; }
            }
            if (handled) {
                if (!gOMCALayerKVCFirstHitLogged) {
                    gOMCALayerKVCFirstHitLogged = YES;
                    fprintf(stderr, "[OpenMac] CALayer KVC struct-subfield active (first set keyPath=%s)\n", kp);
                }
                return;
            }
        }
    }
    if (gOrigCALayerSetValueForKeyPath) {
        ((void (*)(id, SEL, id, id))gOrigCALayerSetValueForKeyPath)(self, _cmd, value, keyPath);
    } else {
        Class caCls = objc_getClass("CALayer");
        struct objc_super sup = { self, caCls ? class_getSuperclass(caCls) : [NSObject class] };
        ((void (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(&sup, _cmd, value, keyPath);
    }
}

static id om_calayer_valueForKeyPath(id self, SEL _cmd, NSString *keyPath) {
    if (keyPath && [keyPath isKindOfClass:[NSString class]]) {
        const char *kp = [keyPath UTF8String];
        if (kp && strchr(kp, '.') != NULL) {
            id outVal = nil;
            BOOL handled = NO;
            if (strncmp(kp, "bounds.", 7) == 0 && [self respondsToSelector:@selector(bounds)]) {
                handled = om_rect_get_subfield([self bounds], kp + 7, &outVal);
            } else if (strncmp(kp, "frame.", 6) == 0 && [self respondsToSelector:@selector(frame)]) {
                handled = om_rect_get_subfield([self frame], kp + 6, &outVal);
            } else if (strncmp(kp, "contentsRect.", 13) == 0 && [self respondsToSelector:@selector(contentsRect)]) {
                handled = om_rect_get_subfield([self contentsRect], kp + 13, &outVal);
            } else if (strncmp(kp, "contentsCenter.", 15) == 0 && [self respondsToSelector:@selector(contentsCenter)]) {
                handled = om_rect_get_subfield([self contentsCenter], kp + 15, &outVal);
            } else if (strncmp(kp, "position.", 9) == 0 && [self respondsToSelector:@selector(position)]) {
                CGPoint p = [self position];
                if (strcmp(kp + 9, "x") == 0)      { outVal = [NSNumber numberWithDouble:p.x]; handled = YES; }
                else if (strcmp(kp + 9, "y") == 0) { outVal = [NSNumber numberWithDouble:p.y]; handled = YES; }
            } else if (strncmp(kp, "anchorPoint.", 12) == 0 && [self respondsToSelector:@selector(anchorPoint)]) {
                CGPoint p = [self anchorPoint];
                if (strcmp(kp + 12, "x") == 0)      { outVal = [NSNumber numberWithDouble:p.x]; handled = YES; }
                else if (strcmp(kp + 12, "y") == 0) { outVal = [NSNumber numberWithDouble:p.y]; handled = YES; }
            } else if (strncmp(kp, "shadowOffset.", 13) == 0 && [self respondsToSelector:@selector(shadowOffset)]) {
                CGSize s = [self shadowOffset];
                if (strcmp(kp + 13, "width") == 0)       { outVal = [NSNumber numberWithDouble:s.width]; handled = YES; }
                else if (strcmp(kp + 13, "height") == 0) { outVal = [NSNumber numberWithDouble:s.height]; handled = YES; }
            } else if (strncmp(kp, "transform.", 10) == 0 && [self respondsToSelector:@selector(transform)]) {
                handled = om_t3d_get_subfield([self transform], kp + 10, &outVal);
            } else if (strncmp(kp, "sublayerTransform.", 18) == 0 && [self respondsToSelector:@selector(sublayerTransform)]) {
                handled = om_t3d_get_subfield([self sublayerTransform], kp + 18, &outVal);
            }
            if (handled) {
                return outVal;
            }
        }
    }
    if (gOrigCALayerValueForKeyPath) {
        return ((id (*)(id, SEL, id))gOrigCALayerValueForKeyPath)(self, _cmd, keyPath);
    }
    Class caCls = objc_getClass("CALayer");
    struct objc_super sup = { self, caCls ? class_getSuperclass(caCls) : [NSObject class] };
    return ((id (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(&sup, _cmd, keyPath);
}

static BOOL gOMCALayerKVCInstalled = NO;

static void om_try_install_calayer_kvc(void) {
    if (gOMCALayerKVCInstalled) return;
    Class caCls = objc_getClass("CALayer");
    if (!caCls) return;
    gOMCALayerKVCInstalled = YES;

    SEL sSet = sel_registerName("setValue:forKeyPath:");
    if (!class_addMethod(caCls, sSet, (IMP)om_calayer_setValueForKeyPath, "v@:@@")) {
        Method m = class_getInstanceMethod(caCls, sSet);
        if (m) gOrigCALayerSetValueForKeyPath = method_setImplementation(m, (IMP)om_calayer_setValueForKeyPath);
    }
    SEL sGet = sel_registerName("valueForKeyPath:");
    if (!class_addMethod(caCls, sGet, (IMP)om_calayer_valueForKeyPath, "@@:@")) {
        Method m = class_getInstanceMethod(caCls, sGet);
        if (m) gOrigCALayerValueForKeyPath = method_setImplementation(m, (IMP)om_calayer_valueForKeyPath);
    }
    fprintf(stderr, "[OpenMac] Installed CALayer struct-subfield KVC fix\n");
}

__attribute__((constructor))
static void om_install_calayer_kvc_fix(void) {
    om_try_install_calayer_kvc();
}

/* ── NSScrollView Magnification + AirSpace (mso40ui) Batch Selector Fixes ──
 * PureDarwin's NSScrollView(PDMagnification) stubs setAllowsMagnification:/setMaxMagnification:/setMinMagnification:
 * as no-ops and omits maxMagnification, minMagnification, magnifyToFitRect:, setMagnification:centeredAtPoint:,
 * usesPredominantAxisScrolling/setUsesPredominantAxisScrolling:.
 * Also adds genuine missing mso40ui AirSpace selectors on NSView, CALayer, and NSValue(CATransform3DAdditions).
 */
static char kOMScrollAllowsMagKey;
static char kOMScrollMagKey;
static char kOMScrollMaxMagKey;
static char kOMScrollMinMagKey;
static char kOMScrollPredomAxisKey;
static char kOMViewCanDrawSubviewsIntoLayerKey;
static char kOMViewUsesCIFiltersKey;

static BOOL om_scroll_allowsMagnification(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMScrollAllowsMagKey);
    return n ? [n boolValue] : NO;
}
static void om_scroll_setAllowsMagnification(id self, SEL _cmd, BOOL v) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOMScrollAllowsMagKey, [NSNumber numberWithBool:v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGFloat om_scroll_maxMagnification(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMScrollMaxMagKey);
    return n ? (CGFloat)[n doubleValue] : 4.0;
}
static void om_scroll_setMaxMagnification(id self, SEL _cmd, CGFloat v) {
    (void)_cmd;
    if (!isfinite(v) || v <= 0.0) v = 4.0;
    objc_setAssociatedObject(self, &kOMScrollMaxMagKey, [NSNumber numberWithDouble:(double)v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGFloat om_scroll_minMagnification(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMScrollMinMagKey);
    return n ? (CGFloat)[n doubleValue] : 0.25;
}
static void om_scroll_setMinMagnification(id self, SEL _cmd, CGFloat v) {
    (void)_cmd;
    if (!isfinite(v) || v <= 0.0) v = 0.25;
    objc_setAssociatedObject(self, &kOMScrollMinMagKey, [NSNumber numberWithDouble:(double)v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGFloat om_scroll_magnification(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMScrollMagKey);
    return n ? (CGFloat)[n doubleValue] : 1.0;
}
static void om_scroll_setMagnification(id self, SEL _cmd, CGFloat v) {
    (void)_cmd;
    if (!isfinite(v) || v <= 0.0) v = 1.0;
    CGFloat lo = om_scroll_minMagnification(self, _cmd);
    CGFloat hi = om_scroll_maxMagnification(self, _cmd);
    if (lo > hi) { CGFloat tmp = lo; lo = hi; hi = tmp; }
    if (v < lo) v = lo;
    if (v > hi) v = hi;
    objc_setAssociatedObject(self, &kOMScrollMagKey, [NSNumber numberWithDouble:(double)v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void om_scroll_setMagnificationCenteredAtPoint(id self, SEL _cmd, CGFloat mag, NSPoint pt) {
    (void)pt;
    om_scroll_setMagnification(self, _cmd, mag);
}
static void om_scroll_magnifyToFitRect(id self, SEL _cmd, NSRect rect) {
    (void)_cmd;
    if (!isfinite(rect.size.width) || !isfinite(rect.size.height) || rect.size.width <= 0.0 || rect.size.height <= 0.0) {
        return;
    }
    CGRect b = om_view_bounds(self);
    if (b.size.width > 1.0 && b.size.height > 1.0) {
        CGFloat sx = b.size.width / rect.size.width;
        CGFloat sy = b.size.height / rect.size.height;
        CGFloat m = sx < sy ? sx : sy;
        om_scroll_setMagnification(self, _cmd, m);
    }
}
static BOOL om_scroll_usesPredominantAxis(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMScrollPredomAxisKey);
    return n ? [n boolValue] : NO;
}
static void om_scroll_setUsesPredominantAxis(id self, SEL _cmd, BOOL v) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOMScrollPredomAxisKey, [NSNumber numberWithBool:v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

/* NSView AirSpace properties */
static BOOL om_view_canDrawSubviewsIntoLayer(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMViewCanDrawSubviewsIntoLayerKey);
    return n ? [n boolValue] : NO;
}
static void om_view_setCanDrawSubviewsIntoLayer(id self, SEL _cmd, BOOL v) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOMViewCanDrawSubviewsIntoLayerKey, [NSNumber numberWithBool:v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static BOOL om_view_usesCIFilters(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOMViewUsesCIFiltersKey);
    return n ? [n boolValue] : NO;
}
static void om_view_setUsesCIFilters(id self, SEL _cmd, BOOL v) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOMViewUsesCIFiltersKey, [NSNumber numberWithBool:v], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

/* CALayer presentationLayer / modelLayer / convertRect:fromLayer: / convertRect:toLayer: */
static id om_calayer_self_layer(id self, SEL _cmd) {
    (void)_cmd;
    return self;
}
static CGRect om_calayer_convertRect_from(id self, SEL _cmd, CGRect rect, id layer) {
    CGPoint p0 = openmac_layer_convertPoint_from(self, _cmd, rect.origin, layer);
    CGPoint p1 = openmac_layer_convertPoint_from(self, _cmd, CGPointMake(rect.origin.x + rect.size.width, rect.origin.y + rect.size.height), layer);
    CGRect out;
    out.origin.x = p0.x < p1.x ? p0.x : p1.x;
    out.origin.y = p0.y < p1.y ? p0.y : p1.y;
    out.size.width = fabs(p1.x - p0.x);
    out.size.height = fabs(p1.y - p0.y);
    return out;
}
static CGRect om_calayer_convertRect_to(id self, SEL _cmd, CGRect rect, id layer) {
    CGPoint p0 = openmac_layer_convertPoint_to(self, _cmd, rect.origin, layer);
    CGPoint p1 = openmac_layer_convertPoint_to(self, _cmd, CGPointMake(rect.origin.x + rect.size.width, rect.origin.y + rect.size.height), layer);
    CGRect out;
    out.origin.x = p0.x < p1.x ? p0.x : p1.x;
    out.origin.y = p0.y < p1.y ? p0.y : p1.y;
    out.size.width = fabs(p1.x - p0.x);
    out.size.height = fabs(p1.y - p0.y);
    return out;
}
static CGRect om_calayer_convertRect(id self, SEL _cmd, CGRect rect, id layer) {
    return om_calayer_convertRect_from(self, _cmd, rect, layer);
}

/* NSValue(CATransform3DAdditions) */
static OM_CATransform3D om_nsvalue_CATransform3DValue(id self, SEL _cmd) {
    (void)_cmd;
    OM_CATransform3D t = {
        1,0,0,0,
        0,1,0,0,
        0,0,1,0,
        0,0,0,1
    };
    if ([self isKindOfClass:[NSValue class]]) {
        const char *enc = [(NSValue *)self objCType];
        if (enc && strstr(enc, "CATransform3D") != NULL) {
            [(NSValue *)self getValue:&t];
        } else {
            NSUInteger sz = 0;
            if (enc) {
                NSGetSizeAndAlignment(enc, &sz, NULL);
                if (sz == sizeof(OM_CATransform3D)) {
                    [(NSValue *)self getValue:&t];
                }
            }
        }
    }
    return t;
}
static id om_nsvalue_valueWithCATransform3D(id self, SEL _cmd, OM_CATransform3D t) {
    (void)self; (void)_cmd;
    return [NSValue valueWithBytes:&t objCType:@encode(OM_CATransform3D)];
}

static void om_replace_or_add(Class cls, const char *selName, IMP imp, const char *types) {
    if (!cls) return;
    SEL sel = sel_registerName(selName);
    if (!class_addMethod(cls, sel, imp, types)) {
        Method m = class_getInstanceMethod(cls, sel);
        if (m) method_setImplementation(m, imp);
    }
}

__attribute__((constructor))
static void om_install_scrollview_magnification_fix(void) {
    Class svCls = objc_getClass("NSScrollView");
    if (svCls) {
        /* Replace PureDarwin's no-op PDMagnification stubs with real associated-object state + add missing getters/methods */
        om_replace_or_add(svCls, "allowsMagnification",               (IMP)om_scroll_allowsMagnification,              "c@:");
        om_replace_or_add(svCls, "setAllowsMagnification:",           (IMP)om_scroll_setAllowsMagnification,           "v@:c");
        om_replace_or_add(svCls, "magnification",                     (IMP)om_scroll_magnification,                    "d@:");
        om_replace_or_add(svCls, "setMagnification:",                 (IMP)om_scroll_setMagnification,                 "v@:d");
        om_replace_or_add(svCls, "maxMagnification",                  (IMP)om_scroll_maxMagnification,                 "d@:");
        om_replace_or_add(svCls, "setMaxMagnification:",              (IMP)om_scroll_setMaxMagnification,              "v@:d");
        om_replace_or_add(svCls, "minMagnification",                  (IMP)om_scroll_minMagnification,                 "d@:");
        om_replace_or_add(svCls, "setMinMagnification:",              (IMP)om_scroll_setMinMagnification,              "v@:d");
        add_if_missing(svCls,    "setMagnification:centeredAtPoint:", (IMP)om_scroll_setMagnificationCenteredAtPoint,  "v@:d{CGPoint=dd}");
        add_if_missing(svCls,    "magnifyToFitRect:",                 (IMP)om_scroll_magnifyToFitRect,                 "v@:{CGRect={CGPoint=dd}{CGSize=dd}}");
        add_if_missing(svCls,    "usesPredominantAxisScrolling",      (IMP)om_scroll_usesPredominantAxis,              "c@:");
        add_if_missing(svCls,    "setUsesPredominantAxisScrolling:",  (IMP)om_scroll_setUsesPredominantAxis,           "v@:c");
    }

    Class vCls = objc_getClass("NSView");
    if (vCls) {
        add_if_missing(vCls, "canDrawSubviewsIntoLayer",      (IMP)om_view_canDrawSubviewsIntoLayer,    "c@:");
        add_if_missing(vCls, "setCanDrawSubviewsIntoLayer:",  (IMP)om_view_setCanDrawSubviewsIntoLayer, "v@:c");
        add_if_missing(vCls, "layerUsesCoreImageFilters",     (IMP)om_view_usesCIFilters,               "c@:");
        add_if_missing(vCls, "setLayerUsesCoreImageFilters:", (IMP)om_view_setUsesCIFilters,            "v@:c");
    }

    Class caCls = objc_getClass("CALayer");
    if (caCls) {
        add_if_missing(caCls, "presentationLayer",     (IMP)om_calayer_self_layer,  "@@:");
        add_if_missing(caCls, "modelLayer",            (IMP)om_calayer_self_layer,  "@@:");
        add_if_missing(caCls, "convertRect:fromLayer:",(IMP)om_calayer_convertRect_from, "{CGRect={CGPoint=dd}{CGSize=dd}}@:{CGRect={CGPoint=dd}{CGSize=dd}}@");
        add_if_missing(caCls, "convertRect:toLayer:",  (IMP)om_calayer_convertRect_to, "{CGRect={CGPoint=dd}{CGSize=dd}}@:{CGRect={CGPoint=dd}{CGSize=dd}}@");
    }

    Class valCls = objc_getClass("NSValue");
    if (valCls) {
        add_if_missing(valCls,       "CATransform3DValue",       (IMP)om_nsvalue_CATransform3DValue,       "{OM_CATransform3D=dddddddddddddddd}@:");
        add_class_if_missing(valCls, "valueWithCATransform3D:",  (IMP)om_nsvalue_valueWithCATransform3D,   "@@:{OM_CATransform3D=dddddddddddddddd}");
    }

    fprintf(stderr, "[OpenMac] Installed NSScrollView magnification + AirSpace batch fixes\n");
}

/* ── Word r37/r38: NSCell 10000 sentinel, NSSplitView NaN, backing store, hosting layout ──
 * PureDarwin/Cocotron -[NSCell cellSize] returns NSMakeSize(10000,10000) (verified by
 * disassembly of AppKit at 0x3c850: movabsq $0x40c3880000000000). NSControl then uses that
 * as intrinsic size / sizeToFit, which inflates Word ribbon cells (CUIRibbonTabBarView
 * grew to ~10002 px) and allocated huge backing stores (RAM 66.9%).
 *
 * -[NSSplitView _adjustSubviewWidths] sums current subview widths and does
 *   ratio = available / sum   (divss at 0x1444b4). Collapsed 0-width panes make sum==0,
 *   producing Inf/NaN frames (WDFlipView nan width) that collapse document layers to 0x0.
 *
 * After layout, Word still needs a real window display/flush; otherwise panes keep the
 * default white/gray fill and CoreText/document layers never paint.
 */
static BOOL om_is_cell_sentinel(CGFloat d) {
    return !isfinite(d) || d >= 9000.0;
}

static CGFloat om_control_default_height(id cell) {
    NSInteger sz = 0;
    if (cell && [cell respondsToSelector:@selector(controlSize)]) {
        sz = ((NSInteger (*)(id, SEL))objc_msgSend)(cell, @selector(controlSize));
    }
    if (sz == 1) return 19.0; /* small */
    if (sz == 2) return 16.0; /* mini */
    return 22.0;
}

static NSSize om_measure_cell_content(id cell) {
    CGFloat width = 0.0;
    CGFloat height = om_control_default_height(cell);
    id font = nil;
    if (cell && [cell respondsToSelector:@selector(font)]) {
        font = ((id (*)(id, SEL))objc_msgSend)(cell, @selector(font));
    }
    NSString *text = nil;
    if (cell && [cell respondsToSelector:@selector(title)]) {
        id t = ((id (*)(id, SEL))objc_msgSend)(cell, @selector(title));
        if ([t isKindOfClass:[NSString class]] && [t length] > 0) text = t;
    }
    if (!text && cell && [cell respondsToSelector:@selector(stringValue)]) {
        id t = ((id (*)(id, SEL))objc_msgSend)(cell, @selector(stringValue));
        if ([t isKindOfClass:[NSString class]] && [t length] > 0) text = t;
    }
    if (text) {
        NSDictionary *attrs = font ? @{ @"NSFont": font } : @{};
        /* NSFontAttributeName may be unavailable this early; sizeWithAttributes accepts NSFont. */
        SEL sSize = sel_registerName("sizeWithAttributes:");
        if ([text respondsToSelector:sSize]) {
            NSSize ts = ((NSSize (*)(id, SEL, id))objc_msgSend)(text, sSize, attrs);
            if (isfinite(ts.width) && ts.width > 0.0) width += ts.width;
            if (isfinite(ts.height) && ts.height > height) height = ts.height;
        }
    }
    if (cell && [cell respondsToSelector:@selector(image)]) {
        id img = ((id (*)(id, SEL))objc_msgSend)(cell, @selector(image));
        if (img && [img respondsToSelector:@selector(size)]) {
            NSSize isz = ((NSSize (*)(id, SEL))objc_msgSend)(img, @selector(size));
            if (isfinite(isz.width) && isz.width > 0.0) width += isz.width + (text ? 4.0 : 0.0);
            if (isfinite(isz.height) && isz.height > height) height = isz.height;
        }
    }
    if (width < 8.0) width = 8.0;
    width += 8.0;
    height += 4.0;
    if (width > 800.0) width = 800.0;
    if (height > 200.0) height = 200.0;
    return NSMakeSize(ceil(width), ceil(height));
}

static IMP gOrigNSCellCellSize = NULL;
static IMP gOrigNSCellCellSizeForBounds = NULL;
static IMP gOrigNSControlSizeToFit = NULL;
static IMP gOrigSplitAdjustWidths = NULL;
static IMP gOrigSplitAdjustHeights = NULL;
static IMP gOrigWindowMakeKey = NULL;
static int gOMSplitAdjustDepth = 0;

static NSSize om_nscell_cellSize(id self, SEL _cmd) {
    NSSize s = NSMakeSize(10000.0, 10000.0);
    if (gOrigNSCellCellSize) {
        s = ((NSSize (*)(id, SEL))gOrigNSCellCellSize)(self, _cmd);
    }
    if (om_is_cell_sentinel(s.width) || om_is_cell_sentinel(s.height)) {
        return om_measure_cell_content(self);
    }
    return s;
}

static NSSize om_nscell_cellSizeForBounds(id self, SEL _cmd, NSRect rect) {
    NSSize measured = om_nscell_cellSize(self, @selector(cellSize));
    CGFloat w = measured.width;
    CGFloat h = measured.height;
    if (isfinite(rect.size.width) && rect.size.width > 0.0 && rect.size.width < 9000.0 && w > rect.size.width) {
        w = rect.size.width;
    }
    if (isfinite(rect.size.height) && rect.size.height > 0.0 && rect.size.height < 9000.0 && h > rect.size.height) {
        h = rect.size.height;
    }
    (void)_cmd;
    return NSMakeSize(w, h);
}

static void om_nscontrol_sizeToFit(id self, SEL _cmd) {
    if (gOrigNSControlSizeToFit) {
        ((void (*)(id, SEL))gOrigNSControlSizeToFit)(self, _cmd);
    }
    CGRect f = om_view_frame(self);
    if (om_is_cell_sentinel(f.size.width) || om_is_cell_sentinel(f.size.height) ||
        !isfinite(f.size.width) || !isfinite(f.size.height)) {
        id cell = nil;
        if ([self respondsToSelector:@selector(cell)]) {
            cell = ((id (*)(id, SEL))objc_msgSend)(self, @selector(cell));
        }
        NSSize s = cell ? om_measure_cell_content(cell) : NSMakeSize(22.0, 22.0);
        f.size = s;
        om_view_setFrame(self, f);
    }
}

static void om_sanitize_view_tree(id view, int depth) {
    if (!view || depth > 20) return;
    CGRect f = om_view_frame(view);
    BOOL bad = !isfinite(f.origin.x) || !isfinite(f.origin.y) ||
               !isfinite(f.size.width) || !isfinite(f.size.height);
    if (bad) {
        id super = nil;
        if ([view respondsToSelector:@selector(superview)]) {
            super = ((id (*)(id, SEL))objc_msgSend)(view, @selector(superview));
        }
        CGRect sb = super ? om_view_bounds(super) : CGRectMake(0, 0, 100, 22);
        if (!isfinite(sb.size.width) || sb.size.width < 1.0) sb.size.width = 100.0;
        if (!isfinite(sb.size.height) || sb.size.height < 1.0) sb.size.height = 22.0;
        om_view_setFrame(view, CGRectMake(0, 0, sb.size.width, sb.size.height));
    }
    if ([view respondsToSelector:@selector(subviews)]) {
        NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(view, @selector(subviews));
        for (id sub in subs) om_sanitize_view_tree(sub, depth + 1);
    }
}

static void om_split_even_distribute(id self, BOOL widths) {
    CGRect b = om_view_bounds(self);
    if (![self respondsToSelector:@selector(subviews)]) return;
    NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(subviews));
    NSMutableArray *vis = [NSMutableArray array];
    for (id v in subs) {
        if ([v respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(isHidden))) continue;
        [vis addObject:v];
    }
    NSUInteger n = [vis count];
    if (n == 0) return;
    CGFloat div = 1.0;
    if ([self respondsToSelector:@selector(dividerThickness)]) {
        div = ((CGFloat (*)(id, SEL))objc_msgSend)(self, @selector(dividerThickness));
        if (!isfinite(div) || div < 0.0 || div > 16.0) div = 1.0;
    }
    if (widths) {
        CGFloat total = isfinite(b.size.width) && b.size.width > 1.0 ? b.size.width : 100.0;
        CGFloat avail = total - div * (CGFloat)(n > 1 ? n - 1 : 0);
        if (avail < 1.0) avail = total;
        CGFloat each = floor(avail / (CGFloat)n);
        CGFloat x = 0.0;
        for (NSUInteger i = 0; i < n; i++) {
            CGFloat w = (i == n - 1) ? (total - x) : each;
            if (w < 1.0) w = 1.0;
            CGFloat h = isfinite(b.size.height) && b.size.height > 1.0 ? b.size.height : 100.0;
            om_view_setFrame([vis objectAtIndex:i], CGRectMake(x, 0.0, w, h));
            x += w + div;
        }
    } else {
        CGFloat total = isfinite(b.size.height) && b.size.height > 1.0 ? b.size.height : 100.0;
        CGFloat avail = total - div * (CGFloat)(n > 1 ? n - 1 : 0);
        if (avail < 1.0) avail = total;
        CGFloat each = floor(avail / (CGFloat)n);
        CGFloat y = 0.0;
        for (NSUInteger i = 0; i < n; i++) {
            CGFloat h = (i == n - 1) ? (total - y) : each;
            if (h < 1.0) h = 1.0;
            CGFloat w = isfinite(b.size.width) && b.size.width > 1.0 ? b.size.width : 100.0;
            om_view_setFrame([vis objectAtIndex:i], CGRectMake(0.0, y, w, h));
            y += h + div;
        }
    }
}

static void om_split_adjust_widths(id self, SEL _cmd) {
    if (gOMSplitAdjustDepth > 4) {
        if (gOrigSplitAdjustWidths) ((void (*)(id, SEL))gOrigSplitAdjustWidths)(self, _cmd);
        return;
    }
    CGRect b = om_view_bounds(self);
    NSArray *subs = nil;
    if ([self respondsToSelector:@selector(subviews)]) {
        subs = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(subviews));
    }
    CGFloat sum = 0.0;
    NSUInteger vis = 0;
    for (id v in subs) {
        if ([v respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(isHidden))) continue;
        CGRect f = om_view_frame(v);
        if (isfinite(f.size.width) && f.size.width > 0.0) sum += f.size.width;
        vis++;
    }
    gOMSplitAdjustDepth++;
    if (vis >= 2 && (!(sum > 0.5) || !isfinite(sum) || !isfinite(b.size.width) || b.size.width <= 2.0)) {
        /* Avoid PureDarwin's ratio = available/sum divide-by-zero. */
        om_split_even_distribute(self, YES);
        om_sanitize_view_tree(self, 0);
        gOMSplitAdjustDepth--;
        return;
    }
    if (gOrigSplitAdjustWidths) {
        ((void (*)(id, SEL))gOrigSplitAdjustWidths)(self, _cmd);
    }
    om_sanitize_view_tree(self, 0);
    gOMSplitAdjustDepth--;
}

static void om_split_adjust_heights(id self, SEL _cmd) {
    if (gOMSplitAdjustDepth > 4) {
        if (gOrigSplitAdjustHeights) ((void (*)(id, SEL))gOrigSplitAdjustHeights)(self, _cmd);
        return;
    }
    CGRect b = om_view_bounds(self);
    NSArray *subs = nil;
    if ([self respondsToSelector:@selector(subviews)]) {
        subs = ((NSArray *(*)(id, SEL))objc_msgSend)(self, @selector(subviews));
    }
    CGFloat sum = 0.0;
    NSUInteger vis = 0;
    for (id v in subs) {
        if ([v respondsToSelector:@selector(isHidden)] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(v, @selector(isHidden))) continue;
        CGRect f = om_view_frame(v);
        if (isfinite(f.size.height) && f.size.height > 0.0) sum += f.size.height;
        vis++;
    }
    gOMSplitAdjustDepth++;
    if (vis >= 2 && (!(sum > 0.5) || !isfinite(sum) || !isfinite(b.size.height) || b.size.height <= 2.0)) {
        om_split_even_distribute(self, NO);
        om_sanitize_view_tree(self, 0);
        gOMSplitAdjustDepth--;
        return;
    }
    if (gOrigSplitAdjustHeights) {
        ((void (*)(id, SEL))gOrigSplitAdjustHeights)(self, _cmd);
    }
    om_sanitize_view_tree(self, 0);
    gOMSplitAdjustDepth--;
}

static void om_force_window_paint(id window) {
    if (!window) return;
    id content = nil;
    if ([window respondsToSelector:@selector(contentView)]) {
        content = ((id (*)(id, SEL))objc_msgSend)(window, @selector(contentView));
    }
    if (content) {
        om_sanitize_view_tree(content, 0);
        if ([content respondsToSelector:@selector(layoutSubtreeIfNeeded)]) {
            ((void (*)(id, SEL))objc_msgSend)(content, @selector(layoutSubtreeIfNeeded));
        }
        if ([content respondsToSelector:@selector(setNeedsDisplay:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(content, @selector(setNeedsDisplay:), YES);
        }
        /* SwiftUI hosting views need an explicit layout pass on PureDarwin. */
        if ([content respondsToSelector:@selector(subviews)]) {
            NSArray *subs = ((NSArray *(*)(id, SEL))objc_msgSend)(content, @selector(subviews));
            for (id sub in subs) {
                const char *cn = class_getName(object_getClass(sub));
                if (cn && (strstr(cn, "Hosting") != NULL || strstr(cn, "SwiftUI") != NULL)) {
                    if ([sub respondsToSelector:@selector(layoutSubtreeIfNeeded)]) {
                        ((void (*)(id, SEL))objc_msgSend)(sub, @selector(layoutSubtreeIfNeeded));
                    }
                    if ([sub respondsToSelector:@selector(setNeedsDisplay:)]) {
                        ((void (*)(id, SEL, BOOL))objc_msgSend)(sub, @selector(setNeedsDisplay:), YES);
                    }
                }
            }
        }
        if ([content respondsToSelector:@selector(displayIfNeeded)]) {
            ((void (*)(id, SEL))objc_msgSend)(content, @selector(displayIfNeeded));
        }
    }
    if ([window respondsToSelector:@selector(displayIfNeeded)]) {
        ((void (*)(id, SEL))objc_msgSend)(window, @selector(displayIfNeeded));
    }
    if ([window respondsToSelector:@selector(flushWindowIfNeeded)]) {
        ((void (*)(id, SEL))objc_msgSend)(window, @selector(flushWindowIfNeeded));
    }
}

static void om_window_makeKeyAndOrderFront(id self, SEL _cmd, id sender) {
    if (gOrigWindowMakeKey) {
        ((void (*)(id, SEL, id))gOrigWindowMakeKey)(self, _cmd, sender);
    }
    om_force_window_paint(self);
}


__attribute__((constructor))
static void om_install_word_r38_layout_paint_fix(void) {
    Class cellCls = objc_getClass("NSCell");
    if (cellCls) {
        Method mSize = class_getInstanceMethod(cellCls, sel_registerName("cellSize"));
        if (mSize) gOrigNSCellCellSize = method_setImplementation(mSize, (IMP)om_nscell_cellSize);
        Method mBounds = class_getInstanceMethod(cellCls, sel_registerName("cellSizeForBounds:"));
        if (mBounds) gOrigNSCellCellSizeForBounds = method_setImplementation(mBounds, (IMP)om_nscell_cellSizeForBounds);
    }
    Class ctrlCls = objc_getClass("NSControl");
    if (ctrlCls) {
        Method mFit = class_getInstanceMethod(ctrlCls, sel_registerName("sizeToFit"));
        if (mFit) gOrigNSControlSizeToFit = method_setImplementation(mFit, (IMP)om_nscontrol_sizeToFit);
    }
    Class splitCls = objc_getClass("NSSplitView");
    if (splitCls) {
        Method mw = class_getInstanceMethod(splitCls, sel_registerName("_adjustSubviewWidths"));
        if (mw) gOrigSplitAdjustWidths = method_setImplementation(mw, (IMP)om_split_adjust_widths);
        Method mh = class_getInstanceMethod(splitCls, sel_registerName("_adjustSubviewHeights"));
        if (mh) gOrigSplitAdjustHeights = method_setImplementation(mh, (IMP)om_split_adjust_heights);
    }
    Class winCls = objc_getClass("NSWindow");
    if (winCls) {
        Method mk = class_getInstanceMethod(winCls, sel_registerName("makeKeyAndOrderFront:"));
        if (mk) gOrigWindowMakeKey = method_setImplementation(mk, (IMP)om_window_makeKeyAndOrderFront);
    }
    fprintf(stderr, "[OpenMac] Installed Word r38 NSCell/NSSplitView/backing-store/CALayer paint fixes\n");
}
