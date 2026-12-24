/* Real local behaviour for remaining offline frameworks. Apple online services stay unavailable. */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

@interface ACAccount : NSObject
@property (copy) NSString *username;
@property (copy) NSString *identifier;
@end
@implementation ACAccount @end

@interface ACAccountStore : NSObject
- (NSArray *)accounts;
- (BOOL)omw_addUsername:(NSString *)username type:(NSString *)type;
@end
@implementation ACAccountStore
- (BOOL)omw_addUsername:(NSString *)username type:(NSString *)type {
    return omw_account_add(username.UTF8String, type.UTF8String) == 0;
}
- (NSArray *)accounts {
    NSMutableArray *out = [NSMutableArray array];
    for (int i = 0; i < omw_account_count(); i++) {
        ACAccount *a = [[ACAccount alloc] init];
        a.username = [NSString stringWithUTF8String:omw_account_username_at(i)];
        a.identifier = a.username;
        [out addObject:a];
    }
    return out;
}
@end

@interface CNContact : NSObject
@property (copy) NSString *givenName;
@property (copy) NSString *familyName;
@end
@implementation CNContact @end

@interface CNContactStore : NSObject
- (BOOL)omw_addGiven:(NSString *)g family:(NSString *)f;
- (NSArray *)omw_allContacts;
@end
@implementation CNContactStore
- (BOOL)omw_addGiven:(NSString *)g family:(NSString *)f {
    return omw_contact_add(g.UTF8String, f.UTF8String) == 0;
}
- (NSArray *)omw_allContacts {
    NSMutableArray *out = [NSMutableArray array];
    for (int i = 0; i < omw_contact_count(); i++) {
        [out addObject:[NSString stringWithUTF8String:omw_contact_name_at(i)]];
    }
    return out;
}
@end

@interface HKHealthStore : NSObject
+ (BOOL)isHealthDataAvailable;
- (BOOL)omw_addSampleType:(NSString *)type value:(double)value;
@end
@implementation HKHealthStore
+ (BOOL)isHealthDataAvailable { return YES; }
- (BOOL)omw_addSampleType:(NSString *)type value:(double)value {
    return omw_health_add_sample(type.UTF8String, value) == 0;
}
@end

@interface HMHomeManager : NSObject
- (BOOL)omw_addAccessory:(NSString *)name;
- (NSInteger)omw_accessoryCount;
@end
@implementation HMHomeManager
- (BOOL)omw_addAccessory:(NSString *)name { return omw_home_add_accessory(name.UTF8String) == 0; }
- (NSInteger)omw_accessoryCount { return omw_home_count(); }
@end

@interface PKPassLibrary : NSObject
+ (BOOL)isPassLibraryAvailable;
- (BOOL)omw_addPassSerial:(NSString *)serial description:(NSString *)desc;
@end
@implementation PKPassLibrary
+ (BOOL)isPassLibraryAvailable { return YES; }
- (BOOL)omw_addPassSerial:(NSString *)serial description:(NSString *)desc {
    return omw_pass_add(serial.UTF8String, desc.UTF8String) == 0;
}
@end

@interface CKContainer : NSObject
+ (instancetype)defaultContainer;
- (BOOL)omw_available;
@end
@implementation CKContainer
+ (instancetype)defaultContainer { return [[self alloc] init]; }
- (BOOL)omw_available { return omw_cloudkit_available() ? YES : NO; }
@end

@interface NETunnelProviderManager : NSObject
- (NSString *)omw_status;
@end
@implementation NETunnelProviderManager
- (NSString *)omw_status {
    char buf[128];
    omw_networkext_status(buf, sizeof(buf));
    return [NSString stringWithUTF8String:buf];
}
@end

@interface SLComposeViewController : NSObject
+ (BOOL)isAvailableForServiceType:(NSString *)service;
- (BOOL)omw_setInitialText:(NSString *)text;
@end
@implementation SLComposeViewController
+ (BOOL)isAvailableForServiceType:(NSString *)service { (void)service; return YES; }
- (BOOL)omw_setInitialText:(NSString *)text {
    return omw_social_compose("local", text.UTF8String) == 0;
}
@end

@interface NSFileProviderManager : NSObject
+ (instancetype)defaultManager;
- (NSString *)omw_listPath:(NSString *)path;
@end
@implementation NSFileProviderManager
+ (instancetype)defaultManager { return [[self alloc] init]; }
- (NSString *)omw_listPath:(NSString *)path {
    char buf[256];
    omw_fileprovider_list(path.UTF8String, buf, sizeof(buf));
    return [NSString stringWithUTF8String:buf];
}
@end
