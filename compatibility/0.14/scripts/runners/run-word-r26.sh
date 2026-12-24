#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r26\n'
word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 390 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 295 ]; then
        printf '\nOPENMAC_DIAG t295 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r26-word-before\n'
    fi
    if [ $e -eq 302 ]; then
        printf '\nOPENMAC_CLICK_REDCLOSE\n'
    fi
    if [ $e -eq 322 ]; then
        printf '\nOPENMAC_DIAG t322 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r26-word-redclose-15s\n'
    fi
    if [ $e -eq 337 ]; then
        printf '\nOPENMAC_DIAG t337 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r26-word-redclose-30s\n'
    fi
    if [ $e -eq 345 ]; then
        printf '\nOPENMAC_CMDW_AND_MENUBAR\n'
    fi
    if [ $e -eq 368 ]; then
        printf '\nOPENMAC_DIAG t368 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r26-word-after-menubar\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE word fast-r26 390s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== WORD LOG NON-FLUSH EXCERPT ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -v "flush: configured=" | grep -v "no frame released in time" | grep -v "unknown glyph" | tail -n 120
printf '\nOPENMAC_RESULT word fast-r26 %d\n' "$st"
