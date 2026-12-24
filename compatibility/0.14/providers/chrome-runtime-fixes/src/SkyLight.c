/* OpenMac Chrome runtime fix #3: PrivateFrameworks/SkyLight.framework
 * Replaces PureDarwin 2026.12's 0-returning _SLSGetDisplayLink stub with a real
 * CoreVideo CVDisplayLinkRef backed by CVDisplayLinkCreateWithCGDisplay (with
 * fallback to CVDisplayLinkCreateWithActiveCGDisplays).
 */
#include <stdint.h>
#include <stddef.h>

typedef void *CVDisplayLinkRef;
typedef int32_t CVReturn;
typedef uint32_t CGDirectDisplayID;

extern CVReturn CVDisplayLinkCreateWithCGDisplay(CGDirectDisplayID displayID,
                                                 CVDisplayLinkRef *displayLinkOut);
extern CVReturn CVDisplayLinkCreateWithActiveCGDisplays(CVDisplayLinkRef *displayLinkOut);

__attribute__((visibility("default")))
CVDisplayLinkRef SLSGetDisplayLink(uint32_t displayID) {
    CVDisplayLinkRef link = NULL;
    if (displayID != 0) {
        if (CVDisplayLinkCreateWithCGDisplay(displayID, &link) == 0 && link != NULL) {
            return link;
        }
    }
    if (CVDisplayLinkCreateWithActiveCGDisplays(&link) == 0 && link != NULL) {
        return link;
    }
    return NULL;
}
