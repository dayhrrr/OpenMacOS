#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r33\n'
OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!
e=0
while [ $e -lt 90 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 15 ]; then
        printf '\nOPENMAC_SHOT r33-ghostty-t15\n'
    fi
    if [ $e -eq 30 ]; then
        printf '\nOPENMAC_SHOT r33-ghostty-t30\n'
        printf '\nOPENMAC_GHOSTTY_TYPE\n'
    fi
    if [ $e -eq 48 ]; then
        printf '\nOPENMAC_SHOT r33-ghostty-typed\n'
        printf '\nOPENMAC_GHOSTTY_TAB2\n'
    fi
    if [ $e -eq 65 ]; then
        printf '\nOPENMAC_SHOT r33-ghostty-tab2\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r33 90s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
tail -n 120 /tmp/openmac-work/ghostty.log
printf '\nOPENMAC_RESULT ghostty fast-r33 %d\n' "$st"
