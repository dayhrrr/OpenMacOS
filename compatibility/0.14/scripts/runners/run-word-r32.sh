#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r32\n'

mkdir -p /var/root/Library/Preferences
cat > /var/root/Library/Preferences/com.microsoft.Word.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>kSubUIAppCompletedFirstRunSetup1507</key>
  <true/>
  <key>kSubUIAppCompletedFirstRunSetup</key>
  <true/>
</dict>
</plist>
PLIST
cp -f /var/root/Library/Preferences/com.microsoft.Word.plist /var/root/Library/Preferences/com.microsoft.office.plist

word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 420 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 250 ]; then
        printf '\nOPENMAC_DIAG t250 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r32-word-t250\n'
    fi
    if [ $e -eq 300 ]; then
        printf '\nOPENMAC_DIAG t300 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r32-word-t300\n'
    fi
    if [ $e -eq 350 ]; then
        printf '\nOPENMAC_DIAG t350 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r32-word-t350\n'
    fi
    if [ $e -eq 400 ]; then
        printf '\nOPENMAC_DIAG t400 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r32-word-t400\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE word fast-r32 420s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== WORD LOG NON-FLUSH EXCERPT ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -v "flush: configured=" | grep -v "no frame released in time" | grep -v "unknown glyph" | tail -n 160
printf '\nOPENMAC_RESULT word fast-r32 %d\n' "$st"
