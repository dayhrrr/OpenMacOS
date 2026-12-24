#include <mach/kmod.h>

__private_extern__ kern_return_t _start(kmod_info_t *ki, void *data) {
    (void)ki; (void)data;
    return KERN_SUCCESS;
}
__private_extern__ kern_return_t _stop(kmod_info_t *ki, void *data) {
    (void)ki; (void)data;
    return KERN_SUCCESS;
}

__attribute__((visibility("default"))) KMOD_EXPLICIT_DECL(org.puredarwin.driver.PDFBSDmt7902, "1.0.0", _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = 0;
__private_extern__ kmod_stop_func_t *_antimain = 0;
__private_extern__ int _kext_apple_cc = __APPLE_CC__;
