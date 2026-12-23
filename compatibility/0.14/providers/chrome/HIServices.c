/* OpenMac Chrome compatibility provider:
 * ApplicationServices.framework/Frameworks/HIServices.framework/HIServices
 *
 * PureDarwin 2026.12 implements HIServices / Accessibility (AXUIElement*, AXObserver*,
 * etc.) directly inside ApplicationServices.framework. This subframework dylib
 * re-exports ApplicationServices via LC_REEXPORT_DYLIB so Chrome's dlopen() of
 * HIServices succeeds and resolves all exported AX/HIServices symbols.
 */
#include <stdint.h>

__attribute__((visibility("default")))
uint32_t OpenMacHIServicesCompatVersion(void) {
    return 1;
}
