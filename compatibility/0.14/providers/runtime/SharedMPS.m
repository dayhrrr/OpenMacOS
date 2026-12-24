#import <Foundation/Foundation.h>

@interface MPSImageAreaMax : NSObject
@property (readonly) NSUInteger kernelWidth;
@property (readonly) NSUInteger kernelHeight;
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)kernelWidth kernelHeight:(NSUInteger)kernelHeight;
- (void)encodeToCommandBuffer:(id)commandBuffer sourceTexture:(id)sourceTexture destinationTexture:(id)destinationTexture;
@end

@implementation MPSImageAreaMax
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)kernelWidth kernelHeight:(NSUInteger)kernelHeight {
    (void)device;
    self = [super init];
    if (self) { _kernelWidth = kernelWidth; _kernelHeight = kernelHeight; }
    return self;
}
- (void)encodeToCommandBuffer:(id)commandBuffer sourceTexture:(id)sourceTexture destinationTexture:(id)destinationTexture {
    (void)commandBuffer; (void)sourceTexture; (void)destinationTexture;
}
@end

@interface MPSImageAreaMin : MPSImageAreaMax
@end
@implementation MPSImageAreaMin
@end

@interface MPSImageBox : MPSImageAreaMax
@end
@implementation MPSImageBox
@end

@interface MPSImageConvolution : MPSImageAreaMax
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)kernelWidth kernelHeight:(NSUInteger)kernelHeight weights:(const float *)kernelWeights;
@end
@implementation MPSImageConvolution
- (instancetype)initWithDevice:(id)device kernelWidth:(NSUInteger)kernelWidth kernelHeight:(NSUInteger)kernelHeight weights:(const float *)kernelWeights {
    (void)kernelWeights;
    return [super initWithDevice:device kernelWidth:kernelWidth kernelHeight:kernelHeight];
}
@end
