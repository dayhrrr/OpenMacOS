// GhosttyAppKitCompat.m — OpenMacOS AppKit compatibility provider for Ghostty 1.4.0
// Clears window/tab opening, Tahoe & default titlebar, layout, color, accessibility, and NIB blockers.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdio.h>

extern id objc_initWeak(id *, id);
extern void objc_destroyWeak(id *);
extern id objc_loadWeakRetained(id *);

typedef NSInteger NSWindowTabbingModeCompat;
typedef NSInteger NSWindowUserTabbingPreferenceCompat;
enum {
    PDWindowTabbingModeAutomatic = 0,
    PDWindowTabbingModePreferred = 1,
    PDWindowTabbingModeDisallowed = 2,
};
enum {
    PDWindowUserTabbingPreferenceManual = 0,
    PDWindowUserTabbingPreferenceAlways = 1,
    PDWindowUserTabbingPreferenceInFullScreen = 2,
};

@interface NSObject (PDAppKitForwardDecls)
- (NSString *)title;
- (BOOL)isVisible;
- (void)orderOut:(id)sender;
- (void)makeKeyAndOrderFront:(id)sender;
- (NSInteger)tabbingMode;
- (NSString *)tabbingIdentifier;
- (id)delegate;
- (void)setDelegate:(id)delegate;
- (BOOL)isActive;
- (NSArray *)windows;
- (CGSize)fittingSize;
- (CGRect)frame;
- (id)cell;
- (CGSize)cellSizeForBounds:(CGRect)rect;
@end

// ============================================================================
// 1. NSWindowTab
// ============================================================================
@interface NSWindowTab : NSObject
- (instancetype)initWithWindow:(id)window;
@property (copy) NSString *title;
@property (copy) NSString *toolTip;
@property (copy) NSAttributedString *attributedTitle;
@property (retain) id accessoryView;
@end

@implementation NSWindowTab {
    id _window;
    NSString *_title;
    NSString *_toolTip;
    NSAttributedString *_attributedTitle;
    id _accessoryView;
}
@synthesize attributedTitle = _attributedTitle;
@synthesize accessoryView = _accessoryView;

- (instancetype)initWithWindow:(id)window {
    if ((self = [super init])) {
        objc_initWeak(&_window, window);
    }
    return self;
}

- (NSString *)title {
    if (_title != nil) return _title;
    id w = objc_loadWeakRetained(&_window);
    NSString *t = nil;
    if (w && [w respondsToSelector:@selector(title)]) {
        t = [[w title] copy];
    }
    [w release];
    return t ? [t autorelease] : @"";
}

- (void)setTitle:(NSString *)title {
    NSString *copy = [title copy];
    [_title release];
    _title = copy;
}

- (NSString *)toolTip {
    return _toolTip != nil ? _toolTip : [self title];
}

- (void)setToolTip:(NSString *)toolTip {
    NSString *copy = [toolTip copy];
    [_toolTip release];
    _toolTip = copy;
}

- (void)dealloc {
    objc_destroyWeak(&_window);
    [_title release];
    [_toolTip release];
    [_attributedTitle release];
    [_accessoryView release];
    [super dealloc];
}
@end

// ============================================================================
// 2. NSWindowTabGroup (exports _OBJC_CLASS_$_NSWindowTabGroup!)
// ============================================================================
@interface PDWeakWindowEntry : NSObject
- (instancetype)initWithWindow:(id)window;
- (id)window;
@end

@implementation PDWeakWindowEntry {
    id _window;
}
- (instancetype)initWithWindow:(id)window {
    if ((self = [super init])) {
        objc_initWeak(&_window, window);
    }
    return self;
}
- (id)window {
    id w = objc_loadWeakRetained(&_window);
    return [w autorelease];
}
- (void)dealloc {
    objc_destroyWeak(&_window);
    [super dealloc];
}
@end

static char pdWindowTabGroupKey;
static char pdWindowTabKey;
static BOOL pdAllowsAutomaticWindowTabbing = YES;

static id pdExistingTabGroup(id window) {
    return window ? objc_getAssociatedObject(window, &pdWindowTabGroupKey) : nil;
}
static void pdSetTabGroup(id window, id group) {
    if (window) {
        objc_setAssociatedObject(window, &pdWindowTabGroupKey, group, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

@interface NSWindowTabGroup : NSObject
@property (readonly, copy) NSString *identifier;
@property (readonly, copy) NSArray *windows;
@property (assign) id selectedWindow;
@property (readonly, getter=isTabBarVisible) BOOL tabBarVisible;
@property (readonly, getter=isOverviewVisible) BOOL overviewVisible;
- (void)addWindow:(id)window;
- (void)insertWindow:(id)window atIndex:(NSInteger)index;
- (void)removeWindow:(id)window;
@end

@implementation NSWindowTabGroup {
    NSMutableArray *_entries;
    id _selection; // weak
    NSString *_identifier;
    BOOL _tabBarVisibleOverride;
    BOOL _hasTabBarOverride;
    BOOL _overviewVisible;
}

- (instancetype)init {
    if ((self = [super init])) {
        _entries = [[NSMutableArray alloc] init];
        _identifier = [@"" copy];
    }
    return self;
}

- (NSString *)identifier {
    id first = [self.windows firstObject];
    if (first && [first respondsToSelector:@selector(tabbingIdentifier)]) {
        NSString *ident = [first tabbingIdentifier];
        if (ident) return ident;
    }
    return _identifier ?: @"";
}

- (NSArray *)windows {
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:[_entries count]];
    for (PDWeakWindowEntry *e in _entries) {
        id w = [e window];
        if (w) [result addObject:w];
    }
    return [[result copy] autorelease];
}

- (id)selectedWindow {
    id sel = objc_loadWeakRetained(&_selection);
    if (sel) return [sel autorelease];
    return [[self windows] firstObject];
}

- (void)setSelectedWindow:(id)window {
    if (!window || pdExistingTabGroup(window) != self) return;
    id old = [self selectedWindow];
    if (old == window) {
        if ([window respondsToSelector:@selector(makeKeyAndOrderFront:)]) {
            [window makeKeyAndOrderFront:nil];
        }
        return;
    }
    [self willChangeValueForKey:@"selectedWindow"];
    objc_destroyWeak(&_selection);
    objc_initWeak(&_selection, window);
    [self didChangeValueForKey:@"selectedWindow"];
    if (old && old != window && [old respondsToSelector:@selector(orderOut:)]) {
        [old orderOut:nil];
    }
    if ([window respondsToSelector:@selector(makeKeyAndOrderFront:)]) {
        [window makeKeyAndOrderFront:nil];
    }
}

- (BOOL)isTabBarVisible {
    if (_hasTabBarOverride) return _tabBarVisibleOverride;
    return [[self windows] count] > 1;
}

- (void)pd_setTabBarVisible:(BOOL)visible {
    BOOL oldVal = [self isTabBarVisible];
    if (oldVal == visible && _hasTabBarOverride) return;
    [self willChangeValueForKey:@"tabBarVisible"];
    [self willChangeValueForKey:@"isTabBarVisible"];
    _hasTabBarOverride = YES;
    _tabBarVisibleOverride = visible;
    [self didChangeValueForKey:@"isTabBarVisible"];
    [self didChangeValueForKey:@"tabBarVisible"];
}

- (BOOL)isOverviewVisible {
    return _overviewVisible;
}

- (void)pd_setOverviewVisible:(BOOL)visible {
    if (_overviewVisible == visible) return;
    [self willChangeValueForKey:@"overviewVisible"];
    [self willChangeValueForKey:@"isOverviewVisible"];
    _overviewVisible = visible;
    [self didChangeValueForKey:@"isOverviewVisible"];
    [self didChangeValueForKey:@"overviewVisible"];
}

- (void)pd_pruneDead {
    for (NSInteger i = (NSInteger)[_entries count] - 1; i >= 0; --i) {
        if (![[_entries objectAtIndex:(NSUInteger)i] window]) {
            [_entries removeObjectAtIndex:(NSUInteger)i];
        }
    }
}

- (void)windowClosing:(NSNotification *)note {
    [self removeWindow:[note object]];
}

- (void)addWindow:(id)window {
    [self insertWindow:window atIndex:(NSInteger)[[self windows] count]];
}

- (void)insertWindow:(id)window atIndex:(NSInteger)index {
    if (!window) return;
    if ([window respondsToSelector:@selector(tabbingMode)] && [window tabbingMode] == PDWindowTabbingModeDisallowed) {
        return;
    }
    BOOL oldTabBar = [self isTabBarVisible];
    id oldGroup = pdExistingTabGroup(window);
    if (oldGroup == self) {
        [self willChangeValueForKey:@"windows"];
        [self pd_pruneDead];
        PDWeakWindowEntry *found = nil;
        for (PDWeakWindowEntry *e in _entries) {
            if ([e window] == window) { found = [e retain]; break; }
        }
        if (found) {
            [_entries removeObjectIdenticalTo:found];
            NSUInteger dst = (index < 0) ? 0 : MIN((NSUInteger)index, [_entries count]);
            [_entries insertObject:found atIndex:dst];
            [found release];
        }
        [self didChangeValueForKey:@"windows"];
        return;
    }
    if (oldGroup) {
        [oldGroup removeWindow:window];
    }
    [self willChangeValueForKey:@"windows"];
    [self pd_pruneDead];
    PDWeakWindowEntry *entry = [[PDWeakWindowEntry alloc] initWithWindow:window];
    NSUInteger dst = (index < 0) ? 0 : MIN((NSUInteger)index, [_entries count]);
    [_entries insertObject:entry atIndex:dst];
    [entry release];
    pdSetTabGroup(window, self);
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(windowClosing:)
                                                 name:@"NSWindowWillCloseNotification"
                                               object:window];
    id curSel = objc_loadWeakRetained(&_selection);
    if (!curSel) {
        [self willChangeValueForKey:@"selectedWindow"];
        objc_initWeak(&_selection, window);
        [self didChangeValueForKey:@"selectedWindow"];
    } else {
        [curSel release];
    }
    [self didChangeValueForKey:@"windows"];
    BOOL newTabBar = [self isTabBarVisible];
    if (oldTabBar != newTabBar) {
        [self willChangeValueForKey:@"tabBarVisible"];
        [self willChangeValueForKey:@"isTabBarVisible"];
        [self didChangeValueForKey:@"isTabBarVisible"];
        [self didChangeValueForKey:@"tabBarVisible"];
    }
}

- (void)removeWindow:(id)window {
    if (!window || pdExistingTabGroup(window) != self) return;
    [self retain]; // keep alive during association removal
    BOOL oldTabBar = [self isTabBarVisible];
    BOOL wasSelected = ([self selectedWindow] == window);
    [self willChangeValueForKey:@"windows"];
    for (NSInteger i = (NSInteger)[_entries count] - 1; i >= 0; --i) {
        id w = [[_entries objectAtIndex:(NSUInteger)i] window];
        if (!w || w == window) {
            [_entries removeObjectAtIndex:(NSUInteger)i];
        }
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:@"NSWindowWillCloseNotification"
                                                  object:window];
    pdSetTabGroup(window, nil);
    if (wasSelected) {
        id replacement = [[self windows] firstObject];
        [self willChangeValueForKey:@"selectedWindow"];
        objc_destroyWeak(&_selection);
        if (replacement) objc_initWeak(&_selection, replacement);
        [self didChangeValueForKey:@"selectedWindow"];
        if (replacement && [window respondsToSelector:@selector(isVisible)] && [window isVisible]) {
            if ([replacement respondsToSelector:@selector(makeKeyAndOrderFront:)]) {
                [replacement makeKeyAndOrderFront:nil];
            }
        }
    }
    [self didChangeValueForKey:@"windows"];
    BOOL newTabBar = [self isTabBarVisible];
    if (oldTabBar != newTabBar) {
        [self willChangeValueForKey:@"tabBarVisible"];
        [self willChangeValueForKey:@"isTabBarVisible"];
        [self didChangeValueForKey:@"isTabBarVisible"];
        [self didChangeValueForKey:@"tabBarVisible"];
    }
    [self autorelease];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    objc_destroyWeak(&_selection);
    [_entries release];
    [_identifier release];
    [super dealloc];
}
@end

// ============================================================================
// 3. NSWindow tabbing & preference methods
// ============================================================================
static NSWindowUserTabbingPreferenceCompat pdUserTabbingPreference(id cls, SEL _cmd) {
    (void)cls; (void)_cmd;
    NSString *pref = [[NSUserDefaults standardUserDefaults] stringForKey:@"AppleWindowTabbingMode"];
    if ([pref isEqualToString:@"manual"]) return PDWindowUserTabbingPreferenceManual;
    if ([pref isEqualToString:@"fullscreen"]) return PDWindowUserTabbingPreferenceInFullScreen;
    return PDWindowUserTabbingPreferenceAlways;
}

static BOOL pdGetAllowsAutoTabbing(id cls, SEL _cmd) {
    (void)cls; (void)_cmd;
    return pdAllowsAutomaticWindowTabbing;
}

static void pdSetAllowsAutoTabbing(id cls, SEL _cmd, BOOL flag) {
    (void)cls; (void)_cmd;
    pdAllowsAutomaticWindowTabbing = flag;
}

static id pdGetWindowTab(id window, SEL _cmd) {
    (void)_cmd;
    id tab = objc_getAssociatedObject(window, &pdWindowTabKey);
    if (!tab) {
        tab = [[NSWindowTab alloc] initWithWindow:window];
        objc_setAssociatedObject(window, &pdWindowTabKey, tab, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [tab release];
    }
    return tab;
}

static id pdGetWindowTabGroup(id window, SEL _cmd) {
    (void)_cmd;
    if ([window respondsToSelector:@selector(tabbingMode)] && [window tabbingMode] == PDWindowTabbingModeDisallowed) {
        return nil;
    }
    NSWindowTabGroup *group = pdExistingTabGroup(window);
    if (!group) {
        group = [[NSWindowTabGroup alloc] init];
        [group addWindow:window];
        [group release]; // retained by window association
    }
    return group;
}

static NSArray *pdGetTabbedWindows(id window, SEL _cmd) {
    (void)_cmd;
    NSWindowTabGroup *group = pdExistingTabGroup(window);
    return group ? [group windows] : (window ? @[window] : @[]);
}

static void pdAddTabbedWindow(id window, SEL _cmd, id other, NSInteger order) {
    (void)_cmd;
    if (!other || window == other) return;
    NSWindowTabGroup *group = pdGetWindowTabGroup(window, NULL);
    if (!group) return;
    NSArray *wins = [group windows];
    NSUInteger idx = [wins indexOfObjectIdenticalTo:window];
    NSInteger insertAt = (idx == NSNotFound) ? (NSInteger)[wins count] : (NSInteger)(idx + (order > 0 ? 1 : 0));
    [group insertWindow:other atIndex:insertAt];
    if (pdExistingTabGroup(other) == group && [group selectedWindow] != other) {
        if ([other respondsToSelector:@selector(orderOut:)]) {
            [other orderOut:nil];
        }
    }
}

static void pdSelectTabDelta(id window, NSInteger delta) {
    NSWindowTabGroup *group = pdExistingTabGroup(window);
    NSArray *wins = [group windows];
    if ([wins count] < 2) return;
    NSUInteger cur = [wins indexOfObjectIdenticalTo:[group selectedWindow]];
    if (cur == NSNotFound) cur = 0;
    NSUInteger next = (cur + [wins count] + (NSUInteger)(delta >= 0 ? delta : (NSInteger)[wins count] + delta)) % [wins count];
    [group setSelectedWindow:[wins objectAtIndex:next]];
}

static void pdSelectNextTab(id window, SEL _cmd, id sender) { (void)_cmd; (void)sender; pdSelectTabDelta(window, 1); }
static void pdSelectPrevTab(id window, SEL _cmd, id sender) { (void)_cmd; (void)sender; pdSelectTabDelta(window, -1); }

static void pdMergeAllWindows(id window, SEL _cmd, id sender) {
    (void)_cmd; (void)sender;
    NSWindowTabGroup *group = pdGetWindowTabGroup(window, NULL);
    if (!group) return;
    Class appCls = objc_getClass("NSApplication");
    if (!appCls) return;
    id app = ((id (*)(id, SEL))objc_msgSend)((id)appCls, sel_registerName("sharedApplication"));
    NSArray *all = [app windows];
    NSString *ident = [window respondsToSelector:@selector(tabbingIdentifier)] ? [window tabbingIdentifier] : nil;
    for (id other in all) {
        if (other == window) continue;
        if ([other respondsToSelector:@selector(tabbingMode)] && [other tabbingMode] == PDWindowTabbingModeDisallowed) continue;
        NSString *oIdent = [other respondsToSelector:@selector(tabbingIdentifier)] ? [other tabbingIdentifier] : nil;
        if (ident && oIdent && ![ident isEqualToString:oIdent]) continue;
        [group addWindow:other];
    }
}

static void pdMoveTabToNewWindow(id window, SEL _cmd, id sender) {
    (void)_cmd; (void)sender;
    NSWindowTabGroup *group = pdExistingTabGroup(window);
    if (!group || [[group windows] count] < 2) return;
    [group removeWindow:window];
    NSWindowTabGroup *fresh = [[NSWindowTabGroup alloc] init];
    [fresh addWindow:window];
    [fresh release];
    if ([window respondsToSelector:@selector(makeKeyAndOrderFront:)]) {
        [window makeKeyAndOrderFront:nil];
    }
}

static void pdToggleTabBar(id window, SEL _cmd, id sender) {
    (void)_cmd; (void)sender;
    NSWindowTabGroup *group = pdGetWindowTabGroup(window, NULL);
    if (group) [group pd_setTabBarVisible:![group isTabBarVisible]];
}

static void pdToggleTabOverview(id window, SEL _cmd, id sender) {
    (void)_cmd; (void)sender;
    NSWindowTabGroup *group = pdGetWindowTabGroup(window, NULL);
    if (group) [group pd_setOverviewVisible:![group isOverviewVisible]];
}

// ============================================================================
// 4. NSToolbar centeredItemIdentifiers (Tahoe titlebar tabs!)
// ============================================================================
static char pdCenteredItemIdsKey;
static NSSet *pdGetCenteredItemIds(id toolbar, SEL _cmd) {
    (void)_cmd;
    NSSet *s = objc_getAssociatedObject(toolbar, &pdCenteredItemIdsKey);
    return s ?: [NSSet set];
}
static void pdSetCenteredItemIds(id toolbar, SEL _cmd, NSSet *ids) {
    (void)_cmd;
    objc_setAssociatedObject(toolbar, &pdCenteredItemIdsKey, ids ? [ids copy] : [NSSet set], OBJC_ASSOCIATION_COPY_NONATOMIC);
}

// ============================================================================
// 5. NSControl / NSTextField sizeThatFits:, NSCell truncatesLastVisibleLine,
//    NSScrollView usesPredominantAxisScrolling
// ============================================================================
static CGSize pdControlSizeThatFits(id control, SEL _cmd, CGSize proposed) {
    (void)_cmd;
    CGSize result = CGSizeZero;
    if ([control respondsToSelector:@selector(cell)]) {
        id cell = [control cell];
        if (cell && [cell respondsToSelector:@selector(cellSizeForBounds:)]) {
            CGRect bounds = CGRectMake(0, 0, proposed.width > 0 ? proposed.width : 10000.0,
                                       proposed.height > 0 ? proposed.height : 10000.0);
            result = ((CGSize (*)(id, SEL, CGRect))objc_msgSend)(cell, @selector(cellSizeForBounds:), bounds);
        }
    }
    if (result.width <= 0 && result.height <= 0 && [control respondsToSelector:@selector(fittingSize)]) {
        result = [control fittingSize];
    }
    if (result.width <= 0 && result.height <= 0 && [control respondsToSelector:@selector(frame)]) {
        result = [control frame].size;
    }
    if (proposed.width > 0 && result.width > proposed.width) result.width = proposed.width;
    if (proposed.height > 0 && result.height > proposed.height) result.height = proposed.height;
    return result;
}

static char pdTruncatesKey;
static BOOL pdGetTruncates(id cell, SEL _cmd) {
    (void)_cmd;
    return [objc_getAssociatedObject(cell, &pdTruncatesKey) boolValue];
}
static void pdSetTruncates(id cell, SEL _cmd, BOOL flag) {
    (void)_cmd;
    objc_setAssociatedObject(cell, &pdTruncatesKey, @(flag), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static char pdPredominantScrollKey;
static BOOL pdGetPredominantScroll(id sv, SEL _cmd) {
    (void)_cmd;
    return [objc_getAssociatedObject(sv, &pdPredominantScrollKey) boolValue];
}
static void pdSetPredominantScroll(id sv, SEL _cmd, BOOL flag) {
    (void)_cmd;
    objc_setAssociatedObject(sv, &pdPredominantScrollKey, @(flag), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// ============================================================================
// 6. NSColor.systemMintColor & NSView accessibility helpers
// ============================================================================
static id pdSystemMintColor(id colorCls, SEL _cmd) {
    (void)_cmd;
    SEL srgb = sel_registerName("colorWithSRGBRed:green:blue:alpha:");
    if (class_respondsToSelector(object_getClass(colorCls), srgb)) {
        return ((id (*)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat))objc_msgSend)(colorCls, srgb, 0.0, 0.780, 0.745, 1.0);
    }
    SEL calib = sel_registerName("colorWithCalibratedRed:green:blue:alpha:");
    if (class_respondsToSelector(object_getClass(colorCls), calib)) {
        return ((id (*)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat))objc_msgSend)(colorCls, calib, 0.0, 0.780, 0.745, 1.0);
    }
    return nil;
}

static char pdA11ySubroleKey;
static NSString *pdGetA11ySubrole(id view, SEL _cmd) {
    (void)_cmd;
    return objc_getAssociatedObject(view, &pdA11ySubroleKey);
}
static void pdSetA11ySubrole(id view, SEL _cmd, NSString *subrole) {
    (void)_cmd;
    objc_setAssociatedObject(view, &pdA11ySubroleKey, subrole, OBJC_ASSOCIATION_COPY_NONATOMIC);
}
static NSString *pdA11ySelectedText(id obj, SEL _cmd) { (void)obj; (void)_cmd; return @""; }
static NSString *pdA11yStringForRange(id obj, SEL _cmd, NSRange range) { (void)obj; (void)_cmd; (void)range; return @""; }

// ============================================================================
// 7. Ghostty NIB & Workspace icon compatibility (preserved from 0.11 PDGhosttyNib.m)
// ============================================================================
static BOOL (*pdOrigInstantiateExternal)(id, SEL, id);
static BOOL (*pdOrigInstantiateOwner)(id, SEL, id, id *);
static void (*pdOrigRunApp)(id, SEL);
static id pdNibDelegate;

static BOOL pdIsGhostty(void) {
    NSBundle *b = [NSBundle mainBundle];
    return [[b bundleIdentifier] isEqualToString:@"com.mitchellh.ghostty"] &&
           [[b executablePath] hasSuffix:@"/Ghostty.app/Contents/MacOS/ghostty"];
}

static BOOL pdSetWorkspaceIcon(id ws, SEL _cmd, id icon, NSString *path, NSUInteger options) {
    (void)ws; (void)_cmd; (void)options;
    if (!pdIsGhostty() || !path || ![path isEqualToString:[[NSBundle mainBundle] bundlePath]]) return NO;
    Class imgCls = objc_getClass("NSImage");
    if (icon && (!imgCls || ![icon isKindOfClass:imgCls])) return NO;
    Class appCls = objc_getClass("NSApplication");
    SEL shared = sel_registerName("sharedApplication");
    SEL setter = sel_registerName("setApplicationIconImage:");
    if (!appCls || !class_respondsToSelector(object_getClass((id)appCls), shared) ||
        !class_respondsToSelector(appCls, setter)) return NO;
    id app = ((id (*)(id, SEL))objc_msgSend)((id)appCls, shared);
    if (!app) return NO;
    ((void (*)(id, SEL, id))objc_msgSend)(app, setter, icon);
    return YES;
}

static id pdGhosttyDelegateFromNib(id object, SEL _cmd, id coder) {
    (void)_cmd;
    Class archive = objc_getClass("NSNibArchiveUnarchiver");
    Class pdArchive = objc_getClass("PDNibArchiveUnarchiver");
    if (!coder || (object_getClass(coder) != pdArchive && object_getClass(coder) != archive)) {
        [object release];
        return nil;
    }
    id initialized = [object init];
    if (!pdNibDelegate && initialized) pdNibDelegate = [initialized retain];
    return initialized;
}

static void pdPrepareNibDelegate(void) {
    if (!pdIsGhostty()) return;
    Class native = objc_getClass("_TtC7Ghostty11AppDelegate");
    if (!native) native = objc_getClass("Ghostty.AppDelegate");
    SEL coding = sel_registerName("initWithCoder:");
    if (!native || class_getInstanceMethod(native, coding)) return;
    class_addMethod(native, coding, (IMP)pdGhosttyDelegateFromNib, "@@:@");
}

static BOOL pdLoadExternal(id nib, SEL cmd, id names) {
    pdPrepareNibDelegate();
    return pdOrigInstantiateExternal(nib, cmd, names);
}

static BOOL pdLoadOwner(id nib, SEL cmd, id owner, id *top) {
    pdPrepareNibDelegate();
    return pdOrigInstantiateOwner(nib, cmd, owner, top);
}

static void pdAppRun(id app, SEL cmd) {
    if (pdIsGhostty() && ![app delegate] && pdNibDelegate) {
        [app setDelegate:pdNibDelegate];
    }
    pdOrigRunApp(app, cmd);
}

// ============================================================================
// 8. Registration in +load
// ============================================================================
@interface OpenMacGhosttyAppKitCompatLoader : NSObject
@end

@implementation OpenMacGhosttyAppKitCompatLoader
+ (void)load {
    Class winCls = objc_getClass("NSWindow");
    if (winCls) {
        Class winMeta = object_getClass((id)winCls);
        class_addMethod(winMeta, sel_registerName("userTabbingPreference"), (IMP)pdUserTabbingPreference, "q@:");
        class_addMethod(winMeta, sel_registerName("allowsAutomaticWindowTabbing"), (IMP)pdGetAllowsAutoTabbing, "B@:");
        class_addMethod(winMeta, sel_registerName("setAllowsAutomaticWindowTabbing:"), (IMP)pdSetAllowsAutoTabbing, "v@:B");

        class_addMethod(winCls, sel_registerName("tab"), (IMP)pdGetWindowTab, "@@:");
        class_addMethod(winCls, sel_registerName("tabGroup"), (IMP)pdGetWindowTabGroup, "@@:");
        class_addMethod(winCls, sel_registerName("tabbedWindows"), (IMP)pdGetTabbedWindows, "@@:");
        class_addMethod(winCls, sel_registerName("addTabbedWindow:ordered:"), (IMP)pdAddTabbedWindow, "v@:@q");
        class_addMethod(winCls, sel_registerName("selectNextTab:"), (IMP)pdSelectNextTab, "v@:@");
        class_addMethod(winCls, sel_registerName("selectPreviousTab:"), (IMP)pdSelectPrevTab, "v@:@");
        class_addMethod(winCls, sel_registerName("mergeAllWindows:"), (IMP)pdMergeAllWindows, "v@:@");
        class_addMethod(winCls, sel_registerName("moveTabToNewWindow:"), (IMP)pdMoveTabToNewWindow, "v@:@");
        class_addMethod(winCls, sel_registerName("toggleTabBar:"), (IMP)pdToggleTabBar, "v@:@");
        class_addMethod(winCls, sel_registerName("toggleTabOverview:"), (IMP)pdToggleTabOverview, "v@:@");
    }

    Class tbCls = objc_getClass("NSToolbar");
    if (tbCls) {
        class_addMethod(tbCls, sel_registerName("centeredItemIdentifiers"), (IMP)pdGetCenteredItemIds, "@@:");
        class_addMethod(tbCls, sel_registerName("setCenteredItemIdentifiers:"), (IMP)pdSetCenteredItemIds, "v@:@");
    }

    Class ctrlCls = objc_getClass("NSControl");
    if (ctrlCls) {
        class_addMethod(ctrlCls, sel_registerName("sizeThatFits:"), (IMP)pdControlSizeThatFits, "{CGSize=dd}@:{CGSize=dd}");
    }
    Class tfCls = objc_getClass("NSTextField");
    if (tfCls) {
        class_addMethod(tfCls, sel_registerName("sizeThatFits:"), (IMP)pdControlSizeThatFits, "{CGSize=dd}@:{CGSize=dd}");
    }

    Class cellCls = objc_getClass("NSCell");
    if (cellCls) {
        class_addMethod(cellCls, sel_registerName("truncatesLastVisibleLine"), (IMP)pdGetTruncates, "B@:");
        class_addMethod(cellCls, sel_registerName("setTruncatesLastVisibleLine:"), (IMP)pdSetTruncates, "v@:B");
    }

    Class svCls = objc_getClass("NSScrollView");
    if (svCls) {
        class_addMethod(svCls, sel_registerName("usesPredominantAxisScrolling"), (IMP)pdGetPredominantScroll, "B@:");
        class_addMethod(svCls, sel_registerName("setUsesPredominantAxisScrolling:"), (IMP)pdSetPredominantScroll, "v@:B");
    }

    Class colorCls = objc_getClass("NSColor");
    if (colorCls) {
        class_addMethod(object_getClass((id)colorCls), sel_registerName("systemMintColor"), (IMP)pdSystemMintColor, "@@:");
    }

    Class viewCls = objc_getClass("NSView");
    if (viewCls) {
        class_addMethod(viewCls, sel_registerName("accessibilitySubrole"), (IMP)pdGetA11ySubrole, "@@:");
        class_addMethod(viewCls, sel_registerName("setAccessibilitySubrole:"), (IMP)pdSetA11ySubrole, "v@:@");
        class_addMethod(viewCls, sel_registerName("accessibilitySelectedText"), (IMP)pdA11ySelectedText, "@@:");
        class_addMethod(viewCls, sel_registerName("accessibilityStringForRange:"), (IMP)pdA11yStringForRange, "@@:{_NSRange=QQ}");
    }

    Class wsCls = objc_getClass("NSWorkspace");
    if (wsCls) {
        class_addMethod(wsCls, sel_registerName("setIcon:forFile:options:"), (IMP)pdSetWorkspaceIcon, "B@:@@Q");
    }

    Class nibCls = objc_getClass("NSNib");
    if (nibCls) {
        Method ext = class_getInstanceMethod(nibCls, sel_registerName("instantiateNibWithExternalNameTable:"));
        Method own = class_getInstanceMethod(nibCls, sel_registerName("instantiateNibWithOwner:topLevelObjects:"));
        if (ext) pdOrigInstantiateExternal = (void *)method_setImplementation(ext, (IMP)pdLoadExternal);
        if (own) pdOrigInstantiateOwner = (void *)method_setImplementation(own, (IMP)pdLoadOwner);
    }

    Class appCls = objc_getClass("NSApplication");
    if (appCls) {
        Method run = class_getInstanceMethod(appCls, sel_registerName("run"));
        if (run) pdOrigRunApp = (void *)method_setImplementation(run, (IMP)pdAppRun);
    }
}
@end
