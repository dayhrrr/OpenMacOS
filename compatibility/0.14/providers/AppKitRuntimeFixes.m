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
 */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>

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

/* CALayer convertPoint:fromLayer: / convertPoint:toLayer: / renderInContext: */
static CGPoint openmac_layer_convertPoint(id self, SEL _cmd, CGPoint pt, id layer) {
    (void)self; (void)_cmd; (void)layer; return pt;
}
static void openmac_layer_renderInContext(id self, SEL _cmd, CGContextRef ctx) {
    (void)self; (void)_cmd; (void)ctx;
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
    add_if_missing(layerCls, "convertPoint:fromLayer:", (IMP)openmac_layer_convertPoint, "{CGPoint=dd}@:{CGPoint=dd}@");
    add_if_missing(layerCls, "convertPoint:toLayer:",   (IMP)openmac_layer_convertPoint, "{CGPoint=dd}@:{CGPoint=dd}@");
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
