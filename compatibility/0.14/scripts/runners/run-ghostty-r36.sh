#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r36\n'

mkdir -p "/var/root/Library/Application Support/com.mitchellh.ghostty"
cat > "/var/root/Library/Application Support/com.mitchellh.ghostty/config.ghostty" <<'CFG'
command = /bin/sh
shell-integration = none
CFG

OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!
e=0
while [ $e -lt 95 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 35 ]; then
        printf '\nOPENMAC_SHOT r36-ghostty-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE\n'
    fi
    if [ $e -eq 55 ]; then
        printf '\nOPENMAC_SHOT r36-ghostty-echo\n'
        printf '\nOPENMAC_GHOSTTY_TAB2\n'
    fi
    if [ $e -eq 72 ]; then
        printf '\nOPENMAC_SHOT r36-ghostty-after-tab\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r36 95s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
grep -v "flush: configured=" /tmp/openmac-work/ghostty.log | tail -n 120
printf '\nOPENMAC_RESULT ghostty fast-r36 %d\n' "$st"
