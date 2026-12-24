// GhosttyTabFix.m — PureDarwin AppKit NSWindow tabbing sync, title badges,
// newWindowForTab:, and Cmd+T / Ctrl+Tab fallback for Ghostty 1.4.0.
// Built as a standalone dylib (libOpenMacGhosttyTabFix.dylib) safe for
// DYLD_INSERT_LIBRARIES alongside libOpenMacGhosttyAppKit.dylib.

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

@interface NSObject (TFTabFixWindowAPI)
- (CGRect)frame;
- (void)setFrame:(CGRect)frameRect display:(BOOL)flag;
@end

enum {
    TFModifierFlagShift   = 1UL << 17,
    TFModifierFlagControl = 1UL << 18,
    TFModifierFlagOption  = 1UL << 19,
    TFModifierFlagCommand = 1UL << 20,
    TFModifierDeviceMask  = 0xFFFF0000UL,
};

static char tfBaseTitleKey;
static BOOL tfInTabSync = NO;
static BOOL tfInSetTitle = NO;

static void (*tfOrigAddTabbedWindow)(id, SEL, id, NSInteger) = NULL;
static void (*tfOrigMakeKeyAndOrderFront)(id, SEL, id) = NULL;
static void (*tfOrigOrderFront)(id, SEL, id) = NULL;
static void (*tfOrigSetTitle)(id, SEL, NSString *) = NULL;
static BOOL (*tfOrigPerformKeyEquivalent)(id, SEL, id) = NULL;
static void (*tfOrigGroupSetSelected)(id, SEL, id) = NULL;
static void (*tfOrigGroupRemoveWindow)(id, SEL, id) = NULL;

static BOOL tfIsGhostty(void) {
    NSBundle *b = [NSBundle mainBundle];
    NSString *bid = [b bundleIdentifier];
    NSString *exe = [b executablePath];
    return [bid isEqualToString:@"com.mitchellh.ghostty"] ||
           [exe hasSuffix:@"/Ghostty.app/Contents/MacOS/ghostty"];
}

// Strip libOpenMacGhosttyTabFix.dylib from DYLD_INSERT_LIBRARIES so child
// shells (/usr/bin/login, /bin/sh) don't load AppKit or print anything to pty.
static void tfStripFromDyldInsert(void) {
    const char *env = getenv("DYLD_INSERT_LIBRARIES");
    if (!env || !*env) return;
    if (strcmp(env, "/usr/lib/libOpenMacGhosttyTabFix.dylib") == 0) {
        unsetenv("DYLD_INSERT_LIBRARIES");
        return;
    }
    NSString *s = [NSString stringWithUTF8String:env];
    NSArray *parts = [s componentsSeparatedByString:@":"];
    NSMutableArray *kept = [NSMutableArray array];
    for (NSString *p in parts) {
        if ([p length] > 0 && ![p hasSuffix:@"libOpenMacGhosttyTabFix.dylib"]) {
            [kept addObject:p];
        }
    }
    if ([kept count] == 0) {
        unsetenv("DYLD_INSERT_LIBRARIES");
    } else {
        NSString *joined = [kept componentsJoinedByString:@":"];
        setenv("DYLD_INSERT_LIBRARIES", [joined UTF8String], 1);
    }
}

static id tfWindowTabGroup(id win) {
    if (!win) return nil;
    SEL sel = sel_registerName("tabGroup");
    if (![win respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(win, sel);
}

static NSArray *tfGroupWindows(id group) {
    if (!group) return nil;
    SEL sel = sel_registerName("windows");
    if (![group respondsToSelector:sel]) return nil;
    return ((NSArray *(*)(id, SEL))objc_msgSend)(group, sel);
}

static id tfGroupSelectedWindow(id group) {
    if (!group) return nil;
    SEL sel = sel_registerName("selectedWindow");
    if (![group respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(group, sel);
}

static NSString *tfStripBadge(NSString *title) {
    if (!title) return @"";
    if ([title hasPrefix:@"[Tab "]) {
        NSRange r = [title rangeOfString:@"] "];
        if (r.location != NSNotFound && r.location < 20) {
            return [title substringFromIndex:NSMaxRange(r)];
        }
    }
    return title;
}

static void tfApplyTitleForWindow(id win, NSUInteger idx, NSUInteger count) {
    if (!win || !tfOrigSetTitle) return;
    NSString *base = objc_getAssociatedObject(win, &tfBaseTitleKey);
    if (!base) {
        SEL titleSel = sel_registerName("title");
        NSString *cur = [win respondsToSelector:titleSel]
            ? ((NSString *(*)(id, SEL))objc_msgSend)(win, titleSel)
            : @"Ghostty";
        base = tfStripBadge(cur ?: @"Ghostty");
        objc_setAssociatedObject(win, &tfBaseTitleKey, base, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    NSString *formatted = (count > 1)
        ? [NSString stringWithFormat:@"[Tab %lu/%lu] %@", (unsigned long)(idx + 1), (unsigned long)count, base]
        : base;
    BOOL prev = tfInSetTitle;
    tfInSetTitle = YES;
    tfOrigSetTitle(win, sel_registerName("setTitle:"), formatted);
    tfInSetTitle = prev;
}

static void tfRefreshGroupTitles(id group) {
    NSArray *wins = tfGroupWindows(group);
    NSUInteger count = [wins count];
    for (NSUInteger i = 0; i < count; ++i) {
        tfApplyTitleForWindow([wins objectAtIndex:i], i, count);
    }
}

static void tfCopyFrame(id dstWin, id srcWin) {
    if (!dstWin || !srcWin || dstWin == srcWin) return;
    if (![srcWin respondsToSelector:@selector(frame)] || ![dstWin respondsToSelector:@selector(setFrame:display:)]) return;
    // Use real ObjC message send so clang emits objc_msgSend_stret on x86_64!
    CGRect f = [srcWin frame];
    if (f.size.width > 50.0 && f.size.height > 50.0) {
        [dstWin setFrame:f display:NO];
    }
}

// ----------------------------------------------------------------------------
// Swizzled NSWindow methods
// ----------------------------------------------------------------------------
static void tfSetTitle(id self, SEL _cmd, NSString *title) {
    if (tfInSetTitle) {
        if (tfOrigSetTitle) tfOrigSetTitle(self, _cmd, title);
        return;
    }
    NSString *clean = tfStripBadge(title ?: @"");
    objc_setAssociatedObject(self, &tfBaseTitleKey, clean, OBJC_ASSOCIATION_COPY_NONATOMIC);
    id group = tfWindowTabGroup(self);
    NSArray *wins = tfGroupWindows(group);
    NSUInteger count = [wins count];
    if (count > 1) {
        NSUInteger idx = [wins indexOfObjectIdenticalTo:self];
        if (idx != NSNotFound) {
            tfApplyTitleForWindow(self, idx, count);
            return;
        }
    }
    if (tfOrigSetTitle) tfOrigSetTitle(self, _cmd, clean);
}

static void tfAddTabbedWindow(id self, SEL _cmd, id other, NSInteger order) {
    if (!other || other == self) return;
    tfCopyFrame(other, self);
    if (tfOrigAddTabbedWindow) {
        tfOrigAddTabbedWindow(self, _cmd, other, order);
    }
    id group = tfWindowTabGroup(self);
    NSArray *wins = tfGroupWindows(group);
    id selWin = tfGroupSelectedWindow(group);
    tfRefreshGroupTitles(group);
    fprintf(stderr, "[GhosttyTabFix] addTabbedWindow: parent=%p child=%p order=%ld groupCount=%lu selected=%p\n",
            (void *)self, (void *)other, (long)order, (unsigned long)[wins count], (void *)selWin);
    fflush(stderr);
}

static void tfSyncTabActivation(id self, void (*origFn)(id, SEL, id), SEL _cmd, id sender) {
    if (tfInTabSync) {
        if (origFn) origFn(self, _cmd, sender);
        return;
    }
    id group = tfWindowTabGroup(self);
    NSArray *wins = tfGroupWindows(group);
    if ([wins count] > 1) {
        id cur = tfGroupSelectedWindow(group);
        if (cur && cur != self) {
            tfCopyFrame(self, cur);
            SEL setSel = sel_registerName("setSelectedWindow:");
            if ([group respondsToSelector:setSel]) {
                tfInTabSync = YES;
                ((void (*)(id, SEL, id))objc_msgSend)(group, setSel, self);
                tfInTabSync = NO;
                tfRefreshGroupTitles(group);
                NSUInteger idx = [wins indexOfObjectIdenticalTo:self];
                fprintf(stderr, "[GhosttyTabFix] activateTab: %lu/%lu win=%p (prev=%p)\n",
                        (unsigned long)(idx + 1), (unsigned long)[wins count], (void *)self, (void *)cur);
                fflush(stderr);
                return;
            }
        }
        tfRefreshGroupTitles(group);
    }
    if (origFn) origFn(self, _cmd, sender);
}

static void tfMakeKeyAndOrderFront(id self, SEL _cmd, id sender) {
    tfSyncTabActivation(self, tfOrigMakeKeyAndOrderFront, _cmd, sender);
}

static void tfOrderFront(id self, SEL _cmd, id sender) {
    tfSyncTabActivation(self, tfOrigOrderFront, _cmd, sender);
}

static void tfNewWindowForTab(id self, SEL _cmd, id sender) {
    (void)_cmd;
    fprintf(stderr, "[GhosttyTabFix] newWindowForTab: win=%p sender=%p\n", (void *)self, (void *)sender);
    fflush(stderr);
    SEL wcSel = sel_registerName("windowController");
    id wc = [self respondsToSelector:wcSel] ? ((id (*)(id, SEL))objc_msgSend)(self, wcSel) : nil;
    SEL nwftSel = sel_registerName("newWindowForTab:");
    SEL ntSel = sel_registerName("newTab:");
    if (wc && [wc respondsToSelector:nwftSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(wc, nwftSel, sender ?: self);
        return;
    }
    if (wc && [wc respondsToSelector:ntSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(wc, ntSel, sender ?: self);
        return;
    }
    Class appCls = objc_getClass("NSApplication");
    if (appCls) {
        id app = ((id (*)(id, SEL))objc_msgSend)((id)appCls, sel_registerName("sharedApplication"));
        SEL sendAction = sel_registerName("sendAction:to:from:");
        if (app && [app respondsToSelector:sendAction]) {
            if (!((BOOL (*)(id, SEL, SEL, id, id))objc_msgSend)(app, sendAction, nwftSel, nil, sender ?: self)) {
                ((BOOL (*)(id, SEL, SEL, id, id))objc_msgSend)(app, sendAction, ntSel, nil, sender ?: self);
            }
        }
    }
}

static BOOL tfDispatchNewTab(id win) {
    SEL wcSel = sel_registerName("windowController");
    id wc = [win respondsToSelector:wcSel] ? ((id (*)(id, SEL))objc_msgSend)(win, wcSel) : nil;
    SEL ntSel = sel_registerName("newTab:");
    if (wc && [wc respondsToSelector:ntSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(wc, ntSel, win);
        return YES;
    }
    Class appCls = objc_getClass("NSApplication");
    if (appCls) {
        id app = ((id (*)(id, SEL))objc_msgSend)((id)appCls, sel_registerName("sharedApplication"));
        SEL sendAction = sel_registerName("sendAction:to:from:");
        if (app && [app respondsToSelector:sendAction]) {
            return ((BOOL (*)(id, SEL, SEL, id, id))objc_msgSend)(app, sendAction, ntSel, nil, win);
        }
    }
    return NO;
}

static BOOL tfPerformKeyEquivalent(id self, SEL _cmd, id event) {
    if (tfOrigPerformKeyEquivalent && tfOrigPerformKeyEquivalent(self, _cmd, event)) {
        return YES;
    }
    if (!event) return NO;
    SEL modSel = sel_registerName("modifierFlags");
    SEL charsSel = sel_registerName("charactersIgnoringModifiers");
    if (![event respondsToSelector:modSel] || ![event respondsToSelector:charsSel]) return NO;
    NSUInteger mods = ((NSUInteger (*)(id, SEL))objc_msgSend)(event, modSel) & TFModifierDeviceMask;
    NSString *chars = ((NSString *(*)(id, SEL))objc_msgSend)(event, charsSel);
    if (!chars || [chars length] == 0) return NO;
    NSString *lower = [chars lowercaseString];

    // Cmd+T -> newTab: (when PureDarwin menu bar server isn't handling NSMenu shortcuts)
    if (mods == TFModifierFlagCommand && [lower isEqualToString:@"t"]) {
        fprintf(stderr, "[GhosttyTabFix] performKeyEquivalent Cmd+T -> newTab:\n");
        fflush(stderr);
        return tfDispatchNewTab(self);
    }
    // Optional Ctrl+T -> newTab: when OPENMAC_TABFIX_CTRL_T=1
    if (mods == TFModifierFlagControl && [lower isEqualToString:@"t"] && getenv("OPENMAC_TABFIX_CTRL_T")) {
        fprintf(stderr, "[GhosttyTabFix] performKeyEquivalent Ctrl+T -> newTab:\n");
        fflush(stderr);
        return tfDispatchNewTab(self);
    }
    // Ctrl+Tab / Cmd+Shift+] -> selectNextTab:, Ctrl+Shift+Tab / Cmd+Shift+[ -> selectPreviousTab:
    unichar ch = [chars characterAtIndex:0];
    BOOL nextTab = (mods == TFModifierFlagControl && ch == '\t') ||
                   (mods == (TFModifierFlagCommand | TFModifierFlagShift) && [chars isEqualToString:@"}"]);
    BOOL prevTab = (mods == (TFModifierFlagControl | TFModifierFlagShift) && (ch == '\t' || ch == 0x19)) ||
                   (mods == (TFModifierFlagCommand | TFModifierFlagShift) && [chars isEqualToString:@"{"]);
    if (nextTab || prevTab) {
        id group = tfWindowTabGroup(self);
        if ([tfGroupWindows(group) count] > 1) {
            SEL sel = nextTab ? sel_registerName("selectNextTab:") : sel_registerName("selectPreviousTab:");
            if ([self respondsToSelector:sel]) {
                ((void (*)(id, SEL, id))objc_msgSend)(self, sel, self);
                return YES;
            }
        }
    }
    return NO;
}

// ----------------------------------------------------------------------------
// Swizzled NSWindowTabGroup methods
// ----------------------------------------------------------------------------
static void tfGroupSetSelected(id self, SEL _cmd, id win) {
    id old = tfGroupSelectedWindow(self);
    if (old && win && old != win) {
        tfCopyFrame(win, old);
    }
    BOOL prevSync = tfInTabSync;
    tfInTabSync = YES;
    if (tfOrigGroupSetSelected) tfOrigGroupSetSelected(self, _cmd, win);
    tfInTabSync = prevSync;
    tfRefreshGroupTitles(self);
    NSArray *wins = tfGroupWindows(self);
    NSUInteger idx = [wins indexOfObjectIdenticalTo:win];
    fprintf(stderr, "[GhosttyTabFix] selectTab: %lu/%lu win=%p\n",
            (unsigned long)(idx == NSNotFound ? 0 : idx + 1), (unsigned long)[wins count], (void *)win);
    fflush(stderr);
}

static void tfGroupRemoveWindow(id self, SEL _cmd, id win) {
    if (tfOrigGroupRemoveWindow) tfOrigGroupRemoveWindow(self, _cmd, win);
    if (win) tfApplyTitleForWindow(win, 0, 1);
    tfRefreshGroupTitles(self);
}

// ----------------------------------------------------------------------------
// Installation in +load (Ghostty only; strip DYLD_INSERT_LIBRARIES for children)
// ----------------------------------------------------------------------------
@interface OpenMacGhosttyTabFixLoader : NSObject
@end

@implementation OpenMacGhosttyTabFixLoader
+ (void)load {
    if (!tfIsGhostty()) return;
    tfStripFromDyldInsert();

    Class winCls = objc_getClass("NSWindow");
    if (winCls) {
        Method m;
        m = class_getInstanceMethod(winCls, sel_registerName("addTabbedWindow:ordered:"));
        if (m) tfOrigAddTabbedWindow = (void *)method_setImplementation(m, (IMP)tfAddTabbedWindow);

        m = class_getInstanceMethod(winCls, sel_registerName("makeKeyAndOrderFront:"));
        if (m) tfOrigMakeKeyAndOrderFront = (void *)method_setImplementation(m, (IMP)tfMakeKeyAndOrderFront);

        m = class_getInstanceMethod(winCls, sel_registerName("orderFront:"));
        if (m) tfOrigOrderFront = (void *)method_setImplementation(m, (IMP)tfOrderFront);

        m = class_getInstanceMethod(winCls, sel_registerName("setTitle:"));
        if (m) tfOrigSetTitle = (void *)method_setImplementation(m, (IMP)tfSetTitle);

        m = class_getInstanceMethod(winCls, sel_registerName("performKeyEquivalent:"));
        if (m) tfOrigPerformKeyEquivalent = (void *)method_setImplementation(m, (IMP)tfPerformKeyEquivalent);

        class_addMethod(winCls, sel_registerName("newWindowForTab:"), (IMP)tfNewWindowForTab, "v@:@");
    }

    Class grpCls = objc_getClass("NSWindowTabGroup");
    if (grpCls) {
        Method m;
        m = class_getInstanceMethod(grpCls, sel_registerName("setSelectedWindow:"));
        if (m) tfOrigGroupSetSelected = (void *)method_setImplementation(m, (IMP)tfGroupSetSelected);

        m = class_getInstanceMethod(grpCls, sel_registerName("removeWindow:"));
        if (m) tfOrigGroupRemoveWindow = (void *)method_setImplementation(m, (IMP)tfGroupRemoveWindow);
    }

    fprintf(stderr, "[GhosttyTabFix] loaded (NSWindow=%p NSWindowTabGroup=%p addTabbed=%p)\n",
            (void *)winCls, (void *)grpCls, (void *)tfOrigAddTabbedWindow);
    fflush(stderr);
}
@end
