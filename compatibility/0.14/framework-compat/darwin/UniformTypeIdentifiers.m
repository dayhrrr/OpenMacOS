/* Clean-room UniformTypeIdentifiers using the public UTI table. */
#import <Foundation/Foundation.h>
#include "omw_compat.h"

@interface UTType : NSObject
@property (readonly, copy) NSString *identifier;
@property (readonly, copy) NSString *preferredMIMEType;
@property (readonly, copy) NSString *preferredFilenameExtension;
+ (instancetype)typeWithIdentifier:(NSString *)identifier;
+ (instancetype)typeWithFilenameExtension:(NSString *)ext;
+ (instancetype)typeWithMIMEType:(NSString *)mime;
- (BOOL)conformsToType:(UTType *)parent;
@end

@implementation UTType {
    NSString *_identifier;
}
+ (instancetype)typeWithIdentifier:(NSString *)identifier {
    const omw_uttype *t = omw_uttype_find(identifier.UTF8String);
    if (!t) return nil;
    UTType *u = [[self alloc] init];
    u->_identifier = [identifier copy];
    return u;
}
+ (instancetype)typeWithFilenameExtension:(NSString *)ext {
    const omw_uttype *t = omw_uttype_for_extension(ext.UTF8String);
    return t ? [self typeWithIdentifier:[NSString stringWithUTF8String:t->identifier]] : nil;
}
+ (instancetype)typeWithMIMEType:(NSString *)mime {
    const omw_uttype *t = omw_uttype_for_mime(mime.UTF8String);
    return t ? [self typeWithIdentifier:[NSString stringWithUTF8String:t->identifier]] : nil;
}
- (NSString *)identifier { return _identifier; }
- (NSString *)preferredMIMEType {
    const omw_uttype *t = omw_uttype_find(_identifier.UTF8String);
    return t && t->mime ? [NSString stringWithUTF8String:t->mime] : nil;
}
- (NSString *)preferredFilenameExtension {
    const omw_uttype *t = omw_uttype_find(_identifier.UTF8String);
    return t && t->extension ? [NSString stringWithUTF8String:t->extension] : nil;
}
- (BOOL)conformsToType:(UTType *)parent {
    return omw_uttype_conforms(_identifier.UTF8String, parent.identifier.UTF8String);
}
- (BOOL)isEqual:(id)obj {
    return [obj isKindOfClass:[UTType class]] && [_identifier isEqualToString:[(UTType *)obj identifier]];
}
@end

NSString * const UTTagClassFilenameExtension = @"public.filename-extension";
NSString * const UTTagClassMIMEType = @"public.mime-type";
