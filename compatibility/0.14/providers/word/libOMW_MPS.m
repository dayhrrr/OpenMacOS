#import <Foundation/NSObject.h>

@interface MPSImageAreaMax : NSObject
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)w kernelHeight:(NSUInteger)h;
- (void)encodeToCommandBuffer:(id)cb sourceTexture:(id)src destinationTexture:(id)dst;
@end
@implementation MPSImageAreaMax
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)w kernelHeight:(NSUInteger)h
{ (void)device; (void)w; (void)h; return [super init]; }
- (void)encodeToCommandBuffer:(id)cb sourceTexture:(id)src destinationTexture:(id)dst
{ (void)cb; (void)src; (void)dst; }
@end

@interface MPSImageAreaMin : MPSImageAreaMax
@end
@implementation MPSImageAreaMin
@end

@interface MPSImageBox : MPSImageAreaMax
@end
@implementation MPSImageBox
@end

@interface MPSImageConvolution : NSObject
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)w kernelHeight:(NSUInteger)h weights:(const float *)weights;
- (void)encodeToCommandBuffer:(id)cb sourceTexture:(id)src destinationTexture:(id)dst;
@end
@implementation MPSImageConvolution
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)w kernelHeight:(NSUInteger)h weights:(const float *)weights
{ (void)device; (void)w; (void)h; (void)weights; return [super init]; }
- (void)encodeToCommandBuffer:(id)cb sourceTexture:(id)src destinationTexture:(id)dst
{ (void)cb; (void)src; (void)dst; }
@end
