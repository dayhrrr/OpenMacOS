#include "omw_compat.h"
#include <stdlib.h>

struct omw_state {
    int64_t value;
};

omw_state *omw_state_i64(int64_t value) {
    omw_state *s = calloc(1, sizeof(*s));
    if (s) s->value = value;
    return s;
}

int64_t omw_state_get(const omw_state *state) {
    return state ? state->value : 0;
}

void omw_state_set(omw_state *state, int64_t value) {
    if (state) state->value = value;
}

void omw_state_destroy(omw_state *state) {
    free(state);
}
