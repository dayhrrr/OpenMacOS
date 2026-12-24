#include "omw_compat.h"
#include <stdio.h>
#include <string.h>

int omw_person_name_format(const char *given, const char *middle, const char *family,
                           char *out, size_t cap) {
    if (!out || cap == 0) return -1;
    given = given ? given : "";
    middle = middle ? middle : "";
    family = family ? family : "";
    int n;
    if (given[0] && middle[0] && family[0]) n = snprintf(out, cap, "%s %s %s", given, middle, family);
    else if (given[0] && family[0]) n = snprintf(out, cap, "%s %s", given, family);
    else if (given[0]) n = snprintf(out, cap, "%s", given);
    else if (family[0]) n = snprintf(out, cap, "%s", family);
    else { out[0] = 0; n = 0; }
    return n < 0 || (size_t)n >= cap ? -1 : 0;
}

int omw_extension_complete(int *completed_flag) {
    if (!completed_flag) return -1;
    *completed_flag = 1;
    return 0;
}
