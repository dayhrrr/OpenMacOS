#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSString.h>

@interface MLDictionaryFeatureProvider : NSObject
@property (readonly, strong) NSDictionary *dictionary;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary error:(NSError **)error;
- (NSSet *)featureNames;
- (id)featureValueForName:(NSString *)featureName;
@end

@implementation MLDictionaryFeatureProvider
- (instancetype)initWithDictionary:(NSDictionary *)dictionary error:(NSError **)error
{
    (void)error;
    self = [super init];
    if (self) _dictionary = [dictionary copy] ?: [[NSDictionary alloc] init];
    return self;
}
- (NSSet *)featureNames
{
    return [NSSet setWithArray:[_dictionary allKeys]];
}
- (id)featureValueForName:(NSString *)featureName
{
    return [_dictionary objectForKey:featureName];
}
- (void)dealloc
{
    [_dictionary release];
    [super dealloc];
}
@end
