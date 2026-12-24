#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST chrome fast-r10\n'
mkdir -p /tmp/openmac-work/cp-fast
OPENMAC_TRACE_CRASH=1 \
    "/Volumes/OpenMacLab/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing" \
    --no-sandbox --disable-gpu --disable-gpu-compositing \
    --enable-features=NetworkServiceInProcess2 \
    --disable-crash-reporter --disable-dev-shm-usage \
    --no-first-run --no-default-browser-check \
    --disable-background-networking --disable-sync --disable-extensions \
    --window-size=1024,700 --window-position=80,60 \
    --enable-logging=stderr --vmodule=network_service_instance_impl=1,navigation_request=1 \
    --user-data-dir=/tmp/openmac-work/cp-fast \
    "file:///Volumes/OpenMacLab/browser-proof.html" >/tmp/openmac-work/chrome.log 2>&1 &
pid=$!
e=0
while [ $e -lt 200 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 80 ]; then printf '\nOPENMAC_SHOT r10-chrome-t80\n'; fi
    if [ $e -eq 140 ]; then printf '\nOPENMAC_SHOT r10-chrome-t140\n'; fi
    if [ $e -eq 195 ]; then printf '\nOPENMAC_SHOT r10-chrome-t195\n'; fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_ALIVE chrome fast-r10 200s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
grep -v "implemented in both" /tmp/openmac-work/chrome.log | tail -c 8192
printf '\nOPENMAC_RESULT chrome fast-r10 %d\n' "$st"
