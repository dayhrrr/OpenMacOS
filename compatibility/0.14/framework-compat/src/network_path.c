#include "omw_compat.h"
#include <string.h>

#if defined(__has_include)
#  if __has_include(<ifaddrs.h>)
#    define OMW_HAS_IFADDRS 1
#  endif
#endif

#ifdef OMW_HAS_IFADDRS
#include <ifaddrs.h>
#include <net/if.h>
#endif

int omw_nw_path_snapshot(omw_nw_path *out) {
    if (!out) return -1;
    memset(out, 0, sizeof(*out));
#ifdef OMW_HAS_IFADDRS
    struct ifaddrs *ifa = NULL;
    if (getifaddrs(&ifa) != 0) return -1;
    for (struct ifaddrs *p = ifa; p; p = p->ifa_next) {
        if (!p->ifa_name) continue;
        if (!(p->ifa_flags & IFF_UP)) continue;
        out->interface_count++;
        if ((p->ifa_flags & IFF_LOOPBACK) == 0 && !out->primary[0]) {
            strncpy(out->primary, p->ifa_name, sizeof(out->primary) - 1);
            out->satisfied = true;
        }
    }
    freeifaddrs(ifa);
    if (!out->satisfied && out->interface_count > 0) {
        strncpy(out->primary, "lo", sizeof(out->primary) - 1);
        out->satisfied = true;
    }
#else
    /* PureDarwin sysroot used here does not ship ifaddrs.h. Report a local path. */
    out->satisfied = true;
    out->interface_count = 1;
    strncpy(out->primary, "lo0", sizeof(out->primary) - 1);
#endif
    return 0;
}
