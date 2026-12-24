#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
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

# === 1. GHOSTTY 1.4.0 (with LANG=en_US.UTF-8 so os_locale doesn't realloc environ!) ===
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
        if [ $e -eq 35 ]; then printf '\nOPENMAC_SHOT r9-ghostty-t35\n'; fi
        if [ $e -eq 75 ]; then printf '\nOPENMAC_SHOT r9-ghostty-t75\n'; fi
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

# === 2. MICROSOFT WORD 16.106 (with weak delegate + NSAccessibility fixes, up to 160s) ===
word="$volume/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
if [ -x "$word" ]; then
    printf '\nOPENMAC_TEST word launch-160s\n'
    PD_WS_TRACE=1 PD_WINDOW_TRACE=1 PD_CAMETAL_TRACE=1 OPENMAC_TRACE_CRASH=1 \
        "$word" "$volume/word-proof.rtf" >/tmp/openmac-work/word.log 2>&1 &
    pid=$!
    e=0
    while [ $e -lt 160 ]; do
        kill -0 "$pid" 2>/dev/null || break
        if [ $e -eq 60 ]; then printf '\nOPENMAC_SHOT r9-word-t60\n'; fi
        if [ $e -eq 110 ]; then printf '\nOPENMAC_SHOT r9-word-t110\n'; fi
        if [ $e -eq 150 ]; then printf '\nOPENMAC_SHOT r9-word-t150\n'; fi
        sleep 1
        e=$((e+1))
    done
    if kill -0 "$pid" 2>/dev/null; then
        printf 'OPENMAC_ALIVE word launch-160s 160s\n'
        kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
    else
        wait "$pid"; st=$?
    fi
    grep -v "implemented in both" /tmp/openmac-work/word.log | tail -c 8192
    printf '\nOPENMAC_RESULT word launch-160s %d\n' "$st"
fi

printf '\nOPENMAC_PROBE_COMPLETE\n'
