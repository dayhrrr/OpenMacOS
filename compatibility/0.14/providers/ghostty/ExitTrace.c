/* Diagnostic fixture. Keep the original exit status and print image-relative return addresses. */
#include <dlfcn.h>
#include <execinfo.h>
#include <mach/mach_types.h>
#include <mach/i386/thread_status.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

extern mach_port_t mach_task_self_;
extern kern_return_t task_threads(mach_port_t, thread_act_array_t *, mach_msg_type_number_t *);
extern kern_return_t thread_get_state(mach_port_t, int, thread_state_t, mach_msg_type_number_t *);
extern kern_return_t mach_vm_read_overwrite(mach_port_t, uint64_t, uint64_t, uint64_t, uint64_t *);
extern kern_return_t mach_port_deallocate(mach_port_t, mach_port_t);
extern kern_return_t mach_vm_deallocate(mach_port_t, uint64_t, uint64_t);

static void showAddress(const char *label, uintptr_t address)
{
    Dl_info info = {0};
    if (dladdr((void *)address, &info) && info.dli_fname != NULL) {
        dprintf(STDERR_FILENO, "%s %s+0x%lx %s\n", label, info.dli_fname,
                (unsigned long)(address - (uintptr_t)info.dli_fbase), info.dli_sname != NULL ? info.dli_sname : "");
    } else {
        dprintf(STDERR_FILENO, "%s pc=0x%lx\n", label, (unsigned long)address);
    }
}

static void trace(int status)
{
    void *frames[32];
    int count = backtrace(frames, 32);
    dprintf(STDERR_FILENO, "OPENMAC_EXIT_TRACE status=%d\n", status);
    for (int index = 0; index < count; ++index) {
        showAddress("OPENMAC_EXIT_FRAME", (uintptr_t)frames[index]);
    }
}

static void traceThreads(void)
{
    thread_act_array_t threads = NULL;
    mach_msg_type_number_t count = 0;
    if (task_threads(mach_task_self_, &threads, &count) != 0) return;
    for (mach_msg_type_number_t index = 0; index < count && index < 24; ++index) {
        x86_thread_state64_t state = {0};
        mach_msg_type_number_t size = x86_THREAD_STATE64_COUNT;
        if (thread_get_state(threads[index], x86_THREAD_STATE64, (thread_state_t)&state, &size) != 0) continue;
        dprintf(STDERR_FILENO, "OPENMAC_EXIT_THREAD index=%u\n", index);
        showAddress("OPENMAC_THREAD_PC", state.__rip);
        uint64_t next = state.__rbp;
        for (unsigned depth = 0; depth < 24; ++depth) {
            uint64_t frame[2];
            uint64_t read = 0;
            if (next < state.__rsp || next - state.__rsp > 4194304 || next % sizeof(uint64_t) != 0 ||
                mach_vm_read_overwrite(mach_task_self_, next, sizeof(frame), (uintptr_t)frame, &read) != 0 ||
                read != sizeof(frame) || frame[1] == 0) break;
            showAddress("OPENMAC_THREAD_FRAME", frame[1]);
            if (frame[0] <= next) break;
            next = frame[0];
        }
    }
    for (mach_msg_type_number_t index = 0; index < count; ++index) mach_port_deallocate(mach_task_self_, threads[index]);
    mach_vm_deallocate(mach_task_self_, (uintptr_t)threads, count * sizeof(*threads));
}

__attribute__((noreturn)) static void traceExit(int status)
{
    trace(status);
    exit(status);
}

__attribute__((noreturn)) static void traceImmediateExit(int status)
{
    trace(status);
    if (status != 0) traceThreads();
    _exit(status);
}

__attribute__((used, section("__DATA,__interpose")))
static const struct {
    const void *replacement;
    const void *original;
} pairs[] = {{ &traceExit, &exit }, { &traceImmediateExit, &_exit }};
