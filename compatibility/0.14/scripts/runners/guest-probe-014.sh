#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/var/root
mkdir -p /tmp/openmac-work
chmod 0777 /tmp/openmac-work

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
sleep 5

# === 1. MICROSOFT WORD 16.106 ===
word="$volume/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
if [ -x "$word" ]; then
    printf '\nOPENMAC_TEST word launch\n'
    "$word" "$volume/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 30 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 20 ]; then printf '\nOPENMAC_SHOT word-gui\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE word launch 30s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/word.log | head -c 6144
    printf '\nOPENMAC_RESULT word launch %d\n' "$st"
fi

# === 2. GHOSTTY 1.4.0 (hidden titlebar + no decorations) ===
if [ -x /Applications/Ghostty.app/Contents/MacOS/ghostty ]; then
    printf '\nOPENMAC_TEST ghostty gui-hidden-titlebar\n'
    GHOSTTY_LOG=stderr GHOSTTY_MAC_LAUNCH_SOURCE=cli         /Applications/Ghostty.app/Contents/MacOS/ghostty         --macos-titlebar-style=hidden --window-decoration=none --shell-integration=none         >/tmp/openmac-work/ghostty.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 25 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 15 ]; then printf '\nOPENMAC_SHOT ghostty-gui\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE ghostty gui-hidden-titlebar 25s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/ghostty.log | head -c 4096
    printf '\nOPENMAC_RESULT ghostty gui-hidden-titlebar %d\n' "$st"
fi

# === 3. GOOGLE CHROME FOR TESTING 158 ===
chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"
if [ -x "$chrome" ]; then
    printf '\nOPENMAC_TEST chrome gui-40s\n'
    mkdir -p /tmp/openmac-work/cp014
    "$chrome" --no-sandbox --disable-gpu --disable-crash-reporter         --disable-dev-shm-usage --no-first-run --window-size=1024,700 --window-position=80,60         --user-data-dir=/tmp/openmac-work/cp014 "$page" >/tmp/openmac-work/chrome.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 35 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 25 ]; then printf '\nOPENMAC_SHOT chrome-gui-014\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE chrome gui-40s 35s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/chrome.log | head -c 6144
    printf '\nOPENMAC_RESULT chrome gui-40s %d\n' "$st"
fi

printf '\nOPENMAC_PROBE_COMPLETE\n'
