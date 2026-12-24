# QEMU verification notes

Image: official PureDarwin 2026.12 full x86_64, booted with OVMF and `qemu-system-x86_64` TCG.

Observed:
- UEFI firmware starts
- XNU EFI loader runs and loads kernel segments
- ExitBootServices succeeds
- Loader jumps to the kernel
- No userspace login prompt appeared on COM1-COM4 within 300 seconds

This is not runtime verification of the new framework dylibs. Nothing is marked `runtime verified`.
