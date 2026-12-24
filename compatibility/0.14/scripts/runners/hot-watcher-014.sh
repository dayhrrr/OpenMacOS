#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
export HOME=/var/root
mkdir -p /tmp/openmac-work /tmp/openmac-hot /var/root/Library/Preferences
chmod 0777 /tmp/openmac-work /tmp/openmac-hot
cat > /var/root/Library/Preferences/com.apple.dock.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict/></plist>
EOF

volume=/Volumes/OpenMacLab
i=0
while [ $i -lt 15 ]; do
    [ -r "$volume/browser-proof.html" ] && break
    sleep 1
    i=$((i + 1))
done
if [ ! -r "$volume/browser-proof.html" ]; then
    mkdir -p "$volume"
    for dev in /dev/disk0 /dev/disk0s1 /dev/disk1 /dev/disk2 /dev/disk2s1; do
        if [ -e "$dev" ]; then
            mount -t ext4 -o ro "$dev" "$volume" 2>/dev/null && [ -r "$volume/browser-proof.html" ] && break
        fi
    done
fi

i=0
while [ $i -lt 45 ]; do
    [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
    sleep 1
    i=$((i + 1))
done
sleep 12

printf '\nOPENMAC_DESKTOP_READY\n'

hotdev=""
while [ -z "$hotdev" ]; do
    for d in /dev/rdisk0 /dev/rdisk1 /dev/rdisk2 /dev/rdisk3; do
        [ -c "$d" ] || continue
        hdr=$(dd if="$d" bs=512 count=1 2>/dev/null | head -c 11)
        if [ "$hdr" = "OPENMAC_HOT" ]; then
            hotdev="$d"
            break
        fi
    done
    [ -z "$hotdev" ] && sleep 1
done

printf '\nOPENMAC_HOT_DETECTED %s\n' "$hotdev"
rm -rf /tmp/openmac-hot/*
dd if="$hotdev" bs=512 skip=1 2>/dev/null | tar -xf - -C /tmp/openmac-hot 2>&1
if [ -x /tmp/openmac-hot/run.sh ]; then
    sh /tmp/openmac-hot/run.sh
elif [ -r /tmp/openmac-hot/run.sh ]; then
    sh /tmp/openmac-hot/run.sh
else
    printf 'OPENMAC_HOT_ERROR missing run.sh\n'
fi
printf '\nOPENMAC_PROBE_COMPLETE\n'
