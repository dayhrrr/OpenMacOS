#include <stdint.h>
typedef int32_t OSStatus;

OSStatus LSOpenFSRef(const void *inRef, void *outLaunchedRef) {
    (void)inRef;
    (void)outLaunchedRef;
    return -10814; /* kLSApplicationNotFoundErr */
}
