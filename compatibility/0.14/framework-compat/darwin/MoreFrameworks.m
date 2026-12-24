/* Additional clean-room frameworks with local behaviour. */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

@interface NLLanguageRecognizer : NSObject
@property (readonly, copy) NSString *dominantLanguage;
- (void)processString:(NSString *)string;
@end
@implementation NLLanguageRecognizer {
    NSString *_dominantLanguage;
}
- (void)processString:(NSString *)string {
    char lang[8];
    omw_nl_detect_language(string.UTF8String ?: "", lang, sizeof(lang));
    _dominantLanguage = [NSString stringWithUTF8String:lang];
}
- (NSString *)dominantLanguage { return _dominantLanguage; }
@end

@interface NSDataDetector : NSObject
+ (instancetype)dataDetectorWithTypes:(unsigned long long)types error:(NSError **)error;
- (NSArray *)matchesInString:(NSString *)string options:(NSUInteger)options range:(NSRange)range;
@end
@implementation NSDataDetector
+ (instancetype)dataDetectorWithTypes:(unsigned long long)types error:(NSError **)error {
    (void)types; (void)error; return [[self alloc] init];
}
- (NSArray *)matchesInString:(NSString *)string options:(NSUInteger)options range:(NSRange)range {
    (void)options; (void)range;
    char buf[1024];
    omw_data_detect(string.UTF8String ?: "", buf, sizeof(buf));
    if (!buf[0]) return @[];
    return @[ [NSString stringWithUTF8String:buf] ];
}
@end

@interface LPLinkMetadata : NSObject
@property (copy) NSURL *URL;
@property (copy) NSString *title;
@end
@implementation LPLinkMetadata
@end

@interface CMMotionManager : NSObject
@property (readonly, getter=isAccelerometerAvailable) BOOL accelerometerAvailable;
- (void)startAccelerometerUpdates;
- (void)stopAccelerometerUpdates;
@end
@implementation CMMotionManager
- (BOOL)isAccelerometerAvailable {
    omw_accel a;
    omw_motion_accelerometer(&a);
    return a.available ? YES : NO;
}
- (void)startAccelerometerUpdates {}
- (void)stopAccelerometerUpdates {}
@end

@interface CTTelephonyNetworkInfo : NSObject
@property (readonly, copy) NSString *currentRadioAccessTechnology;
@end
@implementation CTTelephonyNetworkInfo
- (NSString *)currentRadioAccessTechnology { return omw_telephony_available() ? @"LTE" : nil; }
@end

@interface QLThumbnailGenerator : NSObject
+ (instancetype)sharedGenerator;
@end
@implementation QLThumbnailGenerator
+ (instancetype)sharedGenerator {
    static QLThumbnailGenerator *g; if (!g) g = [[self alloc] init]; return g;
}
@end

@interface UNMutableNotificationContent : NSObject
@property (copy) NSString *title;
@property (copy) NSString *body;
@end
@implementation UNMutableNotificationContent
@end

@interface UNUserNotificationCenter : NSObject
+ (instancetype)currentNotificationCenter;
- (void)addNotificationRequest:(id)request withCompletionHandler:(void (^)(NSError *))handler;
@end
@implementation UNUserNotificationCenter
+ (instancetype)currentNotificationCenter {
    static UNUserNotificationCenter *c; if (!c) c = [[self alloc] init]; return c;
}
- (void)addNotificationRequest:(id)request withCompletionHandler:(void (^)(NSError *))handler {
    (void)request;
    omw_notify_post("notification", "");
    if (handler) handler(nil);
}
@end

@interface GKARC4RandomSource : NSObject
- (NSInteger)nextIntWithUpperBound:(NSInteger)bound;
@end
@implementation GKARC4RandomSource {
    omw_gk_rng *_rng;
}
- (instancetype)init {
    self = [super init];
    if (self) _rng = omw_gk_rng_create(1);
    return self;
}
- (void)dealloc { omw_gk_rng_destroy(_rng); }
- (NSInteger)nextIntWithUpperBound:(NSInteger)bound {
    return omw_gk_rng_int(_rng, 0, (int)bound - 1);
}
@end
