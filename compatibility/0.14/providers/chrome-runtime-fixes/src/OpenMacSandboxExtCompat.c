/* OpenMac Chrome runtime fix #2: Real userland token table for
 * sandbox_extension_issue_file / sandbox_extension_consume / sandbox_extension_release.
 *
 * Replaces PureDarwin 2026.12 libsystem_c.dylib ENOTSUP stubs via LC_REEXPORT_DYLIB
 * prepended ahead of libsystem_c.dylib in libSystem.B.dylib.
 */
#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define OPENMAC_MAX_SB_HANDLES 4096

typedef struct {
    int64_t handle;
    char *token;
    int active;
} OpenMacSandboxHandle;

static pthread_mutex_t g_sb_lock = PTHREAD_MUTEX_INITIALIZER;
static OpenMacSandboxHandle g_sb_handles[OPENMAC_MAX_SB_HANDLES];
static uint64_t g_sb_next_token_id = 1;
static int64_t g_sb_next_handle = 1;

__attribute__((visibility("default")))
char *sandbox_extension_issue_file(const char *extension_class,
                                   const char *path,
                                   uint32_t flags) {
    (void)flags;
    if (!extension_class || !extension_class[0] || !path || !path[0]) {
        errno = EINVAL;
        return NULL;
    }
    pthread_mutex_lock(&g_sb_lock);
    uint64_t tid = g_sb_next_token_id++;
    pthread_mutex_unlock(&g_sb_lock);

    int needed = snprintf(NULL, 0, "openmac-sbext:%llu:%s:%s",
                          (unsigned long long)tid, extension_class, path);
    if (needed <= 0) {
        errno = EINVAL;
        return NULL;
    }
    char *buf = (char *)malloc((size_t)needed + 1);
    if (!buf) {
        errno = ENOMEM;
        return NULL;
    }
    snprintf(buf, (size_t)needed + 1, "openmac-sbext:%llu:%s:%s",
             (unsigned long long)tid, extension_class, path);
    return buf;
}

__attribute__((visibility("default")))
int64_t sandbox_extension_consume(const char *extension_token) {
    if (!extension_token || !extension_token[0]) {
        errno = EINVAL;
        return -1;
    }
    char *copy = strdup(extension_token);
    if (!copy) {
        errno = ENOMEM;
        return -1;
    }

    pthread_mutex_lock(&g_sb_lock);
    int slot = -1;
    for (int i = 0; i < OPENMAC_MAX_SB_HANDLES; i++) {
        if (!g_sb_handles[i].active) {
            slot = i;
            break;
        }
    }
    if (slot < 0) {
        pthread_mutex_unlock(&g_sb_lock);
        free(copy);
        errno = ENOMEM;
        return -1;
    }
    int64_t h = g_sb_next_handle++;
    if (h <= 0) {
        g_sb_next_handle = 1;
        h = g_sb_next_handle++;
    }
    g_sb_handles[slot].handle = h;
    g_sb_handles[slot].token = copy;
    g_sb_handles[slot].active = 1;
    pthread_mutex_unlock(&g_sb_lock);
    return h;
}

__attribute__((visibility("default")))
int sandbox_extension_release(int64_t extension_handle) {
    if (extension_handle <= 0) {
        errno = EINVAL;
        return -1;
    }
    pthread_mutex_lock(&g_sb_lock);
    for (int i = 0; i < OPENMAC_MAX_SB_HANDLES; i++) {
        if (g_sb_handles[i].active && g_sb_handles[i].handle == extension_handle) {
            free(g_sb_handles[i].token);
            g_sb_handles[i].token = NULL;
            g_sb_handles[i].handle = 0;
            g_sb_handles[i].active = 0;
            pthread_mutex_unlock(&g_sb_lock);
            return 0;
        }
    }
    pthread_mutex_unlock(&g_sb_lock);
    errno = EINVAL;
    return -1;
}

__attribute__((visibility("default")))
uint32_t OpenMacSandboxExtCompatVersion(void) {
    return 1;
}
