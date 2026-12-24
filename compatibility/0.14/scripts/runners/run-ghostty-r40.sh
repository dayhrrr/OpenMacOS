#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r40\n'

chmod 755 /usr/bin/login /usr/lib/libOpenMacGhosttyTabFix.dylib 2>/dev/null || true
ls -l /usr/bin/login /usr/lib/libOpenMacGhosttyTabFix.dylib

# Single clean config file at /var/root/.config/ghostty/config
rm -rf /var/root/.config/ghostty "/var/root/Library/Application Support/com.mitchellh.ghostty"
mkdir -p /var/root/.config/ghostty
cat > /var/root/.config/ghostty/config <<'CFG'
command = direct:/bin/sh
shell-integration = none
keybind = ctrl+t=new_tab
CFG

DYLD_INSERT_LIBRARIES=/usr/lib/libOpenMacGhosttyTabFix.dylib \
OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!

e=0
while [ $e -lt 165 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 45 ]; then
        printf '\nOPENMAC_SHOT r40-ghostty-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE1\n'
    fi
    if [ $e -eq 80 ]; then
        printf '\nOPENMAC_SHOT r40-ghostty-echo\n'
        printf '\nOPENMAC_GHOSTTY_CTRLT\n'
    fi
    if [ $e -eq 112 ]; then
        printf '\nOPENMAC_SHOT r40-ghostty-tab2-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE2\n'
    fi
    if [ $e -eq 148 ]; then
        printf '\nOPENMAC_SHOT r40-ghostty-tab2\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r40 165s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== GHOSTTY LOG (NO FLUSH) ===\n'
grep -v "flush:" /tmp/openmac-work/ghostty.log | grep -E "GhosttyTabFix|WindowServer: window |WindowServer: toplevel |WindowServer: keyboard |OPENMAC_|ERROR|WARN|info\(|retrying the menu|sig=|Fatal|#" | head -n 140
printf '\nOPENMAC_RESULT ghostty fast-r40 %d\n' "$st"
