
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static char kOpenMacIdentifierKey;
static char kOpenMacBorderedKey;
static char kOpenMacNavigationalKey;
static char kOpenMacTitleKey;

static void openmac_nsstatusitem_update(id self, SEL _cmd) {
    (void)self;
    (void)_cmd;
}

static id openmac_get_identifier(id self, SEL _cmd) {
    (void)_cmd;
    return objc_getAssociatedObject(self, &kOpenMacIdentifierKey);
}

static void openmac_set_identifier(id self, SEL _cmd, id ident) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOpenMacIdentifierKey, ident, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static BOOL openmac_get_bordered(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOpenMacBorderedKey);
    return n ? [n boolValue] : NO;
}

static void openmac_set_bordered(id self, SEL _cmd, BOOL bordered) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOpenMacBorderedKey, [NSNumber numberWithBool:bordered], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL openmac_get_navigational(id self, SEL _cmd) {
    (void)_cmd;
    NSNumber *n = objc_getAssociatedObject(self, &kOpenMacNavigationalKey);
    return n ? [n boolValue] : NO;
}

static void openmac_set_navigational(id self, SEL _cmd, BOOL nav) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOpenMacNavigationalKey, [NSNumber numberWithBool:nav], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static id openmac_get_title(id self, SEL _cmd) {
    (void)_cmd;
    id t = objc_getAssociatedObject(self, &kOpenMacTitleKey);
    return t ? t : @"";
}

static void openmac_set_title(id self, SEL _cmd, id title) {
    (void)_cmd;
    objc_setAssociatedObject(self, &kOpenMacTitleKey, title, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

static void add_if_missing(Class cls, const char *selName, IMP imp, const char *types) {
    if (!cls) return;
    SEL sel = sel_registerName(selName);
    if (!class_respondsToSelector(cls, sel)) {
        class_addMethod(cls, sel, imp, types);
    }
}

__attribute__((constructor))
static void openmac_install_appkit_runtime_fixes(void) {
    add_if_missing(objc_getClass("NSStatusItem"), "_update", (IMP)openmac_nsstatusitem_update, "v@:");

    Class tbCls = objc_getClass("NSTitlebarAccessoryViewController");
    add_if_missing(tbCls, "identifier", (IMP)openmac_get_identifier, "@@:");
    add_if_missing(tbCls, "setIdentifier:", (IMP)openmac_set_identifier, "v@:@");

    Class itemCls = objc_getClass("NSToolbarItem");
    add_if_missing(itemCls, "isBordered", (IMP)openmac_get_bordered, "c@:");
    add_if_missing(itemCls, "setBordered:", (IMP)openmac_set_bordered, "v@:c");
    add_if_missing(itemCls, "isNavigational", (IMP)openmac_get_navigational, "c@:");
    add_if_missing(itemCls, "setNavigational:", (IMP)openmac_set_navigational, "v@:c");
    add_if_missing(itemCls, "title", (IMP)openmac_get_title, "@@:");
    add_if_missing(itemCls, "setTitle:", (IMP)openmac_set_title, "v@:@");
}
