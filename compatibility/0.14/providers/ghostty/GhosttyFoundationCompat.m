// GhosttyFoundationCompat.m — OpenMacOS Foundation compatibility provider for Ghostty 1.4.0
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdlib.h>

extern id objc_initWeak(id *, id);
extern void objc_destroyWeak(id *);
extern id objc_loadWeakRetained(id *);

// ============================================================================
// 1. NSMeasurementFormatter (_OBJC_CLASS_$_NSMeasurementFormatter + setUnitOptions:)
// ============================================================================
@interface NSMeasurementFormatter : NSFormatter
@property (assign) NSUInteger unitOptions;
@property (assign) NSInteger unitStyle;
@property (copy) NSLocale *locale;
@property (copy) NSNumberFormatter *numberFormatter;
- (NSString *)stringFromMeasurement:(id)measurement;
- (NSString *)stringFromUnit:(id)unit;
@end

@implementation NSMeasurementFormatter {
    NSUInteger _unitOptions;
    NSInteger _unitStyle;
    NSLocale *_locale;
    NSNumberFormatter *_numberFormatter;
}
@synthesize unitOptions = _unitOptions;
@synthesize unitStyle = _unitStyle;
@synthesize locale = _locale;
@synthesize numberFormatter = _numberFormatter;

- (instancetype)init {
    if ((self = [super init])) {
        _unitOptions = 0;
        _unitStyle = 2; // Medium
        _locale = [[NSLocale currentLocale] copy];
        _numberFormatter = [[NSNumberFormatter alloc] init];
    }
    return self;
}

- (NSString *)stringFromUnit:(id)unit {
    if (!unit) return @"";
    if ([unit respondsToSelector:@selector(symbol)]) {
        NSString *sym = [unit performSelector:@selector(symbol)];
        if (sym) return sym;
    }
    return [unit description] ?: @"";
}

- (NSString *)stringFromMeasurement:(id)measurement {
    if (!measurement) return @"";
    return [measurement description] ?: @"";
}

- (void)dealloc {
    [_locale release];
    [_numberFormatter release];
    [super dealloc];
}
@end

// ============================================================================
// 2. Weak-to-Weak NSMapTable (preserving 0.11 PDWeakMap.m semantics)
// ============================================================================
@interface PDGhosttyWeakEntry : NSObject
- (instancetype)initWithKey:(id)key value:(id)value;
- (id)key;
- (id)value;
@end

@implementation PDGhosttyWeakEntry {
    id _key;
    id _value;
}
- (instancetype)initWithKey:(id)key value:(id)value {
    if ((self = [super init])) {
        objc_initWeak(&_key, key);
        objc_initWeak(&_value, value);
    }
    return self;
}
- (id)key { return [objc_loadWeakRetained(&_key) autorelease]; }
- (id)value { return [objc_loadWeakRetained(&_value) autorelease]; }
- (void)dealloc {
    objc_destroyWeak(&_key);
    objc_destroyWeak(&_value);
    [super dealloc];
}
@end

@interface PDGhosttyWeakToWeakMapTable : NSObject
@end

@implementation PDGhosttyWeakToWeakMapTable {
    NSMutableArray *_entries;
}
- (instancetype)init {
    if ((self = [super init])) {
        _entries = [[NSMutableArray alloc] init];
    }
    return self;
}
- (void)prune {
    for (NSInteger i = (NSInteger)[_entries count] - 1; i >= 0; --i) {
        PDGhosttyWeakEntry *e = [_entries objectAtIndex:(NSUInteger)i];
        id k = objc_loadWeakRetained((id *)((char *)e + class_getInstanceSize([NSObject class])));
        (void)k;
        // Safe prune using autoreleasepool so count never retains temporary snapshots
        @autoreleasepool {
            if (![e key] || ![e value]) {
                [_entries removeObjectAtIndex:(NSUInteger)i];
            }
        }
    }
}
- (NSUInteger)count {
    @autoreleasepool {
        [self prune];
        return [_entries count];
    }
}
- (id)objectForKey:(id)key {
    if (!key) return nil;
    for (PDGhosttyWeakEntry *e in _entries) {
        if ([e key] == key) return [e value];
    }
    return nil;
}
- (void)setObject:(id)value forKey:(id)key {
    if (!key) return;
    [self removeObjectForKey:key];
    if (!value) return;
    PDGhosttyWeakEntry *e = [[PDGhosttyWeakEntry alloc] initWithKey:key value:value];
    [_entries addObject:e];
    [e release];
}
- (void)removeObjectForKey:(id)key {
    if (!key) return;
    for (NSInteger i = (NSInteger)[_entries count] - 1; i >= 0; --i) {
        PDGhosttyWeakEntry *e = [_entries objectAtIndex:(NSUInteger)i];
        id k = [e key];
        if (!k || k == key) [_entries removeObjectAtIndex:(NSUInteger)i];
    }
}
- (void)removeAllObjects {
    [_entries removeAllObjects];
}
- (NSEnumerator *)keyEnumerator {
    NSMutableArray *keys = [NSMutableArray array];
    for (PDGhosttyWeakEntry *e in _entries) {
        id k = [e key];
        if (k && [e value]) [keys addObject:k];
    }
    return [keys objectEnumerator];
}
- (NSEnumerator *)objectEnumerator {
    NSMutableArray *vals = [NSMutableArray array];
    for (PDGhosttyWeakEntry *e in _entries) {
        id v = [e value];
        if ([e key] && v) [vals addObject:v];
    }
    return [vals objectEnumerator];
}
- (void)dealloc {
    [_entries release];
    [super dealloc];
}
@end

static id pdWeakToWeakMapTable(id cls, SEL _cmd) {
    (void)cls; (void)_cmd;
    return [[[PDGhosttyWeakToWeakMapTable alloc] init] autorelease];
}

// ============================================================================
// 3. NSFileManager.homeDirectoryForCurrentUser & NSItemProvider helper
// ============================================================================
static NSURL *pdHomeDirectoryForCurrentUser(id fm, SEL _cmd) {
    (void)fm; (void)_cmd;
    const char *home = getenv("HOME");
    NSString *path = (home && home[0]) ? [NSString stringWithUTF8String:home] : NSHomeDirectory();
    if (!path || [path length] == 0) path = @"/var/root";
    return [NSURL fileURLWithPath:path isDirectory:YES];
}

static id pdLoadDataRepForType(id itemProvider, SEL _cmd, NSString *typeIdentifier,
                               void (^completionHandler)(NSData *data, NSError *error)) {
    (void)itemProvider; (void)_cmd; (void)typeIdentifier;
    if (completionHandler) {
        NSError *err = [NSError errorWithDomain:@"NSItemProviderErrorDomain" code:-1000 userInfo:@{}];
        completionHandler(nil, err);
    }
    return nil;
}

static id pdFallbackClassDescription(id obj, SEL _cmd) { (void)obj; (void)_cmd; return nil; }
static id pdFallbackInitWithCommandDesc(id obj, SEL _cmd, id desc) { (void)_cmd; (void)desc; return [obj init]; }

@interface OpenMacGhosttyFoundationCompatLoader : NSObject
@end

@implementation OpenMacGhosttyFoundationCompatLoader
+ (void)load {
    Class mtCls = objc_getClass("NSMapTable");
    if (mtCls) {
        class_addMethod(object_getClass((id)mtCls), sel_registerName("weakToWeakObjectsMapTable"),
                        (IMP)pdWeakToWeakMapTable, "@@:");
    }
    Class fmCls = objc_getClass("NSFileManager");
    if (fmCls) {
        class_addMethod(fmCls, sel_registerName("homeDirectoryForCurrentUser"),
                        (IMP)pdHomeDirectoryForCurrentUser, "@@:");
    }
    Class ipCls = objc_getClass("NSItemProvider");
    if (ipCls) {
        class_addMethod(ipCls, sel_registerName("loadDataRepresentationForTypeIdentifier:completionHandler:"),
                        (IMP)pdLoadDataRepForType, "@@:@@?");
    }
    Class objCls = objc_getClass("NSObject");
    if (objCls) {
        class_addMethod(objCls, sel_registerName("classDescription"), (IMP)pdFallbackClassDescription, "@@:");
    }
    Class scCls = objc_getClass("NSScriptCommand");
    if (scCls) {
        class_addMethod(scCls, sel_registerName("initWithCommandDescription:"), (IMP)pdFallbackInitWithCommandDesc, "@@:@");
    }
}
@end
