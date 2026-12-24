/* CoreAnimation/QuartzCore companion: real CALayer geometry, tree, opacity, hit testing. */
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include "omw_compat.h"
#import <objc/runtime.h>

/* If native QuartzCore already provides CALayer, this companion still exports
 * OMWCALayer as a drop-in engine used by tests and by apps that bind our dylib. */

@interface OMWCALayer : NSObject {
    omw_layer *_layer;
    NSMutableArray *_subs;
    OMWCALayer *_super;
}
@property CGRect bounds;
@property CGPoint position;
@property CGPoint anchorPoint;
@property float opacity;
@property (getter=isHidden) BOOL hidden;
@property (nonatomic, copy) NSString *name;
@property (readonly) CGRect frame;
@property (readonly) OMWCALayer *superlayer;
- (void)addSublayer:(OMWCALayer *)layer;
- (void)removeFromSuperlayer;
- (NSArray *)sublayers;
- (OMWCALayer *)hitTest:(CGPoint)p;
- (CGPoint)convertPoint:(CGPoint)p toLayer:(OMWCALayer *)layer;
@end

@implementation OMWCALayer
- (instancetype)init {
    self = [super init];
    if (self) {
        _layer = omw_layer_create();
        _subs = [NSMutableArray array];
    }
    return self;
}
- (void)dealloc { omw_layer_destroy(_layer); }
- (void)setBounds:(CGRect)b {
    omw_layer_set_bounds(_layer, omw_rect_make(b.origin.x, b.origin.y, b.size.width, b.size.height));
}
- (CGRect)bounds {
    omw_rect r = omw_layer_bounds(_layer);
    return CGRectMake(r.origin.x, r.origin.y, r.size.width, r.size.height);
}
- (void)setPosition:(CGPoint)p { omw_layer_set_position(_layer, omw_point_make(p.x, p.y)); }
- (CGPoint)position { omw_point p = omw_layer_position(_layer); return CGPointMake(p.x, p.y); }
- (void)setAnchorPoint:(CGPoint)p { omw_layer_set_anchor(_layer, omw_point_make(p.x, p.y)); }
- (CGPoint)anchorPoint { omw_point p = omw_layer_anchor(_layer); return CGPointMake(p.x, p.y); }
- (void)setOpacity:(float)o { omw_layer_set_opacity(_layer, o); }
- (float)opacity { return omw_layer_opacity(_layer); }
- (void)setHidden:(BOOL)h { omw_layer_set_hidden(_layer, h); }
- (BOOL)isHidden { return omw_layer_hidden(_layer); }
- (void)setName:(NSString *)n { _name = [n copy]; omw_layer_set_name(_layer, n.UTF8String); }
- (CGRect)frame {
    omw_rect r = omw_layer_frame(_layer);
    return CGRectMake(r.origin.x, r.origin.y, r.size.width, r.size.height);
}
- (void)addSublayer:(OMWCALayer *)layer {
    if (!layer) return;
    [layer removeFromSuperlayer];
    [_subs addObject:layer];
    omw_layer_add_sublayer(_layer, layer->_layer);
    layer->_super = self;
}
- (void)removeFromSuperlayer {
    if (_super) {
        [_super->_subs removeObject:self];
        omw_layer_remove_from_superlayer(_layer);
        _super = nil;
    }
}
- (NSArray *)sublayers { return [_subs copy]; }
- (OMWCALayer *)superlayer { return _super; }
- (OMWCALayer *)hitTest:(CGPoint)p {
    omw_layer *hit = omw_layer_hit_test(_layer, omw_point_make(p.x, p.y));
    if (!hit) return nil;
    if (hit == _layer) return self;
    for (OMWCALayer *c in _subs) {
        OMWCALayer *h = [c hitTest:p];
        if (h) return h;
    }
    return self;
}
- (CGPoint)convertPoint:(CGPoint)p toLayer:(OMWCALayer *)layer {
    omw_point o = omw_layer_convert_point_to(_layer, omw_point_make(p.x, p.y), layer ? layer->_layer : NULL);
    return CGPointMake(o.x, o.y);
}
@end
