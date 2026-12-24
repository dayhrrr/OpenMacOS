/* Clean-room SceneKit object graph with a real node tree. No GPU renderer. */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#include "omw_compat.h"

NSString * const SCNErrorDomain = @"SCNErrorDomain";

@interface SCNNode : NSObject {
    omw_scn_node *_node;
    NSMutableArray *_children;
}
@property (nonatomic, copy) NSString *name;
+ (instancetype)node;
- (void)addChildNode:(SCNNode *)child;
- (NSArray *)childNodes;
- (SCNNode *)childNodeWithName:(NSString *)name recursively:(BOOL)recursively;
@end

@implementation SCNNode
+ (instancetype)node { return [[self alloc] init]; }
- (instancetype)init {
    self = [super init];
    if (self) {
        _node = omw_scn_node_create("");
        _children = [NSMutableArray array];
    }
    return self;
}
- (void)dealloc { omw_scn_node_destroy(_node); }
- (void)setName:(NSString *)name {
    _name = [name copy];
    omw_scn_node_destroy(_node);
    _node = omw_scn_node_create(name.UTF8String ?: "");
    for (SCNNode *c in _children) omw_scn_node_add_child(_node, c->_node);
}
- (void)addChildNode:(SCNNode *)child {
    if (!child) return;
    [_children addObject:child];
    omw_scn_node_add_child(_node, child->_node);
}
- (NSArray *)childNodes { return [_children copy]; }
- (SCNNode *)childNodeWithName:(NSString *)name recursively:(BOOL)recursively {
    for (SCNNode *c in _children) {
        if ([c.name isEqualToString:name]) return c;
        if (recursively) {
            SCNNode *f = [c childNodeWithName:name recursively:YES];
            if (f) return f;
        }
    }
    return nil;
}
@end

@interface SCNScene : NSObject
@property (strong) SCNNode *rootNode;
+ (instancetype)scene;
@end
@implementation SCNScene
+ (instancetype)scene { return [[self alloc] init]; }
- (instancetype)init {
    self = [super init];
    if (self) { _rootNode = [SCNNode node]; _rootNode.name = @"root"; }
    return self;
}
@end

@interface SCNView : NSView
@property (strong) SCNScene *scene;
@property BOOL allowsCameraControl;
@end
@implementation SCNView
@end

@interface SCNGeometry : NSObject @end
@implementation SCNGeometry @end
@interface SCNBox : SCNGeometry
@property CGFloat width, height, length;
+ (instancetype)boxWithWidth:(CGFloat)w height:(CGFloat)h length:(CGFloat)l chamferRadius:(CGFloat)c;
@end
@implementation SCNBox
+ (instancetype)boxWithWidth:(CGFloat)w height:(CGFloat)h length:(CGFloat)l chamferRadius:(CGFloat)c {
    SCNBox *b = [[self alloc] init];
    b.width = w; b.height = h; b.length = l; (void)c;
    return b;
}
@end
@interface SCNSphere : SCNGeometry
@property CGFloat radius;
+ (instancetype)sphereWithRadius:(CGFloat)r;
@end
@implementation SCNSphere
+ (instancetype)sphereWithRadius:(CGFloat)r { SCNSphere *s = [[self alloc] init]; s.radius = r; return s; }
@end
@interface SCNMaterial : NSObject @end
@implementation SCNMaterial @end
@interface SCNLight : NSObject
@property (copy) NSString *type;
@end
@implementation SCNLight @end
@interface SCNCamera : NSObject
@property CGFloat zNear, zFar;
@end
@implementation SCNCamera
- (instancetype)init { self = [super init]; if (self) { _zNear = 1; _zFar = 100; } return self; }
@end
