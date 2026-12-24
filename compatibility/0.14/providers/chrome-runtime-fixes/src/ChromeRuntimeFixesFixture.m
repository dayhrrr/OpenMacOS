/* Native verification fixture for all Chrome 158 runtime fixes (v2):
 *  1. -[NSStatusItem _update] (triggered via setImage:) + -[NSWorkspace URLsForApplicationsWithBundleIdentifier:]
 *     + proactive NSWindow / NSMenu / NSCursor selectors
 *  2. sandbox_extension_issue_file / consume / release
 *  3. SkyLight SLSGetDisplayLink -> valid CVDisplayLinkRef
 *  4. Crashpad primitives: mach_port_allocate, posix_spawn_file_actions_addinherit_np, proc_pidinfo
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#include <mach/mach.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef void *posix_spawn_file_actions_t;
extern int posix_spawn_file_actions_init(posix_spawn_file_actions_t *file_actions);
extern int posix_spawn_file_actions_destroy(posix_spawn_file_actions_t *file_actions);
extern int posix_spawn_file_actions_addinherit_np(posix_spawn_file_actions_t *file_actions, int filedes);

extern char *sandbox_extension_issue_file(const char *ext_class, const char *path, uint32_t flags);
extern int64_t sandbox_extension_consume(const char *token);
extern int sandbox_extension_release(int64_t handle);
extern void *SLSGetDisplayLink(uint32_t displayID);
extern void CVDisplayLinkRelease(void *link);
extern int proc_pidinfo(int pid, int flavor, uint64_t arg, void *buffer, int buffersize);

@interface NSWorkspace (FixtureDecl)
- (NSArray<NSURL *> *)URLsForApplicationsWithBundleIdentifier:(NSString *)bundleIdentifier;
@end

int main(void) {
    @autoreleasepool {
        /* 1a. NSStatusItem _update (exact AppKit+0x14be2b crash path) */
        NSStatusItem *item = [[NSStatusItem alloc] init];
        if (![item respondsToSelector:@selector(_update)]) {
            fprintf(stderr, "FAIL: NSStatusItem missing _update\n");
            return 1;
        }
        [item setImage:nil]; /* triggers [self _update] at AppKit+0x14be2b */
        [item release];

        /* 1b. NSWorkspace plural lookup */
        NSWorkspace *ws = [NSWorkspace sharedWorkspace];
        if (![ws respondsToSelector:@selector(URLsForApplicationsWithBundleIdentifier:)]) {
            fprintf(stderr, "FAIL: NSWorkspace missing URLsForApplicationsWithBundleIdentifier:\n");
            return 2;
        }
        NSArray<NSURL *> *apps = [ws URLsForApplicationsWithBundleIdentifier:@"com.openmac.nonexistent.test"];
        if (!apps) {
            fprintf(stderr, "FAIL: URLsForApplicationsWithBundleIdentifier: returned nil\n");
            return 3;
        }

        /* 1c. Proactive selectors */
        if (![NSWindow instancesRespondToSelector:@selector(_getCachedWindowCornerRadius)] ||
            ![NSMenu instancesRespondToSelector:@selector(_lockMenuPosition)] ||
            ![NSCursor instancesRespondToSelector:@selector(_coreCursorType)]) {
            fprintf(stderr, "FAIL: missing proactive AppKit compat selectors\n");
            return 4;
        }

        /* 2. Sandbox extension issue / consume / release */
        char *tok = sandbox_extension_issue_file("com.apple.app-sandbox.read", "/tmp", 0);
        if (!tok || strstr(tok, "openmac-sbext:") != tok) {
            fprintf(stderr, "FAIL: sandbox_extension_issue_file failed\n");
            return 5;
        }
        int64_t h = sandbox_extension_consume(tok);
        free(tok);
        if (h <= 0 || sandbox_extension_release(h) != 0) {
            fprintf(stderr, "FAIL: sandbox_extension_consume/release failed (h=%lld)\n", (long long)h);
            return 6;
        }

        /* 3. SkyLight SLSGetDisplayLink */
        void *dl = SLSGetDisplayLink(0);
        if (!dl) {
            fprintf(stderr, "FAIL: SLSGetDisplayLink returned NULL\n");
            return 7;
        }
        CVDisplayLinkRelease(dl);

        /* 4. Crashpad primitives */
        mach_port_t port = MACH_PORT_NULL;
        if (mach_port_allocate(mach_task_self(), MACH_PORT_RIGHT_RECEIVE, &port) != KERN_SUCCESS) {
            fprintf(stderr, "FAIL: mach_port_allocate failed\n");
            return 8;
        }
        mach_port_deallocate(mach_task_self(), port);

        posix_spawn_file_actions_t fa;
        if (posix_spawn_file_actions_init(&fa) != 0 ||
            posix_spawn_file_actions_addinherit_np(&fa, STDERR_FILENO) != 0) {
            fprintf(stderr, "FAIL: posix_spawn_file_actions_addinherit_np failed\n");
            return 9;
        }
        posix_spawn_file_actions_destroy(&fa);

        char bsdinfo[256];
        int pi = proc_pidinfo(getpid(), 3 /* PROC_PIDTBSDINFO */, 0, bsdinfo, sizeof(bsdinfo));
        if (pi < 0) {
            fprintf(stderr, "FAIL: proc_pidinfo returned %d\n", pi);
            return 10;
        }

        printf("OPENMAC_CHROME_RUNTIME_FIXES_FIXTURE PASS\n");
        return 0;
    }
}
