#import <Foundation/NSArray.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>

@interface SFCertificateTrustPanel : NSObject
+ (instancetype)sharedCertificateTrustPanel;
- (NSInteger)runModalForTrust:(void *)trust message:(NSString *)message;
- (void)beginSheetForWindow:(id)window modalDelegate:(id)delegate didEndSelector:(SEL)sel contextInfo:(void *)ctx trust:(void *)trust message:(NSString *)message;
@end
@implementation SFCertificateTrustPanel
+ (instancetype)sharedCertificateTrustPanel
{
    static SFCertificateTrustPanel *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [[self alloc] init]; });
    return p;
}
- (NSInteger)runModalForTrust:(void *)trust message:(NSString *)message
{ (void)trust; (void)message; return 0; /* NSModalResponseCancel */ }
- (void)beginSheetForWindow:(id)window modalDelegate:(id)delegate didEndSelector:(SEL)sel contextInfo:(void *)ctx trust:(void *)trust message:(NSString *)message
{ (void)window; (void)delegate; (void)sel; (void)ctx; (void)trust; (void)message; }
@end

@interface SFChooseIdentityPanel : NSObject
+ (instancetype)sharedChooseIdentityPanel;
- (NSInteger)runModalForIdentities:(NSArray *)identities message:(NSString *)message;
- (void *)identity;
@end
@implementation SFChooseIdentityPanel
+ (instancetype)sharedChooseIdentityPanel
{
    static SFChooseIdentityPanel *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [[self alloc] init]; });
    return p;
}
- (NSInteger)runModalForIdentities:(NSArray *)identities message:(NSString *)message
{ (void)identities; (void)message; return 0; }
- (void *)identity { return NULL; }
@end
