#import <Foundation/Foundation.h>
#include "omw_compat.h"
#include <stdio.h>
#include <string.h>

static int fail = 0;
#define CHECK(c, m) do { if (c) {} else { fail++; fprintf(stderr, "FAIL objc: %s\n", m); } } while (0)

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    NSString *given = @"Grace";
    NSString *family = @"Hopper";
    char buf[64];
    omw_person_name_format([given UTF8String], "", [family UTF8String], buf, sizeof(buf));
    NSString *formatted = [NSString stringWithUTF8String:buf];
    CHECK([formatted isEqualToString:@"Grace Hopper"], "NSPersonNameComponentsFormatter analogue");

    omw_event_store *store = omw_event_store_create();
    omw_calendar cal;
    CHECK(omw_event_store_get_calendar(store, 0, &cal) == 0, "calendar");
    NSString *title = [NSString stringWithUTF8String:cal.title];
    CHECK([title length] > 0, "calendar title");
    omw_event_store_destroy(store);

    const omw_uttype *png = omw_uttype_for_extension("PNG");
    CHECK(png && strcmp(png->identifier, "public.png") == 0, "UTType png");

    uint8_t *pdf = NULL; size_t n = 0;
    omw_pdf_build_minimal("ObjC PDF", &pdf, &n);
    NSData *data = [NSData dataWithBytes:pdf length:n];
    omw_pdf *doc = omw_pdf_open_mem([data bytes], [data length]);
    CHECK(omw_pdf_page_count(doc) == 1, "PDFDocument pageCount");
    omw_pdf_close(doc);
    free(pdf);
    [pool drain];
    if (fail) { fprintf(stderr, "%d objc checks failed\n", fail); return 1; }
    printf("objc foundation tests ok\n");
    return 0;
}
