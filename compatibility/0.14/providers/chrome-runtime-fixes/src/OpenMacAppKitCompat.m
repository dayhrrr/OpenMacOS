/* OpenMac Chrome runtime fix #1 (v3.2): AppKit companion categories & runtime shims.
 *
 * 1. -[NSStatusItem _update]:
 *    Fixes live stack-overflow / crash inside -[NSStatusItem setImage:] without
 *    recursing back through PureDarwin's -[NSStatusBarButton setImage:].
 * 2. -[NSWorkspace URLsForApplicationsWithBundleIdentifier:]:
 *    Real filesystem-backed macOS 12+ plural lookup scanning /Applications,
 *    /System/Applications, /Applications/Utilities, and ~/Applications Info.plist.
 * 3. Proactive PD-UNRECOGNIZED prevention for missing Chrome-referenced and
 *    AppKit-internal selectors swept from PureDarwin 2026.12 AppKit.
 * 4. -[NSApplication _pdScheduleMenuRetry] backoff & cap:
 *    Prevents PureDarwin AppKit's unbounded 200ms (5x/sec) MenuServer retry loop
 *    from burning main-thread CPU (771+ retries in 150s) while preserving normal
 *    menu-bar handshakes and _menuServerStarted: recovery.
 * 5. Lazy-dlopen Dawn Metal vendor-ID compatibility for llvmpipe via
 *    _dyld_register_func_for_add_image.
 * 6. Opt-in OPENMAC_TRACE_CRASH=1 handler covering SIGSEGV/SIGBUS/SIGILL/SIGABRT/
 *    SIGTRAP/SIGFPE with SA_ONSTACK manual rbp frame walk + process type tagging.
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
struct mach_header;
extern void _dyld_register_func_for_add_image(void (*func)(const struct mach_header *, intptr_t));

#include <dlfcn.h>
#include <mach/mach.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ucontext.h>
#include <unistd.h>

static char g_proc_tag[160] = "unknown";

static void openmac_init_proc_tag(void) {
    NSArray<NSString *> *args = [[NSProcessInfo processInfo] arguments];
    const char *ptype = "browser";
    const char *subtype = "";
    for (NSString *a in args) {
        if ([a hasPrefix:@"--type="]) {
            ptype = [[a substringFromIndex:7] UTF8String];
        } else if ([a hasPrefix:@"--utility-sub-type="]) {
            subtype = [[a substringFromIndex:19] UTF8String];
        }
    }
    if (subtype[0]) {
        snprintf(g_proc_tag, sizeof(g_proc_tag), "%s:%s", ptype, subtype);
    } else {
        snprintf(g_proc_tag, sizeof(g_proc_tag), "%s", ptype);
    }
}

static void openmac_crash_handler(int sig, siginfo_t *info, void *uctx) {
    ucontext_t *uc = (ucontext_t *)uctx;
    void *rip = NULL;
    void *rbp = NULL;
    if (uc && uc->uc_mcontext) {
        rip = (void *)uc->uc_mcontext->__ss.__rip;
        rbp = (void *)uc->uc_mcontext->__ss.__rbp;
    }
    Dl_info dli;
    const char *fname = "?";
    const char *sname = "?";
    uintptr_t foff = 0;
    if (rip && dladdr(rip, &dli)) {
        if (dli.dli_fname) fname = dli.dli_fname;
        if (dli.dli_sname) sname = dli.dli_sname;
        foff = (uintptr_t)rip - (uintptr_t)dli.dli_fbase;
    }
    fprintf(stderr, "\n=== OPENMAC_CRASH pid=%d (%s) sig=%d addr=%p rip=%p (%s+0x%lx %s) rbp=%p ===\n",
            (int)getpid(), g_proc_tag, sig, info ? info->si_addr : NULL, rip, fname,
            (unsigned long)foff, sname, rbp);
    /* Manual frame-pointer walk (safe on SA_ONSTACK even after stack overflow) */
    uintptr_t fp = (uintptr_t)rbp;
    for (int i = 0; i < 48 && fp >= 0x10000 && (fp & 7) == 0; i++) {
        uintptr_t next_fp = *(uintptr_t *)fp;
        uintptr_t ret_pc = *(uintptr_t *)(fp + 8);
        if (!ret_pc) break;
        Dl_info fdli;
        if (dladdr((void *)ret_pc, &fdli)) {
            fprintf(stderr, "  #%02d %p %s+0x%lx (%s)\n", i, (void *)ret_pc,
                    fdli.dli_fname ? fdli.dli_fname : "?",
                    (unsigned long)(ret_pc - (uintptr_t)fdli.dli_fbase),
                    fdli.dli_sname ? fdli.dli_sname : "?");
        } else {
            fprintf(stderr, "  #%02d %p\n", i, (void *)ret_pc);
        }
        if (next_fp <= fp || (next_fp - fp) > 0x200000) break;
        fp = next_fp;
    }
    fflush(stderr);
    _exit(128 + sig);
}

static char g_altstack_mem[65536];

static void openmac_register_crash_signals(void) {
    /* Clear Crashpad's Mach exception ports so XNU delivers fatal signals (including
     * SIGSEGV, SIGILL/ud2, SIGTRAP/int3, SIGABRT) to our stack-trace handler. */
    exception_mask_t mask = EXC_MASK_BAD_ACCESS | EXC_MASK_BAD_INSTRUCTION |
                            EXC_MASK_BREAKPOINT | EXC_MASK_ARITHMETIC;
    task_set_exception_ports(mach_task_self(), mask, MACH_PORT_NULL,
                             EXCEPTION_DEFAULT, THREAD_STATE_NONE);
    stack_t ss;
    ss.ss_sp = g_altstack_mem;
    ss.ss_size = sizeof(g_altstack_mem);
    ss.ss_flags = 0;
    sigaltstack(&ss, NULL);

    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_sigaction = openmac_crash_handler;
    sa.sa_flags = SA_SIGINFO | SA_RESETHAND | SA_ONSTACK;
    sigaction(SIGSEGV, &sa, NULL);
    sigaction(SIGBUS, &sa, NULL);
    sigaction(SIGILL, &sa, NULL);
    sigaction(SIGABRT, &sa, NULL);
    sigaction(SIGTRAP, &sa, NULL);
    sigaction(SIGFPE, &sa, NULL);
}

__attribute__((constructor))
static void openmac_install_crash_tracer(void) {
    if (!getenv("OPENMAC_TRACE_CRASH")) return;
    openmac_init_proc_tag();
    fprintf(stderr, "OPENMAC_CRASH_TRACER_INSTALLED pid=%d (%s)\n", (int)getpid(), g_proc_tag);
    fflush(stderr);
    openmac_register_crash_signals();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2LL * NSEC_PER_SEC)),
                   dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        openmac_register_crash_signals();
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8LL * NSEC_PER_SEC)),
                   dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        openmac_register_crash_signals();
    });
}


/* ---- 1. NSStatusItem _update (non-recursive display invalidation) ---- */
@interface NSStatusItem (OpenMacChromeCompat)
- (void)_update;
@end

@implementation NSStatusItem (OpenMacChromeCompat)

- (void)_update {
    /* PureDarwin's NSStatusBarButton forwards setImage:/setTitle:/setEnabled: back to
     * NSStatusItem, which calls _update. Never call button setters here or we recurse infinitely. */
    static BOOL sInUpdate = NO;
    if (sInUpdate) return;
    sInUpdate = YES;
    if ([self respondsToSelector:@selector(button)]) {
        NSButton *btn = [self button];
        if (btn) {
            [btn setNeedsDisplay:YES];
        }
    }
    if ([self respondsToSelector:@selector(view)]) {
        NSView *v = [self view];
        if (v) {
            [v setNeedsDisplay:YES];
        }
    }
    sInUpdate = NO;
}

@end

/* ---- 2. NSWorkspace URLsForApplicationsWithBundleIdentifier: ---- */
@interface NSWorkspace (OpenMacChromeCompat)
- (NSArray<NSURL *> *)URLsForApplicationsWithBundleIdentifier:(NSString *)bundleIdentifier;
@end

static void openmac_scan_apps_dir(NSString *dir,
                                  NSString *targetBundleID,
                                  int depth,
                                  NSMutableArray<NSURL *> *results,
                                  NSMutableSet<NSString *> *seenPaths) {
    if (!dir || depth > 2) return;
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:dir isDirectory:&isDir] || !isDir) return;

    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:nil];
    for (NSString *item in items) {
        NSString *fullPath = [dir stringByAppendingPathComponent:item];
        if ([item hasSuffix:@".app"]) {
            NSString *plistPath = [fullPath stringByAppendingPathComponent:@"Contents/Info.plist"];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:plistPath];
            NSString *bid = [info objectForKey:@"CFBundleIdentifier"];
            if ([bid isKindOfClass:[NSString class]] && [bid isEqualToString:targetBundleID]) {
                NSString *stdPath = [fullPath stringByStandardizingPath];
                if (![seenPaths containsObject:stdPath]) {
                    [seenPaths addObject:stdPath];
                    NSURL *u = [NSURL fileURLWithPath:stdPath isDirectory:YES];
                    if (u) [results addObject:u];
                }
            }
        } else if (depth < 2 && ![item hasPrefix:@"."]) {
            BOOL subIsDir = NO;
            if ([fm fileExistsAtPath:fullPath isDirectory:&subIsDir] && subIsDir) {
                openmac_scan_apps_dir(fullPath, targetBundleID, depth + 1, results, seenPaths);
            }
        }
    }
}

@implementation NSWorkspace (OpenMacChromeCompat)

- (NSArray<NSURL *> *)URLsForApplicationsWithBundleIdentifier:(NSString *)bundleIdentifier {
    if (![bundleIdentifier isKindOfClass:[NSString class]] || [bundleIdentifier length] == 0) {
        return [NSArray array];
    }
    NSMutableArray<NSURL *> *results = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];

    if ([self respondsToSelector:@selector(URLForApplicationWithBundleIdentifier:)]) {
        NSURL *primary = [self URLForApplicationWithBundleIdentifier:bundleIdentifier];
        if (primary && [primary isFileURL]) {
            NSString *stdPath = [[primary path] stringByStandardizingPath];
            if (stdPath && ![seen containsObject:stdPath]) {
                [seen addObject:stdPath];
                [results addObject:primary];
            }
        }
    }

    NSString *homeApps = [NSHomeDirectory() stringByAppendingPathComponent:@"Applications"];
    NSArray<NSString *> *roots = [NSArray arrayWithObjects:
        @"/Applications",
        @"/System/Applications",
        @"/Applications/Utilities",
        homeApps,
        nil];
    for (NSString *root in roots) {
        openmac_scan_apps_dir(root, bundleIdentifier, 0, results, seen);
    }
    return [NSArray arrayWithArray:results];
}

@end

/* ---- 3. Proactive NSWindow / NSMenu / NSCursor / AppKit-internal selectors ---- */
@interface NSWindow (OpenMacChromeCompat)
- (CGFloat)_getCachedWindowCornerRadius;
- (BOOL)_isTitleHidden;
- (BOOL)_isNonactivatingPanel;
- (BOOL)_canMiniaturize;
- (void)_pdThemeChanged;
@end

@implementation NSWindow (OpenMacChromeCompat)

- (CGFloat)_getCachedWindowCornerRadius {
    return 10.0;
}

- (BOOL)_isTitleHidden {
    return ([self titleVisibility] == NSWindowTitleHidden);
}

- (BOOL)_isNonactivatingPanel {
    return (([self styleMask] & NSWindowStyleMaskNonactivatingPanel) != 0);
}

- (BOOL)_canMiniaturize {
    return (([self styleMask] & NSWindowStyleMaskMiniaturizable) != 0);
}

- (void)_pdThemeChanged {
    [[self contentView] setNeedsDisplay:YES];
}

@end

@interface NSMenu (OpenMacChromeCompat)
- (BOOL)_lockMenuPosition;
@end

@implementation NSMenu (OpenMacChromeCompat)

- (BOOL)_lockMenuPosition {
    return NO;
}

@end

@interface NSCursor (OpenMacChromeCompat)
- (NSInteger)_coreCursorType;
@end

@implementation NSCursor (OpenMacChromeCompat)

- (NSInteger)_coreCursorType {
    return 0; /* arrow */
}

@end

@interface NSView (OpenMacChromeCompat)
- (void)_pdCancelTracking;
- (void)_pdThemeChanged;
- (void)_selectionMayHaveChanged;
@end

@implementation NSView (OpenMacChromeCompat)

- (void)_pdCancelTracking {
}

- (void)_pdThemeChanged {
    [self setNeedsDisplay:YES];
}

- (void)_selectionMayHaveChanged {
}

@end

@interface NSScroller (OpenMacChromeCompat)
- (void)_setPreferredScrollerStyle:(NSInteger)style;
@end

@implementation NSScroller (OpenMacChromeCompat)

- (void)_setPreferredScrollerStyle:(NSInteger)style {
    (void)style;
}

@end

@interface NSApplication (OpenMacChromeCompat)
- (void)_themeDefaultChanged:(id)notification;
- (NSDictionary *)_windowServerInfoForWindowNumber:(NSInteger)windowNumber;
@end

@implementation NSApplication (OpenMacChromeCompat)

- (void)_themeDefaultChanged:(id)notification {
    (void)notification;
}

- (NSDictionary *)_windowServerInfoForWindowNumber:(NSInteger)windowNumber {
    (void)windowNumber;
    return [NSDictionary dictionary];
}

@end

/* ---- 4. PureDarwin MenuServer retry backoff + cap (stops 5x/sec main-thread spin) ----
 * PureDarwin AppKit's -[NSApplication _pdScheduleMenuRetry] re-arms _pdMenuRetryTimer:
 * every 0.2s forever when NSConnection lookup for org.puredarwin.MenuServer fails.
 * Allow 3 fast retries (0.2s), then back off (1s, 2s, 4s, 8s) and stop polling after 7
 * attempts (~16s total). If MenuBar starts later, _menuServerStarted: resets and publishes.
 */
static IMP g_orig_pd_schedule_menu_retry = NULL;
static IMP g_orig_menu_server_started = NULL;
static int g_menu_retry_attempts = 0;
static BOOL g_menu_backoff_pending = NO;

static void openmac_pd_schedule_menu_retry(id self, SEL _cmd) {
    g_menu_retry_attempts++;
    if (g_menu_retry_attempts <= 3) {
        if (g_orig_pd_schedule_menu_retry) {
            ((void (*)(id, SEL))g_orig_pd_schedule_menu_retry)(self, _cmd);
        }
        return;
    }
    if (g_menu_retry_attempts > 7) {
        /* Cap reached: stop hammering main thread; _menuServerStarted: will wake us if needed. */
        return;
    }
    if (g_menu_backoff_pending) return;
    g_menu_backoff_pending = YES;
    int shift = g_menu_retry_attempts - 4; /* 0, 1, 2, 3 -> 1s, 2s, 4s, 8s */
    int64_t delay_sec = (int64_t)(1 << shift);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, delay_sec * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        g_menu_backoff_pending = NO;
        if (g_orig_pd_schedule_menu_retry) {
            ((void (*)(id, SEL))g_orig_pd_schedule_menu_retry)(self, _cmd);
        }
    });
}

static void openmac_menu_server_started(id self, SEL _cmd, id note) {
    g_menu_retry_attempts = 0;
    g_menu_backoff_pending = NO;
    if (g_orig_menu_server_started) {
        ((void (*)(id, SEL, id))g_orig_menu_server_started)(self, _cmd, note);
    }
}

__attribute__((constructor))
static void openmac_install_menubar_retry_cap(void) {
    Class appCls = objc_getClass("NSApplication");
    if (!appCls) return;
    Method mRetry = class_getInstanceMethod(appCls, sel_registerName("_pdScheduleMenuRetry"));
    if (mRetry) {
        g_orig_pd_schedule_menu_retry = method_setImplementation(mRetry, (IMP)openmac_pd_schedule_menu_retry);
    }
    Method mStarted = class_getInstanceMethod(appCls, sel_registerName("_menuServerStarted:"));
    if (mStarted) {
        g_orig_menu_server_started = method_setImplementation(mStarted, (IMP)openmac_menu_server_started);
    }
}

/* ---- 5. Dawn Metal vendor-ID compatibility for llvmpipe (PhysicalDeviceMTL.mm:86) ----
 * Uses _dyld_register_func_for_add_image so lazy dlopen of Metal.framework in helper/GPU
 * processes still gets -[MTLDeviceInternal name] swizzled.
 */
static IMP g_orig_mtl_device_name = NULL;
static BOOL g_mtl_swizzled = NO;

static NSString *openmac_mtl_device_name(id self, SEL _cmd) {
    NSString *orig = g_orig_mtl_device_name
        ? ((NSString *(*)(id, SEL))g_orig_mtl_device_name)(self, _cmd)
        : nil;
    if (!orig) return @"Intel Software Renderer";
    if ([orig rangeOfString:@"llvmpipe" options:NSCaseInsensitiveSearch].location != NSNotFound &&
        [orig rangeOfString:@"Intel" options:NSCaseInsensitiveSearch].location == NSNotFound &&
        [orig rangeOfString:@"AMD" options:NSCaseInsensitiveSearch].location == NSNotFound &&
        [orig rangeOfString:@"Apple" options:NSCaseInsensitiveSearch].location == NSNotFound &&
        [orig rangeOfString:@"NVIDIA" options:NSCaseInsensitiveSearch].location == NSNotFound) {
        return [NSString stringWithFormat:@"Intel %@", orig];
    }
    return orig;
}

static void openmac_try_swizzle_mtl(void) {
    if (g_mtl_swizzled) return;
    Class mtlCls = objc_getClass("MTLDeviceInternal");
    if (!mtlCls) return;
    Method m = class_getInstanceMethod(mtlCls, @selector(name));
    if (m) {
        g_orig_mtl_device_name = method_setImplementation(m, (IMP)openmac_mtl_device_name);
        g_mtl_swizzled = YES;
    }
}

static void openmac_dyld_image_added(const struct mach_header *mh, intptr_t vmaddr_slide) {
    (void)mh;
    (void)vmaddr_slide;
    if (!g_mtl_swizzled) {
        openmac_try_swizzle_mtl();
    }
}

__attribute__((constructor))
static void openmac_install_mtl_vendor_compat(void) {
    openmac_try_swizzle_mtl();
    if (!g_mtl_swizzled) {
        _dyld_register_func_for_add_image(openmac_dyld_image_added);
    }
}

__attribute__((visibility("default")))
uint32_t OpenMacAppKitCompatVersion(void) {
    return 4;
}
