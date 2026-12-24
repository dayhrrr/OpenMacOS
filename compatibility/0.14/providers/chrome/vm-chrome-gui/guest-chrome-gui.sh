#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/var/root
mkdir -p /tmp/openmac-work /var/root/Library/Preferences /Library/Logs/DiagnosticReports /var/root/Library/Logs/DiagnosticReports
chmod 0777 /tmp/openmac-work

# Silence dock_plist is not an NSDictionary
if [ ! -f /var/root/Library/Preferences/com.apple.dock.plist ]; then
cat > /var/root/Library/Preferences/com.apple.dock.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
PLIST
fi

printf '
OPENMAC_PROBE_START
'
printf 'OPENMAC_SYSTEM %s
' "$(uname -smr)"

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
printf 'OPENMAC_VOLUME mounted %s
' "$volume"

i=0
while [ $i -lt 60 ]; do
    [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
    sleep 1
    i=$((i + 1))
done
sleep 8

printf 'OPENMAC_WAYLAND_LS
'
ls -la "$XDG_RUNTIME_DIR" 2>&1
printf 'OPENMAC_PS_BEFORE
'
ps -ax -o pid,ppid,comm 2>&1 | head -n 45
printf '
OPENMAC_SHOT baseline-desktop
'
sleep 2

# Run our native runtime-fixes verification fixture
if [ -x /opt/openmac-compat/fixtures/chrome-runtime-fixes-fixture ]; then
    printf '
OPENMAC_TEST runtime-fixes-fixture
'
    /opt/openmac-compat/fixtures/chrome-runtime-fixes-fixture 2>&1
    printf 'OPENMAC_RESULT runtime-fixes-fixture %d
' "$?"
fi

chrome="$volume/apps/chrome/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing"
page="file://$volume/browser-proof.html"

printf '
OPENMAC_TEST chrome gui-disable-gpu-180s
'
mkdir -p /tmp/openmac-work/cp-gui
"$chrome" \
    --no-sandbox \
    --disable-gpu \
    --disable-crash-reporter \
    --disable-dev-shm-usage \
    --no-first-run \
    --no-default-browser-check \
    --disable-background-networking \
    --disable-sync \
    --window-size=1024,700 \
    --window-position=80,60 \
    --enable-logging=stderr \
    --user-data-dir=/tmp/openmac-work/cp-gui \
    "$page" >/tmp/openmac-work/gui1.log 2>&1 &
pid=$!
e=0
while [ $e -lt 180 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 60 ] || [ $e -eq 90 ] || [ $e -eq 120 ] || [ $e -eq 150 ] || [ $e -eq 175 ]; then
        printf '
OPENMAC_SHOT gui1-t%03d
' "$e"
        printf 'OPENMAC_CHROME_PS t=%d count=%s
' "$e" "$(ps -ax -o comm | grep -ci chrome)"
    fi
    sleep 1
    e=$((e + 1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf 'OPENMAC_ALIVE chrome gui-disable-gpu-180s %ds
' "$e"
    kill -TERM "$pid" 2>/dev/null; sleep 2; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
    st=124
else
    wait "$pid"; st=$?
fi
printf 'OPENMAC_GUI1_LOG_LINES %s
' "$(wc -l < /tmp/openmac-work/gui1.log 2>/dev/null || echo 0)"
printf '=== GUI1 LOG HEAD ===
'
head -n 60 /tmp/openmac-work/gui1.log
printf '=== GUI1 LOG ERRORS/WINDOW/WAYLAND ===
'
grep -iE "OPENMAC_CRASH|  #[0-9]|ERROR|FATAL|PD-UNRECOGNIZED|SIG|crash|window|wayland|surface|layer|widget" /tmp/openmac-work/gui1.log | head -n 120
ls -la /Library/Logs/DiagnosticReports/ /var/root/Library/Logs/DiagnosticReports/ 2>&1 || true
for f in /Library/Logs/DiagnosticReports/*Chrome* /var/root/Library/Logs/DiagnosticReports/*Chrome*; do [ -f "$f" ] && head -n 80 "$f"; done 2>&1 || true
printf '=== GUI1 LOG TAIL ===
'
tail -n 60 /tmp/openmac-work/gui1.log
printf '
OPENMAC_RESULT chrome gui-disable-gpu-180s %d
' "$st"

printf '
OPENMAC_PROBE_COMPLETE
'
