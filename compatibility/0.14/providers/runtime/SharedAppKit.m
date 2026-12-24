#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>

void NSDrawNinePartImage(
    NSRect frame,
    NSImage *topLeftCorner,
    NSImage *topEdgeFill,
    NSImage *topRightCorner,
    NSImage *leftEdgeFill,
    NSImage *centerFill,
    NSImage *rightEdgeFill,
    NSImage *bottomLeftCorner,
    NSImage *bottomEdgeFill,
    NSImage *bottomRightCorner,
    NSCompositingOperation op,
    CGFloat alphaFraction,
    BOOL flipped
) {
    (void)topLeftCorner; (void)topEdgeFill; (void)topRightCorner;
    (void)leftEdgeFill; (void)rightEdgeFill;
    (void)bottomLeftCorner; (void)bottomEdgeFill; (void)bottomRightCorner;
    (void)flipped;
    if (centerFill) {
        [centerFill drawInRect:frame fromRect:NSZeroRect operation:op fraction:alphaFraction];
    }
}

@interface NSMediaLibraryBrowserController : NSObject
@property (getter=isVisible) BOOL visible;
@property NSRect frame;
@property NSUInteger mediaLibraries;
+ (instancetype)sharedMediaLibraryBrowserController;
- (IBAction)togglePanel:(id)sender;
@end

@implementation NSMediaLibraryBrowserController
+ (instancetype)sharedMediaLibraryBrowserController {
    static NSMediaLibraryBrowserController *shared = nil;
    if (!shared) shared = [[self alloc] init];
    return shared;
}
- (IBAction)togglePanel:(id)sender { (void)sender; self.visible = !self.visible; }
@end

@interface NSScrubberFlowLayout : NSObject
@property NSSize itemSize;
@property CGFloat itemSpacing;
- (void)invalidateLayoutForItemsAtIndexes:(NSIndexSet *)invalidItemIndexes;
@end

@implementation NSScrubberFlowLayout
- (instancetype)init {
    self = [super init];
    if (self) { _itemSize = NSMakeSize(50, 30); _itemSpacing = 0; }
    return self;
}
- (void)invalidateLayoutForItemsAtIndexes:(NSIndexSet *)invalidItemIndexes { (void)invalidItemIndexes; }
@end

@interface NSTextAttachmentViewProvider : NSObject
@property (weak, readonly) id textAttachment;
@property (weak, readonly) id textLayoutManager;
@property (readonly) id location;
@property (strong) NSView *view;
@property BOOL tracksTextAttachmentViewBounds;
- (instancetype)initWithTextAttachment:(id)textAttachment parentView:(NSView *)parentView textLayoutManager:(id)textLayoutManager location:(id)location;
- (void)loadView;
- (NSRect)attachmentBoundsForAttributes:(NSDictionary *)attributes location:(id)location textContainer:(id)textContainer proposedLineFragment:(NSRect)proposedLineFragment position:(NSPoint)position;
@end

@implementation NSTextAttachmentViewProvider
- (instancetype)initWithTextAttachment:(id)textAttachment parentView:(NSView *)parentView textLayoutManager:(id)textLayoutManager location:(id)location {
    (void)parentView;
    self = [super init];
    if (self) { _textAttachment = textAttachment; _textLayoutManager = textLayoutManager; _location = location; }
    return self;
}
- (void)loadView {}
- (NSRect)attachmentBoundsForAttributes:(NSDictionary *)attributes location:(id)location textContainer:(id)textContainer proposedLineFragment:(NSRect)proposedLineFragment position:(NSPoint)position {
    (void)attributes; (void)location; (void)textContainer; (void)proposedLineFragment; (void)position;
    return NSZeroRect;
}
@end

@interface NSTextLineFragment : NSObject
@property (readonly, copy) NSAttributedString *attributedString;
@property (readonly) NSRange characterRange;
@property (readonly) NSRect typographicBounds;
@property (readonly) NSPoint glyphOrigin;
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString range:(NSRange)range;
- (void)drawAtPoint:(NSPoint)point inContext:(CGContextRef)context;
@end

@implementation NSTextLineFragment
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString range:(NSRange)range {
    self = [super init];
    if (self) { _attributedString = [attributedString copy]; _characterRange = range; }
    return self;
}
- (void)drawAtPoint:(NSPoint)point inContext:(CGContextRef)context { (void)point; (void)context; }
@end

@interface NSTextLayoutFragment : NSObject
@property (weak, readonly) id textLayoutManager;
@property (weak, readonly) id textElement;
@property (readonly) id rangeInElement;
@property (readonly, copy) NSArray<NSTextLineFragment *> *textLineFragments;
@property (readonly) NSRect layoutFragmentFrame;
@property (readonly) NSRect renderingSurfaceBounds;
@property (readonly) NSUInteger state;
- (instancetype)initWithTextElement:(id)textElement range:(id)rangeInElement;
- (void)drawAtPoint:(NSPoint)point inContext:(CGContextRef)context;
@end

@implementation NSTextLayoutFragment
- (instancetype)initWithTextElement:(id)textElement range:(id)rangeInElement {
    self = [super init];
    if (self) { _textElement = textElement; _rangeInElement = rangeInElement; _textLineFragments = @[]; }
    return self;
}
- (void)drawAtPoint:(NSPoint)point inContext:(CGContextRef)context { (void)point; (void)context; }
@end

@interface NSTextParagraph : NSObject
@property (readonly, copy) NSAttributedString *attributedString;
@property (readonly) id paragraphContentRange;
@property (readonly) id paragraphSeparatorRange;
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString;
@end

@implementation NSTextParagraph
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString {
    self = [super init];
    if (self) { _attributedString = [attributedString copy]; }
    return self;
}
@end
