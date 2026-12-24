#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r20\n'
word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 340 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 180 ]; then printf '\nOPENMAC_SHOT r20-word-t180\n'; fi
    if [ $e -eq 230 ]; then printf '\nOPENMAC_SHOT r20-word-t230\n'; fi
    if [ $e -eq 280 ]; then printf '\nOPENMAC_SHOT r20-word-t280\n'; fi
    if [ $e -eq 330 ]; then printf '\nOPENMAC_SHOT r20-word-t330\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_ALIVE word fast-r20 340s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -B 5 -A 25 "OPENMAC_CRASH" | head -c 4000
grep -v "implemented in both" /tmp/openmac-work/word.log | tail -c 3000
printf '\nOPENMAC_RESULT word fast-r20 %d\n' "$st"
