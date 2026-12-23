/* OpenMac Chrome compatibility provider: PrivateFrameworks/login.framework
 * Provides safe, non-crashing screen-lock query symbols dynamically loaded
 * via dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/A/login")
 * by Chromium's enterprise/device signal collectors.
 */
#include <stdint.h>

__attribute__((visibility("default")))
int SACScreenLockEnabled(void) {
    return 0;
}

__attribute__((visibility("default")))
int SACScreenSaverIsRunning(void) {
    return 0;
}

__attribute__((visibility("default")))
int SACScreenSaverStartNow(void) {
    return 0;
}

__attribute__((visibility("default")))
int SACScreenSaverStopNow(void) {
    return 0;
}

__attribute__((visibility("default")))
int SACLockScreenImmediate(void) {
    return 0;
}

__attribute__((visibility("default")))
int SACSwitchToLoginWindow(void) {
    return 0;
}
