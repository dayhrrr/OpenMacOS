#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r29\n'
word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 450 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 295 ]; then
        printf '\nOPENMAC_DIAG t295 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r29-word-before\n'
        printf '\nOPENMAC_AIM_SKIP\n'
    fi
    if [ $e -eq 303 ]; then
        # Kill Dock continuously for 12 seconds so launchd cannot remap it under the cursor
        (i=0; while [ $i -lt 24 ]; do pkill -x Dock 2>/dev/null || true; sleep 0.5; i=$((i+1)); done) &
        printf '\nOPENMAC_KILL_DOCK_NOW\n'
    fi
    if [ $e -eq 320 ]; then
        printf '\nOPENMAC_DIAG t320 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r29-word-after-15s\n'
    fi
    if [ $e -eq 335 ]; then
        printf '\nOPENMAC_DIAG t335 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r29-word-after-30s\n'
    fi
    if [ $e -eq 365 ]; then
        printf '\nOPENMAC_DIAG t365 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r29-word-after-60s\n'
    fi
    if [ $e -eq 395 ]; then
        printf '\nOPENMAC_DIAG t395 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r29-word-after-90s\n'
    fi
    if [ $e -eq 440 ]; then
        printf '\nOPENMAC_DIAG t440 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r29-word-after-135s\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE word fast-r29 450s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== WORD LOG NON-FLUSH EXCERPT ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -v "flush: configured=" | grep -v "no frame released in time" | grep -v "unknown glyph" | tail -n 160
printf '\nOPENMAC_RESULT word fast-r29 %d\n' "$st"
