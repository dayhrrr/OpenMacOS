#import <AppKit/AppKit.h>
#import <stdio.h>

extern int omw_appkit_launch_smoke(void);

int main(int argc, const char **argv) {
    (void)argc;
    (void)argv;
    int rc = omw_appkit_launch_smoke();
    fprintf(stderr, "omw-cocoa-smoke rc=%d\n", rc);
    if (rc == 0) [NSApp run];
    return rc;
}
