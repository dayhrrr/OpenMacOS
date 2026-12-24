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
sleep 6

chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"

printf '\nOPENMAC_TEST chrome headless-single-process\n'
mkdir -p /tmp/openmac-work/cp1 /tmp/openmac-work/cp2 /tmp/openmac-work/cp3
"$chrome" --headless --single-process --no-sandbox --disable-gpu --disable-crash-reporter     --disable-dev-shm-usage --no-first-run --user-data-dir=/tmp/openmac-work/cp1     --dump-dom "$page" >/tmp/openmac-work/h1.log 2>&1 &
pid=$!
e=0
while [ $e -lt 35 ]; do kill -0 "$pid" 2>/dev/null || break; sleep 1; e=$((e+1)); done
if kill -0 "$pid" 2>/dev/null; then kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124; else wait "$pid"; st=$?; fi
head -c 4096 /tmp/openmac-work/h1.log
printf '\nOPENMAC_RESULT chrome headless-single-process %d\n' "$st"

printf '\nOPENMAC_TEST chrome gui-window\n'
"$chrome" --no-sandbox --disable-gpu --disable-crash-reporter     --disable-dev-shm-usage --no-first-run --window-size=1024,700 --window-position=80,60     --user-data-dir=/tmp/openmac-work/cp2 "$page" >/tmp/openmac-work/g1.log 2>&1 &
pid=$!
e=0
while [ $e -lt 30 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 20 ]; then printf '\nOPENMAC_SHOT chrome-gui-window\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_ALIVE chrome gui-window 30s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
head -c 4096 /tmp/openmac-work/g1.log
printf '\nOPENMAC_RESULT chrome gui-window %d\n' "$st"

printf '\nOPENMAC_TEST chrome gui-single-process\n'
"$chrome" --single-process --no-sandbox --disable-gpu --disable-crash-reporter     --disable-dev-shm-usage --no-first-run --window-size=1024,700 --window-position=80,60     --user-data-dir=/tmp/openmac-work/cp3 "$page" >/tmp/openmac-work/g2.log 2>&1 &
pid=$!
e=0
while [ $e -lt 30 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 20 ]; then printf '\nOPENMAC_SHOT chrome-gui-single\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_ALIVE chrome gui-single-process 30s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
head -c 4096 /tmp/openmac-work/g2.log
printf '\nOPENMAC_RESULT chrome gui-single-process %d\n' "$st"

printf '\nOPENMAC_PROBE_COMPLETE\n'
