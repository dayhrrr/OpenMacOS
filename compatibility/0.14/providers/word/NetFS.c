#include <errno.h>
#include <stdint.h>
int NetFSMountURLSync(void *url, void *mountpath, void *user, void *passwd,
                      void *open_options, void *mount_options, void **mountpoints)
{
    (void)url; (void)mountpath; (void)user; (void)passwd;
    (void)open_options; (void)mount_options;
    if (mountpoints) *mountpoints = 0;
    return ENOTSUP;
}
