#ifndef OMW_SWIFT_BRIDGE_H
#define OMW_SWIFT_BRIDGE_H
#include <CoreGraphics/CoreGraphics.h>
#include <stdint.h>

#ifdef __OBJC__
#import <Foundation/NSObjCRuntime.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSUserDefaults.h>
#import <Foundation/NSFormatter.h>
#import <Foundation/NSCoder.h>
@interface NSItemProvider : NSObject
@end
@interface NSProgress : NSObject
@end

typedef NS_OPTIONS(NSUInteger, NSURLBookmarkCreationOptions) {
    NSURLBookmarkCreationMinimalBookmark = (1UL << 9),
};
typedef NS_OPTIONS(NSUInteger, NSURLBookmarkResolutionOptions) {
    NSURLBookmarkResolutionWithoutUI = (1UL << 8),
};
typedef NSString *NSURLResourceKey;
#endif

typedef struct CATransform3D {
    CGFloat m11, m12, m13, m14;
    CGFloat m21, m22, m23, m24;
    CGFloat m31, m32, m33, m34;
    CGFloat m41, m42, m43, m44;
} CATransform3D;

#endif
