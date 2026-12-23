/* OpenMac Chrome compatibility provider: PrivateFrameworks/ViewBridge.framework
 * Provides minimal safe Objective-C classes dynamically probed by Chromium via
 * dlopen("/System/Library/PrivateFrameworks/ViewBridge.framework/Versions/A/ViewBridge").
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>

__attribute__((visibility("default")))
@interface NSRemoteView : NSView
@property(copy) NSString *serviceName;
@property(copy) NSString *serviceSubclassName;
@property(assign) id delegate;
- (void)advanceToConfigPhaseIfNeeded:(void (^)(NSError *error))completion;
- (void)retreatToConfigPhase;
@end

@implementation NSRemoteView
@synthesize serviceName = _serviceName;
@synthesize serviceSubclassName = _serviceSubclassName;
@synthesize delegate = _delegate;

- (void)advanceToConfigPhaseIfNeeded:(void (^)(NSError *error))completion {
    if (completion) {
        NSError *err = [NSError errorWithDomain:@"com.apple.ViewBridge"
                                           code:-1
                                       userInfo:nil];
        completion(err);
    }
}

- (void)retreatToConfigPhase {
}

- (void)dealloc {
    [_serviceName release];
    [_serviceSubclassName release];
    [super dealloc];
}
@end

__attribute__((visibility("default")))
@interface NSRemoteViewController : NSViewController
@property(copy) NSString *serviceBundleIdentifier;
@property(copy) NSString *serviceViewControllerClassName;
@end

@implementation NSRemoteViewController
@synthesize serviceBundleIdentifier = _serviceBundleIdentifier;
@synthesize serviceViewControllerClassName = _serviceViewControllerClassName;

- (void)dealloc {
    [_serviceBundleIdentifier release];
    [_serviceViewControllerClassName release];
    [super dealloc];
}
@end

__attribute__((visibility("default")))
@interface NSViewBridge : NSObject
- (id)objectForKey:(NSString *)key;
- (void)setObject:(id)obj forKey:(NSString *)key;
@end

@implementation NSViewBridge
- (id)objectForKey:(NSString *)key {
    (void)key;
    return nil;
}
- (void)setObject:(id)obj forKey:(NSString *)key {
    (void)obj;
    (void)key;
}
@end
