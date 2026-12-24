#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/var/root
mkdir -p /tmp/openmac-work /var/root/Library/Preferences
chmod 0777 /tmp/openmac-work
cat > /var/root/Library/Preferences/com.apple.dock.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict/></plist>
EOF

printf '\nOPENMAC_PROBE_START\n'
printf 'OPENMAC_SYSTEM %s\n' "$(uname -smr)"

volume=/Volumes/OpenMacLab
i=0
while [ $i -lt 10 ]; do
    [ -r "$volume/browser-proof.html" ] && break
    sleep 1
    i=$((i + 1))
done
if [ ! -r "$volume/browser-proof.html" ]; then
    mkdir -p "$volume"
    for dev in /dev/disk0 /dev/disk0s1 /dev/disk2 /dev/disk2s1; do
        if [ -e "$dev" ]; then
            mount -t ext4 -o ro "$dev" "$volume" 2>&1 && [ -r "$volume/browser-proof.html" ] && break
        fi
    done
fi
printf 'OPENMAC_VOLUME mounted %s\n' "$volume"

i=0
while [ $i -lt 45 ]; do
    [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
    sleep 1
    i=$((i + 1))
done
sleep 10

# === 1. GHOSTTY 1.4.0 (NO GHOSTTY_MAC_LAUNCH_SOURCE so unsetenv doesn't mutate std.os.environ!) ===
if [ -x /Applications/Ghostty.app/Contents/MacOS/ghostty ]; then
    printf '\nOPENMAC_TEST ghostty gui-default\n'
    PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
    GHOSTTY_LOG=stderr \
        /Applications/Ghostty.app/Contents/MacOS/ghostty --shell-integration=none \
        >/tmp/openmac-work/ghostty.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 90 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 35 ]; then printf '\nOPENMAC_SHOT r8-ghostty-t35\n'; fi
        if [ $e -eq 75 ]; then printf '\nOPENMAC_SHOT r8-ghostty-t75\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE ghostty gui-default 90s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/ghostty.log | tail -c 8192
    printf '\nOPENMAC_RESULT ghostty gui-default %d\n' "$st"
fi

# === 2. MICROSOFT WORD 16.106 (with zeroing-weak NSWindow.delegate fix, up to 140s) ===
word="$volume/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
if [ -x "$word" ]; then
    printf '\nOPENMAC_TEST word launch-140s\n'
    PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
        "$word" "$volume/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 140 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 55 ]; then printf '\nOPENMAC_SHOT r8-word-t55\n'; fi
        if [ $e -eq 100 ]; then printf '\nOPENMAC_SHOT r8-word-t100\n'; fi
        if [ $e -eq 135 ]; then printf '\nOPENMAC_SHOT r8-word-t135\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE word launch-140s 140s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/word.log | tail -c 8192
    printf '\nOPENMAC_RESULT word launch-140s %d\n' "$st"
fi

# === 3. GOOGLE CHROME FOR TESTING 158 (up to 180s at -smp 4) ===
chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"
if [ -x "$chrome" ]; then
    printf '\nOPENMAC_TEST chrome gui-180s\n'
    mkdir -p /tmp/openmac-work/cp014
    OPENMAC_TRACE_CRASH=1 \
        "$chrome" --no-sandbox --disable-gpu --disable-crash-reporter \
        --disable-dev-shm-usage --no-first-run --window-size=1024,700 --window-position=80,60 \
        --user-data-dir=/tmp/openmac-work/cp014 "$page" >/tmp/openmac-work/chrome.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 180 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 90 ]; then printf '\nOPENMAC_SHOT r8-chrome-t90\n'; fi
        if [ $e -eq 140 ]; then printf '\nOPENMAC_SHOT r8-chrome-t140\n'; fi
        if [ $e -eq 175 ]; then printf '\nOPENMAC_SHOT r8-chrome-t175\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE chrome gui-180s 180s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/chrome.log | tail -c 6144
    printf '\nOPENMAC_RESULT chrome gui-180s %d\n' "$st"
fi

printf '\nOPENMAC_PROBE_COMPLETE\n'
