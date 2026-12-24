#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r23\n'
word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 360 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 295 ]; then
        printf '\nOPENMAC_DIAG t295 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r23-word-t300\n'
    fi
    if [ $e -eq 305 ]; then
        printf '\nOPENMAC_INTERACT_CLICK\n'
    fi
    if [ $e -eq 325 ]; then
        printf '\nOPENMAC_DIAG t325 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r23-word-after-click\n'
    fi
    if [ $e -eq 335 ]; then
        printf '\nOPENMAC_INTERACT_KEYS\n'
    fi
    if [ $e -eq 355 ]; then
        printf '\nOPENMAC_DIAG t355 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r23-word-after-keys\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE word fast-r23 360s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== WORD LOG EXCERPT ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -E "OPENMAC_CRASH|PD-UNRECOGNIZED|Exception|Error|error|WebKit|WKWeb|CoreText|flush|surface|window|modal|NSApplication|CoreGraphics|Metal|AIRJITD" | tail -n 80
printf '\n=== WORD LOG TAIL ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | tail -c 4000
printf '\nOPENMAC_RESULT word fast-r23 %d\n' "$st"
