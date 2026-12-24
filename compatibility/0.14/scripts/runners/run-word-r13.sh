#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word sample-r13\n'
word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 95 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 85 ]; then printf '\nOPENMAC_SHOT r13-word-t85\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_SAMPLE word sending SIGILL at 95s...\n'
    kill -ILL "$pid" 2>/dev/null
    sleep 2
    kill -KILL "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null; st=132
else
    wait "$pid"; st=$?
fi
grep -v "implemented in both" /tmp/openmac-work/word.log | tail -c 8192
printf '\nOPENMAC_RESULT word sample-r13 %d\n' "$st"
