# QEMU verification notes

Image: official PureDarwin 2026.12 full x86_64.
Boot args were patched the same way as the 0.14 runners: `serial=3`, `SWC_WAIT_HW_FB=0`.

Observed on serial and the 1280x800 framebuffer:
- launchd started
- Darwin/x86_64 console login banner
- neuswc opened IOGOPFramebuffer and composited on the CPU
- `gltest` drew and read back a GLES triangle on Mesa llvmpipe
- Desktop screenshot shows the menu bar, dock, and a Terminal window with a root prompt

See `qemu-userspace-serial.log` and `qemu-desktop.png`.

The new compatibility dylibs were not injected into this boot, so framework load is still not marked `runtime verified`.
