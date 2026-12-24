#import <AppKit/NSView.h>
@interface PDFView : NSView
@property (strong) id document;
@property BOOL autoScales;
@property CGFloat scaleFactor;
@end
@implementation PDFView
- (void)dealloc { [_document release]; [super dealloc]; }
@end
