#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/tmp/openmac-home
mkdir -p "$HOME" /tmp/openmac-work
chmod 0777 "$HOME" /tmp/openmac-work

printf '\nOPENMAC_PROBE_START\n'
printf 'OPENMAC_SYSTEM %s\n' "$(uname -smr)"

volume=/Volumes/OpenMacLab
i=0
while [ $i -lt 15 ]; do
    [ -r "$volume/browser-proof.html" ] && break
    sleep 1
    i=$((i + 1))
done

if [ ! -r "$volume/browser-proof.html" ]; then
    mkdir -p "$volume"
    for dev in /dev/disk0 /dev/disk0s1 /dev/disk2 /dev/disk2s1; do
        if [ -e "$dev" ]; then
            echo "Mounting $dev -> $volume"
            if mount -t ext4 -o ro "$dev" "$volume" 2>&1; then
                [ -r "$volume/browser-proof.html" ] && break
            fi
        fi
    done
fi

if [ ! -r "$volume/browser-proof.html" ]; then
    printf 'OPENMAC_ABSENT fixtures-volume\nOPENMAC_PROBE_COMPLETE\n'
    exit 1
fi
printf 'OPENMAC_VOLUME mounted %s\n' "$volume"

# Wait for Wayland socket
i=0
while [ $i -lt 30 ]; do
    [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
    sleep 1
    i=$((i + 1))
done
ls -la "$XDG_RUNTIME_DIR" 2>&1 || true

run_case() {
    target="$1"
    op="$2"
    limit="$3"
    shift 3
    printf '\nOPENMAC_TEST %s %s\n' "$target" "$op"
    "$@" >/tmp/openmac-work/result 2>&1 &
    child=$!
    elapsed=0
    while [ $elapsed -lt "$limit" ]; do
        kill -0 "$child" 2>/dev/null || break
        sleep 1
        elapsed=$((elapsed + 1))
    done
    status=0
    if kill -0 "$child" 2>/dev/null; then
        printf 'OPENMAC_ALIVE %s %s %ds\n' "$target" "$op" "$limit"
        kill -TERM "$child" 2>/dev/null || true
        sleep 1
        kill -KILL "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
        status=124
    else
        wait "$child" || status=$?
    fi
    head -c 6144 /tmp/openmac-work/result
    printf '\nOPENMAC_RESULT %s %s %d\n' "$target" "$op" "$status"
    return $status
}

chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"

if [ -x "$chrome" ]; then
    run_case chrome version 25 "$chrome" --version || true
    mkdir -p /tmp/openmac-work/p1 /tmp/openmac-work/p2 /tmp/openmac-work/p3
    run_case chrome headless-nosandbox 45 "$chrome"         --headless --no-sandbox --disable-gpu --disable-crash-reporter         --disable-dev-shm-usage --no-first-run         --user-data-dir=/tmp/openmac-work/p1         --dump-dom "$page" || true
    run_case chrome gui-nosandbox 30 "$chrome"         --no-sandbox --disable-gpu --disable-crash-reporter         --disable-dev-shm-usage --no-first-run --window-size=1024,700         --user-data-dir=/tmp/openmac-work/p2         "$page" || true
    run_case chrome default-headless 25 "$chrome"         --headless --user-data-dir=/tmp/openmac-work/p3         --dump-dom "$page" || true
fi

printf '\nOPENMAC_PROBE_COMPLETE\n'
