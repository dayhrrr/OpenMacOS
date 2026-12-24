/* Guest-side load check for OpenMac compatibility dylibs and native AppKit. */
#include <dlfcn.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int g_fail;

static void expect(int cond, const char *msg) {
    if (cond) printf("PASS %s\n", msg);
    else {
        printf("FAIL %s\n", msg);
        g_fail++;
    }
}

static void *must_dlopen(const char *path) {
    void *h = dlopen(path, RTLD_NOW);
    if (!h) printf("dlopen %s: %s\n", path, dlerror());
    expect(h != NULL, path);
    return h;
}

int main(void) {
    printf("omw-guest-check start\n");
    setenv("XDG_RUNTIME_DIR", "/var/run/user/0", 0);
    setenv("WAYLAND_DISPLAY", "wayland-0", 0);

    void *sqlite = must_dlopen("/usr/lib/libsqlite3.dylib");
    if (sqlite) {
        int (*open_db)(const char *, void **) = dlsym(sqlite, "sqlite3_open");
        int (*exec)(void *, const char *, void *, void *, char **) = dlsym(sqlite, "sqlite3_exec");
        int (*close_db)(void *) = dlsym(sqlite, "sqlite3_close");
        void *db = NULL;
        expect(open_db && open_db(":memory:", &db) == 0 && db, "sqlite3_open memory");
        if (db && exec) {
            expect(exec(db, "create table t(x); insert into t values(42);", NULL, NULL, NULL) == 0,
                   "sqlite3_exec");
        }
        if (db && close_db) close_db(db);
    }

    void *xml = must_dlopen("/usr/lib/libxml2.2.dylib");
    if (xml) {
        typedef void *(*read_fn)(const char *, int, const char *, const char *, int);
        read_fn parse = (read_fn)dlsym(xml, "xmlReadMemory");
        void *(*root)(void *) = dlsym(xml, "xmlDocGetRootElement");
        void (*freedoc)(void *) = dlsym(xml, "xmlFreeDoc");
        const char *doc = "<root><item>ok</item></root>";
        void *d = parse ? parse(doc, (int)strlen(doc), NULL, NULL, 0) : NULL;
        expect(d != NULL, "xmlReadMemory");
        if (d && root) expect(root(d) != NULL, "xmlDocGetRootElement");
        if (d && freedoc) freedoc(d);
    }

    void *ek = dlopen("/System/Library/Frameworks/EventKit.framework/Versions/A/EventKit", RTLD_NOW);
    if (!ek) ek = dlopen("/System/Library/Frameworks/EventKit.framework/EventKit", RTLD_NOW);
    expect(ek != NULL, "EventKit load");
    if (ek) {
        Class cls = objc_getClass("EKEventStore");
        expect(cls != Nil, "EKEventStore class");
        if (cls) {
            id store = ((id (*)(id, SEL))objc_msgSend)((id)cls, sel_registerName("new"));
            expect(store != nil, "EKEventStore new");
            if (store) {
                id cals = ((id (*)(id, SEL, unsigned long))objc_msgSend)(store, sel_registerName("calendarsForEntityType:"), 0);
                expect(cals != nil, "EKEventStore calendars");
            }
        }
    }

    void *appkit = dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_NOW);
    expect(appkit != NULL, "AppKit load");
    Class nsapp = objc_getClass("NSApplication");
    Class nswin = objc_getClass("NSWindow");
    expect(nsapp != Nil, "NSApplication class");
    expect(nswin != Nil, "NSWindow class");

    void *launch = dlopen("/usr/lib/libOMW_AppKitLaunch.dylib", RTLD_NOW);
    expect(launch != NULL, "AppKit launch companion");
    if (launch) {
        int (*smoke)(void) = dlsym(launch, "omw_appkit_launch_smoke");
        if (smoke) {
            int rc = smoke();
            printf("cocoa smoke rc=%d\n", rc);
            expect(rc == 0, "cocoa window smoke");
        }
    }

    printf("omw-guest-check done fail=%d\n", g_fail);
    return g_fail ? 1 : 0;
}
