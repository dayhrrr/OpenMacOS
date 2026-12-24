#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r30\n'
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 GHOSTTY_LOG=stderr \
    /Applications/Ghostty.app/Contents/MacOS/ghostty --shell-integration=none \
    >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!
e=0
while [ $e -lt 115 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 50 ]; then printf '\nOPENMAC_SHOT r30-ghostty-t50\n'; fi
    if [ $e -eq 60 ]; then printf '\nOPENMAC_GHOSTTY_TYPE\n'; fi
    if [ $e -eq 75 ]; then printf '\nOPENMAC_SHOT r30-ghostty-after-type\n'; fi
    if [ $e -eq 82 ]; then printf '\nOPENMAC_GHOSTTY_NEWTAB\n'; fi
    if [ $e -eq 105 ]; then printf '\nOPENMAC_SHOT r30-ghostty-after-tab\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r30 115s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
grep -v "implemented in both" /tmp/openmac-work/ghostty.log | grep -B 5 -A 25 "OPENMAC_CRASH" | head -c 4000
grep -v "implemented in both" /tmp/openmac-work/ghostty.log | tail -c 3500
printf '\nOPENMAC_RESULT ghostty fast-r30 %d\n' "$st"
