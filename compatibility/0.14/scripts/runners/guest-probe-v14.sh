#!/bin/bash
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/tmp/openmac-home
mkdir -p "$HOME" /tmp/openmac-work
chmod 0777 "$HOME" /tmp/openmac-work

printf '
OPENMAC_PROBE_START
'
printf 'OPENMAC_SYSTEM %s
' "$(uname -smr)"
ls -la /dev/disk* 2>&1 || true
mount 2>&1 || true

volume=/Volumes/OpenMacLab
for ((i=0; i<15; i++)); do
    [[ -r "$volume/browser-proof.html" ]] && break
    sleep 1
done

if [[ ! -r "$volume/browser-proof.html" ]]; then
    mkdir -p "$volume"
    for dev in /dev/disk0 /dev/disk0s1 /dev/disk2 /dev/disk2s1; do
        if [[ -e "$dev" ]]; then
            echo "Trying mount -t ext4 -o ro $dev $volume"
            if mount -t ext4 -o ro "$dev" "$volume" 2>&1; then
                [[ -r "$volume/browser-proof.html" ]] && break
            fi
        fi
    done
fi

if [[ ! -r "$volume/browser-proof.html" ]]; then
    printf 'OPENMAC_ABSENT fixtures-volume
OPENMAC_PROBE_COMPLETE
'
    exit 1
fi
printf 'OPENMAC_VOLUME mounted %s
' "$volume"

# Wait for Wayland compositor
for ((i=0; i<30; i++)); do
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
    sleep 1
done
ls -la "$XDG_RUNTIME_DIR" 2>&1 || true

run_case() {
    local target=$1 operation=$2 limit=$3 child elapsed status=0
    shift 3
    printf '
OPENMAC_TEST %s %s
' "$target" "$operation"
    "$@" >/tmp/openmac-work/result 2>&1 &
    child=$!
    for ((elapsed=0; elapsed<limit; elapsed++)); do
        kill -0 "$child" 2>/dev/null || break
        sleep 1
    done
    if kill -0 "$child" 2>/dev/null; then
        printf 'OPENMAC_ALIVE %s %s %ds
' "$target" "$operation" "$limit"
        kill -TERM "$child" 2>/dev/null || true
        sleep 1
        kill -KILL "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
        status=124
    else
        wait "$child" || status=$?
    fi
    head -c 8192 /tmp/openmac-work/result
    printf '
OPENMAC_RESULT %s %s %d
' "$target" "$operation" "$status"
    return "$status"
}

for fix in providers-fixture desktop-providers-fixture chrome-providers-fixture; do
    if [[ -x "$volume/$fix" ]]; then
        run_case "$fix" behavior 15 "$volume/$fix" || true
    fi
done

# Test Microsoft Word
word="$volume/apps/word/Microsoft Word.app/Contents/MacOS/Microsoft Word"
if [[ -x "$word" ]]; then
    run_case word launch 25 "$word" "$volume/word-proof.rtf" || true
fi

# Test Google Chrome for Testing
chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"
if [[ -x "$chrome" ]]; then
    run_case chrome version 20 "$chrome" --version || true
    mkdir -p /tmp/openmac-work/chrome-prof1 /tmp/openmac-work/chrome-prof2
    run_case chrome headless-nosandbox 45 "$chrome"         --headless --no-sandbox --disable-gpu --disable-crash-reporter         --disable-dev-shm-usage --no-first-run         --user-data-dir=/tmp/openmac-work/chrome-prof1         --dump-dom "$page" || true
    run_case chrome gui-nosandbox 30 "$chrome"         --no-sandbox --disable-gpu --disable-crash-reporter         --disable-dev-shm-usage --no-first-run --window-size=1024,700         --user-data-dir=/tmp/openmac-work/chrome-prof2         "$page" || true
    run_case chrome default-flags 20 "$chrome"         --headless --user-data-dir=/tmp/openmac-work/chrome-prof1         --dump-dom "$page" || true
fi

printf '
OPENMAC_PROBE_COMPLETE
'
