#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r37\n'

for d in "/var/root/.config/ghostty" "/var/root/Library/Application Support/com.mitchellh.ghostty"; do
    mkdir -p "$d"
    for f in config config.ghostty; do
        cat > "$d/$f" <<'CFG'
command = direct:/bin/sh
shell-integration = none
keybind = ctrl+t=new_tab
CFG
    done
done

OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!
e=0
while [ $e -lt 110 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 45 ]; then
        printf '\nOPENMAC_SHOT r37-ghostty-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE\n'
    fi
    if [ $e -eq 68 ]; then
        printf '\nOPENMAC_SHOT r37-ghostty-echo\n'
        printf '\nOPENMAC_GHOSTTY_SUPERT\n'
    fi
    if [ $e -eq 80 ]; then
        printf '\nOPENMAC_SHOT r37-ghostty-after-super-t\n'
        printf '\nOPENMAC_GHOSTTY_CTRLT\n'
    fi
    if [ $e -eq 102 ]; then
        printf '\nOPENMAC_SHOT r37-ghostty-tab2\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r37 110s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
grep -v "flush: configured=" /tmp/openmac-work/ghostty.log | tail -n 140
printf '\nOPENMAC_RESULT ghostty fast-r37 %d\n' "$st"
