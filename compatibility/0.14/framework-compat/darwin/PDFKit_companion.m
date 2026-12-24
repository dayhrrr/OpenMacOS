/* Thin PDFKit companion: PDFPage backed by a real PDF parser.
 * Native PureDarwin PDFKit already exports PDFDocument, so this dylib does not redefine it.
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#include "omw_compat.h"

@interface PDFPage : NSObject {
    NSData *_data;
    omw_pdf *_doc;
    int _index;
}
- (instancetype)initWithPDFData:(NSData *)data index:(NSInteger)index;
- (NSInteger)pageIndex;
- (NSRect)boundsForBox:(NSInteger)box;
- (NSString *)string;
- (NSUInteger)numberOfCharacters;
@end

@implementation PDFPage
- (instancetype)initWithPDFData:(NSData *)data index:(NSInteger)index {
    self = [super init];
    if (self) {
        _data = data;
        _doc = omw_pdf_open_mem(data.bytes, data.length);
        _index = (int)index;
        if (!_doc) return nil;
    }
    return self;
}
- (void)dealloc { omw_pdf_close(_doc); }
- (NSInteger)pageIndex { return _index; }
- (NSRect)boundsForBox:(NSInteger)box {
    (void)box;
    omw_rect r;
    if (!_doc || omw_pdf_page_box(_doc, _index, &r) != 0) return NSZeroRect;
    return NSMakeRect(r.origin.x, r.origin.y, r.size.width, r.size.height);
}
- (NSString *)string {
    char *t = omw_pdf_page_text(_doc, _index);
    NSString *s = t ? [NSString stringWithUTF8String:t] : @"";
    free(t);
    return s;
}
- (NSUInteger)numberOfCharacters { return self.string.length; }
@end
