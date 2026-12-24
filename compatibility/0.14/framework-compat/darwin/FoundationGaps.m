/* Foundation gaps used by many apps: person-name formatting and extension completion.
 * NSPersonNameComponents already exists in PureDarwin Foundation.
 */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

@interface NSPersonNameComponentsFormatter : NSFormatter
@property NSInteger style;
+ (NSString *)localizedStringFromPersonNameComponents:(NSPersonNameComponents *)components
                                               style:(NSInteger)style
                                             options:(NSUInteger)options;
- (NSString *)stringFromPersonNameComponents:(NSPersonNameComponents *)components;
@end

@implementation NSPersonNameComponentsFormatter
+ (NSString *)localizedStringFromPersonNameComponents:(NSPersonNameComponents *)components
                                               style:(NSInteger)style
                                             options:(NSUInteger)options {
    (void)style; (void)options;
    char buf[256];
    omw_person_name_format(components.givenName.UTF8String,
                           components.middleName.UTF8String,
                           components.familyName.UTF8String,
                           buf, sizeof(buf));
    return [NSString stringWithUTF8String:buf];
}
- (NSString *)stringFromPersonNameComponents:(NSPersonNameComponents *)components {
    return [[self class] localizedStringFromPersonNameComponents:components style:self.style options:0];
}
- (NSString *)stringForObjectValue:(id)obj {
    if ([obj isKindOfClass:[NSPersonNameComponents class]]) return [self stringFromPersonNameComponents:obj];
    return nil;
}
@end

@interface NSExtensionContext : NSObject
@property (copy) NSArray *inputItems;
@end
@implementation NSExtensionContext
- (void)completeRequestReturningItems:(NSArray *)items completionHandler:(void (^)(BOOL))handler {
    (void)items;
    int done = 0;
    omw_extension_complete(&done);
    if (handler) handler(done ? YES : NO);
}
- (void)cancelRequestWithError:(NSError *)error { (void)error; }
- (void)openURL:(NSURL *)URL completionHandler:(void (^)(BOOL))completionHandler {
    (void)URL;
    if (completionHandler) completionHandler(NO);
}
@end
