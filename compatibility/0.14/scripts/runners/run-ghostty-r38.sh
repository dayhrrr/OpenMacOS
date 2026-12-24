#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r38\n'

cat > /tmp/ghostty-test.conf <<'CFG'
command = direct:/bin/sh
shell-integration = none
keybind = ctrl+t=new_tab
keybind = ctrl+n=new_window
CFG

for d in "/var/root/.config/ghostty" "/var/root/Library/Application Support/com.mitchellh.ghostty"; do
    mkdir -p "$d"
    cp -f /tmp/ghostty-test.conf "$d/config"
    cp -f /tmp/ghostty-test.conf "$d/config.ghostty"
done

OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty --config-file=/tmp/ghostty-test.conf >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!
sleep 3
if ! kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_CLI_FALLBACK\n'
    cat /tmp/openmac-work/ghostty.log
    OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
        /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
    pid=$!
fi

e=0
while [ $e -lt 130 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 40 ]; then
        printf '\nOPENMAC_SHOT r38-ghostty-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE\n'
    fi
    if [ $e -eq 82 ]; then
        printf '\nOPENMAC_SHOT r38-ghostty-echo\n'
        printf '\nOPENMAC_GHOSTTY_TAB2\n'
    fi
    if [ $e -eq 112 ]; then
        printf '\nOPENMAC_SHOT r38-ghostty-tab2\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r38 130s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== GHOSTTY LOG HEAD (60 lines) ===\n'
head -n 60 /tmp/openmac-work/ghostty.log
printf '\n=== GHOSTTY LOG WINDOWSERVER WINDOWS ===\n'
grep -E "WindowServer: window |WindowServer: toplevel |new_tab|new_window|tab|keybind|command|subcommand|ERROR|WARN|info\(" /tmp/openmac-work/ghostty.log | head -n 60
printf '\n=== GHOSTTY LOG TAIL (80 non-flush lines) ===\n'
grep -v "flush: configured=" /tmp/openmac-work/ghostty.log | tail -n 80
printf '\nOPENMAC_RESULT ghostty fast-r38 %d\n' "$st"
