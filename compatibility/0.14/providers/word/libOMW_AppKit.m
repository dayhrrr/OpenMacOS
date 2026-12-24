#import <AppKit/NSGraphicsContext.h>
#import <AppKit/NSImage.h>
#import <AppKit/NSView.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSAttributedString.h>
#import <Foundation/NSGeometry.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>

void NSDrawNinePartImage(NSRect frame,
                         NSImage *topLeftCorner, NSImage *topEdgeFill, NSImage *topRightCorner,
                         NSImage *leftEdgeFill, NSImage *centerFill, NSImage *rightEdgeFill,
                         NSImage *bottomLeftCorner, NSImage *bottomEdgeFill, NSImage *bottomRightCorner,
                         NSCompositingOperation op, CGFloat alphaFraction, BOOL flipped)
{
    (void)flipped;
    NSSize tl = topLeftCorner ? [topLeftCorner size] : NSZeroSize;
    NSSize tr = topRightCorner ? [topRightCorner size] : NSZeroSize;
    NSSize bl = bottomLeftCorner ? [bottomLeftCorner size] : NSZeroSize;
    NSSize br = bottomRightCorner ? [bottomRightCorner size] : NSZeroSize;
    CGFloat leftW = tl.width > bl.width ? tl.width : bl.width;
    CGFloat rightW = tr.width > br.width ? tr.width : br.width;
    CGFloat topH = tl.height > tr.height ? tl.height : tr.height;
    CGFloat botH = bl.height > br.height ? bl.height : br.height;
    CGFloat midW = frame.size.width - leftW - rightW;
    CGFloat midH = frame.size.height - topH - botH;
    if (midW < 0) midW = 0;
    if (midH < 0) midH = 0;

    if (bottomLeftCorner) [bottomLeftCorner drawInRect:NSMakeRect(frame.origin.x, frame.origin.y, leftW, botH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (bottomEdgeFill) [bottomEdgeFill drawInRect:NSMakeRect(frame.origin.x + leftW, frame.origin.y, midW, botH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (bottomRightCorner) [bottomRightCorner drawInRect:NSMakeRect(frame.origin.x + leftW + midW, frame.origin.y, rightW, botH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (leftEdgeFill) [leftEdgeFill drawInRect:NSMakeRect(frame.origin.x, frame.origin.y + botH, leftW, midH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (centerFill) [centerFill drawInRect:NSMakeRect(frame.origin.x + leftW, frame.origin.y + botH, midW, midH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (rightEdgeFill) [rightEdgeFill drawInRect:NSMakeRect(frame.origin.x + leftW + midW, frame.origin.y + botH, rightW, midH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (topLeftCorner) [topLeftCorner drawInRect:NSMakeRect(frame.origin.x, frame.origin.y + botH + midH, leftW, topH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (topEdgeFill) [topEdgeFill drawInRect:NSMakeRect(frame.origin.x + leftW, frame.origin.y + botH + midH, midW, topH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
    if (topRightCorner) [topRightCorner drawInRect:NSMakeRect(frame.origin.x + leftW + midW, frame.origin.y + botH + midH, rightW, topH) fromRect:NSZeroRect operation:op fraction:alphaFraction];
}

@interface NSMediaLibraryBrowserController : NSObject
@property (getter=isVisible) BOOL visible;
@property NSRect frame;
@property NSUInteger mediaLibraries;
+ (NSMediaLibraryBrowserController *)sharedMediaLibraryBrowserController;
- (void)togglePanel:(id)sender;
@end

@implementation NSMediaLibraryBrowserController
+ (NSMediaLibraryBrowserController *)sharedMediaLibraryBrowserController
{
    static NSMediaLibraryBrowserController *ctrl;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ ctrl = [[self alloc] init]; });
    return ctrl;
}
- (void)togglePanel:(id)sender { (void)sender; self.visible = !self.visible; }
@end

@interface NSScrubberFlowLayout : NSObject
@property CGFloat itemSpacing;
@property NSSize itemSize;
- (void)invalidateLayoutForItemsAtIndexes:(id)invalidItemIndexes;
@end

@implementation NSScrubberFlowLayout
- (instancetype)init
{
    self = [super init];
    if (self) { _itemSpacing = 0.0; _itemSize = NSMakeSize(50.0, 30.0); }
    return self;
}
- (void)invalidateLayoutForItemsAtIndexes:(id)invalidItemIndexes { (void)invalidItemIndexes; }
@end

@interface NSTextAttachmentViewProvider : NSObject
@property (readonly, strong) id textAttachment;
@property (readonly, strong) id textLayoutManager;
@property (readonly, strong) id location;
@property (strong) NSView *view;
@property BOOL tracksTextAttachmentViewBounds;
- (instancetype)initWithTextAttachment:(id)textAttachment parentView:(NSView *)parentView textLayoutManager:(id)textLayoutManager location:(id)location;
- (void)loadView;
- (CGRect)attachmentBoundsForAttributes:(id)attributes location:(id)location textContainer:(id)textContainer proposedLineFragment:(CGRect)proposedLineFragment position:(CGPoint)position;
@end

@implementation NSTextAttachmentViewProvider
- (instancetype)initWithTextAttachment:(id)textAttachment parentView:(NSView *)parentView textLayoutManager:(id)textLayoutManager location:(id)location
{
    (void)parentView;
    self = [super init];
    if (self) {
        _textAttachment = [textAttachment retain];
        _textLayoutManager = [textLayoutManager retain];
        _location = [location retain];
    }
    return self;
}
- (void)loadView {}
- (CGRect)attachmentBoundsForAttributes:(id)attributes location:(id)location textContainer:(id)textContainer proposedLineFragment:(CGRect)proposedLineFragment position:(CGPoint)position
{
    (void)attributes; (void)location; (void)textContainer; (void)proposedLineFragment; (void)position;
    return CGRectZero;
}
- (void)dealloc
{
    [_textAttachment release];
    [_textLayoutManager release];
    [_location release];
    [_view release];
    [super dealloc];
}
@end

@interface NSTextLineFragment : NSObject
@property (readonly, strong) NSAttributedString *attributedString;
@property (readonly) NSRange characterRange;
@property (readonly) CGRect typographicBounds;
@property (readonly) CGPoint glyphOrigin;
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString range:(NSRange)range;
- (void)drawAtPoint:(CGPoint)point inContext:(CGContextRef)context;
@end

@implementation NSTextLineFragment
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString range:(NSRange)range
{
    self = [super init];
    if (self) {
        _attributedString = [attributedString copy];
        _characterRange = range;
    }
    return self;
}
- (CGRect)typographicBounds { return CGRectZero; }
- (CGPoint)glyphOrigin { return CGPointZero; }
- (void)drawAtPoint:(CGPoint)point inContext:(CGContextRef)context { (void)point; (void)context; }
- (void)dealloc { [_attributedString release]; [super dealloc]; }
@end

@interface NSTextLayoutFragment : NSObject
@property (readonly, strong) id textElement;
@property (readonly, strong) id rangeInElement;
@property (readonly, copy) NSArray *textLineFragments;
@property (readonly) CGRect layoutFragmentFrame;
@property (readonly) CGRect renderingSurfaceBounds;
@property (readonly) NSInteger state;
- (instancetype)initWithTextElement:(id)textElement range:(id)rangeInElement;
- (void)drawAtPoint:(CGPoint)point inContext:(CGContextRef)context;
@end

@implementation NSTextLayoutFragment
- (instancetype)initWithTextElement:(id)textElement range:(id)rangeInElement
{
    self = [super init];
    if (self) {
        _textElement = [textElement retain];
        _rangeInElement = [rangeInElement retain];
        _textLineFragments = [@[] retain];
    }
    return self;
}
- (CGRect)layoutFragmentFrame { return CGRectZero; }
- (CGRect)renderingSurfaceBounds { return CGRectZero; }
- (NSInteger)state { return 3; /* NSTextLayoutFragmentStateLayoutAvailable */ }
- (void)drawAtPoint:(CGPoint)point inContext:(CGContextRef)context { (void)point; (void)context; }
- (void)dealloc
{
    [_textElement release];
    [_rangeInElement release];
    [_textLineFragments release];
    [super dealloc];
}
@end

@interface NSTextParagraph : NSObject
@property (readonly, strong) NSAttributedString *attributedString;
@property (readonly, strong) id paragraphContentRange;
@property (readonly, strong) id paragraphSeparatorRange;
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString;
@end

@implementation NSTextParagraph
- (instancetype)initWithAttributedString:(NSAttributedString *)attributedString
{
    self = [super init];
    if (self) _attributedString = [attributedString copy];
    return self;
}
- (id)paragraphContentRange { return nil; }
- (id)paragraphSeparatorRange { return nil; }
- (void)dealloc { [_attributedString release]; [super dealloc]; }
@end
