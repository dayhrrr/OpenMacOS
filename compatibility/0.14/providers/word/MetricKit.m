#import <Foundation/NSArray.h>
#import <Foundation/NSData.h>
#import <Foundation/NSDate.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSJSONSerialization.h>
#import <Foundation/NSMeasurement.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import <dispatch/dispatch.h>

@protocol MXMetricManagerSubscriber <NSObject>
@optional
- (void)didReceiveMetricPayloads:(NSArray *)payloads;
- (void)didReceiveDiagnosticPayloads:(NSArray *)payloads;
@end

@interface MXMetaData : NSObject
@property (readonly, strong) NSString *regionFormat;
@property (readonly, strong) NSString *osVersion;
@property (readonly, strong) NSString *deviceType;
@property (readonly, strong) NSString *applicationBuildVersion;
@property (readonly, strong) NSString *platformArchitecture;
- (NSData *)JSONRepresentation;
- (NSDictionary *)dictionaryRepresentation;
@end

@implementation MXMetaData
- (NSString *)regionFormat { return @"US"; }
- (NSString *)osVersion { return @"macOS 26.5"; }
- (NSString *)deviceType { return @"Mac"; }
- (NSString *)applicationBuildVersion { return @"1.0"; }
- (NSString *)platformArchitecture { return @"x86_64"; }
- (NSDictionary *)dictionaryRepresentation
{
    return @{
        @"regionFormat": [self regionFormat],
        @"osVersion": [self osVersion],
        @"deviceType": [self deviceType],
        @"applicationBuildVersion": [self applicationBuildVersion],
        @"platformArchitecture": [self platformArchitecture],
    };
}
- (NSData *)JSONRepresentation
{
    return [NSJSONSerialization dataWithJSONObject:[self dictionaryRepresentation] options:0 error:nil] ?: [NSData data];
}
@end

@interface MXCallStackTree : NSObject
- (NSData *)JSONRepresentation;
@end

@implementation MXCallStackTree
- (NSData *)JSONRepresentation
{
    return [@"{}" dataUsingEncoding:NSUTF8StringEncoding];
}
@end

@interface MXDiagnostic : NSObject
@property (readonly, strong) MXMetaData *metaData;
@property (readonly, strong) NSString *applicationVersion;
- (NSData *)JSONRepresentation;
- (NSDictionary *)dictionaryRepresentation;
@end

@implementation MXDiagnostic
- (MXMetaData *)metaData { return [[[MXMetaData alloc] init] autorelease]; }
- (NSString *)applicationVersion { return @"1.0"; }
- (NSDictionary *)dictionaryRepresentation { return @{}; }
- (NSData *)JSONRepresentation { return [@"{}" dataUsingEncoding:NSUTF8StringEncoding]; }
@end

@interface MXCrashDiagnostic : MXDiagnostic
@property (readonly, strong) MXCallStackTree *callStackTree;
@property (readonly, strong) NSString *terminationReason;
@property (readonly, strong) NSString *virtualMemoryRegionInfo;
@property (readonly, strong) NSNumber *exceptionType;
@property (readonly, strong) NSNumber *exceptionCode;
@property (readonly, strong) NSNumber *signal;
@end

@implementation MXCrashDiagnostic
- (MXCallStackTree *)callStackTree { return [[[MXCallStackTree alloc] init] autorelease]; }
- (NSString *)terminationReason { return nil; }
- (NSString *)virtualMemoryRegionInfo { return nil; }
- (NSNumber *)exceptionType { return nil; }
- (NSNumber *)exceptionCode { return nil; }
- (NSNumber *)signal { return nil; }
@end

@interface MXHangDiagnostic : MXDiagnostic
@property (readonly, strong) MXCallStackTree *callStackTree;
@property (readonly, strong) id hangDuration;
@end

@implementation MXHangDiagnostic
- (MXCallStackTree *)callStackTree { return [[[MXCallStackTree alloc] init] autorelease]; }
- (id)hangDuration { return nil; }
@end

@interface MXCPUExceptionDiagnostic : MXDiagnostic
@property (readonly, strong) MXCallStackTree *callStackTree;
@property (readonly, strong) id totalCPUTime;
@property (readonly, strong) id totalSampledTime;
@end

@implementation MXCPUExceptionDiagnostic
- (MXCallStackTree *)callStackTree { return [[[MXCallStackTree alloc] init] autorelease]; }
- (id)totalCPUTime { return nil; }
- (id)totalSampledTime { return nil; }
@end

@interface MXDiskWriteExceptionDiagnostic : MXDiagnostic
@property (readonly, strong) MXCallStackTree *callStackTree;
@property (readonly, strong) id totalWritesCaused;
@end

@implementation MXDiskWriteExceptionDiagnostic
- (MXCallStackTree *)callStackTree { return [[[MXCallStackTree alloc] init] autorelease]; }
- (id)totalWritesCaused { return nil; }
@end

@interface MXMetricPayload : NSObject
@property (readonly, strong) NSString *latestApplicationVersion;
@property (readonly) BOOL includesMultipleApplicationVersions;
@property (readonly, strong) NSDate *timeStampBegin;
@property (readonly, strong) NSDate *timeStampEnd;
@property (readonly, strong) MXMetaData *metaData;
- (NSData *)JSONRepresentation;
- (NSDictionary *)dictionaryRepresentation;
@end

@implementation MXMetricPayload
- (NSString *)latestApplicationVersion { return @"1.0"; }
- (BOOL)includesMultipleApplicationVersions { return NO; }
- (NSDate *)timeStampBegin { return [NSDate date]; }
- (NSDate *)timeStampEnd { return [NSDate date]; }
- (MXMetaData *)metaData { return [[[MXMetaData alloc] init] autorelease]; }
- (NSDictionary *)dictionaryRepresentation { return @{}; }
- (NSData *)JSONRepresentation { return [@"{}" dataUsingEncoding:NSUTF8StringEncoding]; }
@end

@interface MXDiagnosticPayload : NSObject
@property (readonly, strong) NSArray *cpuExceptionDiagnostics;
@property (readonly, strong) NSArray *diskWriteExceptionDiagnostics;
@property (readonly, strong) NSArray *hangDiagnostics;
@property (readonly, strong) NSArray *crashDiagnostics;
@property (readonly, strong) NSDate *timeStampBegin;
@property (readonly, strong) NSDate *timeStampEnd;
- (NSData *)JSONRepresentation;
- (NSDictionary *)dictionaryRepresentation;
@end

@implementation MXDiagnosticPayload
- (NSArray *)cpuExceptionDiagnostics { return @[]; }
- (NSArray *)diskWriteExceptionDiagnostics { return @[]; }
- (NSArray *)hangDiagnostics { return @[]; }
- (NSArray *)crashDiagnostics { return @[]; }
- (NSDate *)timeStampBegin { return [NSDate date]; }
- (NSDate *)timeStampEnd { return [NSDate date]; }
- (NSDictionary *)dictionaryRepresentation { return @{}; }
- (NSData *)JSONRepresentation { return [@"{}" dataUsingEncoding:NSUTF8StringEncoding]; }
@end

@interface MXMetricManager : NSObject
@property (class, readonly, strong) MXMetricManager *sharedManager;
@property (readonly, strong) NSArray *pastPayloads;
@property (readonly, strong) NSArray *pastDiagnosticPayloads;
- (void)addSubscriber:(id<MXMetricManagerSubscriber>)subscriber;
- (void)removeSubscriber:(id<MXMetricManagerSubscriber>)subscriber;
@end

@implementation MXMetricManager {
    NSMutableArray *_subscribers;
}
+ (MXMetricManager *)sharedManager
{
    static MXMetricManager *mgr;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ mgr = [[self alloc] init]; });
    return mgr;
}
- (instancetype)init
{
    self = [super init];
    if (self) _subscribers = [[NSMutableArray alloc] init];
    return self;
}
- (NSArray *)pastPayloads { return @[]; }
- (NSArray *)pastDiagnosticPayloads { return @[]; }
- (void)addSubscriber:(id<MXMetricManagerSubscriber>)subscriber
{
    if (!subscriber) return;
    @synchronized(self) {
        if (![_subscribers containsObject:subscriber]) [_subscribers addObject:subscriber];
    }
}
- (void)removeSubscriber:(id<MXMetricManagerSubscriber>)subscriber
{
    if (!subscriber) return;
    @synchronized(self) {
        [_subscribers removeObject:subscriber];
    }
}
- (void)dealloc
{
    [_subscribers release];
    [super dealloc];
}
@end
