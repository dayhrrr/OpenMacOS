#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST word fast-r31\n'

# Set verified Microsoft Word macOS first-run preference keys (from mso99: kSubUIAppCompletedFirstRunSetup1507)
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
mkdir -p "/var/root/Library/Group Containers/UBF8T346G9.Office"
cp -f /var/root/Library/Preferences/com.microsoft.Word.plist "/var/root/Library/Preferences/com.microsoft.office.plist"
defaults write com.microsoft.Word kSubUIAppCompletedFirstRunSetup1507 -bool true 2>/dev/null || true

word="/Volumes/OpenMacLab/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    "$word" "/Volumes/OpenMacLab/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
pid=$!
e=0
while [ $e -lt 430 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 270 ]; then
        printf '\nOPENMAC_DIAG t270 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r31-word-t270\n'
    fi
    if [ $e -eq 320 ]; then
        printf '\nOPENMAC_DIAG t320 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r31-word-t320\n'
    fi
    if [ $e -eq 370 ]; then
        printf '\nOPENMAC_DIAG t370 date=%s\n' "$(date)"
        printf '\nOPENMAC_SHOT r31-word-t370\n'
    fi
    if [ $e -eq 420 ]; then
        printf '\nOPENMAC_DIAG t420 date=%s\n' "$(date)"
        ps -o pid,pcpu,pmem,time,comm -p "$pid" 2>/dev/null || true
        printf '\nOPENMAC_SHOT r31-word-t420\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE word fast-r31 430s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== WORD LOG NON-FLUSH EXCERPT ===\n'
grep -v "implemented in both" /tmp/openmac-work/word.log | grep -v "flush: configured=" | grep -v "no frame released in time" | grep -v "unknown glyph" | tail -n 160
printf '\nOPENMAC_RESULT word fast-r31 %d\n' "$st"
