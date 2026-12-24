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

A later boot injected the compatibility dylibs, SQLite, libxml2, libcurl, EventKit, and the AppKit launch bridge.

Guest check `/var/log/omw-guest-check.log` ended with `fail=0`:
- `libsqlite3.dylib` opened an in-memory database and ran SQL
- `libxml2.2.dylib` parsed a document and returned the root element
- EventKit loaded and `EKEventStore` returned calendars
- AppKit loaded `NSApplication` and `NSWindow`
- Cocoa smoke created a window; `evidence/qemu-cocoa-window.png` shows `OpenMac Cocoa` with SwiftUI text

NSApplication was still retrying the menu bar server while that window was on screen. Word, Chrome, and other full Mac apps were not launched in this boot.
