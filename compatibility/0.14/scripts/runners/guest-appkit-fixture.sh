#!/bin/sh
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
export LC_ALL=C HOME=/var/root
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0
mkdir -p /tmp/openmac-work
printf '\nOPENMAC_TEST appkit-runtime-fixes\n'
uname -smr
ls -l /usr/lib/libOpenMacAppKitStatusItemFix.dylib /usr/local/lib/appkit-runtime-fixes-fixture 2>/dev/null || true

i=0
while [ $i -lt 60 ]; do
    [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
    sleep 1
    i=$((i + 1))
done
printf 'OPENMAC_WAYLAND ready=%s t=%s\n' "$WAYLAND_DISPLAY" "$i"

if [ -x /usr/local/lib/appkit-runtime-fixes-fixture ]; then
    /usr/local/lib/appkit-runtime-fixes-fixture >/tmp/openmac-work/appkit-fixture.log 2>&1
    st=$?
else
    echo "missing fixture" >/tmp/openmac-work/appkit-fixture.log
    st=127
fi
printf '\nOPENMAC_SHOT appkit-fixture\n'
cat /tmp/openmac-work/appkit-fixture.log
printf '\nOPENMAC_RESULT appkit-runtime-fixes %d\n' "$st"
printf '\nOPENMAC_PROBE_COMPLETE\n'
exit 0
