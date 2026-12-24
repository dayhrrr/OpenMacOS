#!/bin/sh
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
export XDG_RUNTIME_DIR=/var/run/user/0 WAYLAND_DISPLAY=wayland-0 HOME=/var/root
printf '\nOPENMAC_TEST ghostty fast-r39\n'

# Install Ghostty's pty login shim into ephemeral guest /usr/bin/login
if [ -f /mnt/hot/payload/ghostty-login ]; then
    cp -f /usr/bin/login /usr/bin/login.orig 2>/dev/null || true
    cp -f /mnt/hot/payload/ghostty-login /usr/bin/login
    chmod 755 /usr/bin/login
    printf 'OPENMAC_LOGIN_SWAPPED /usr/bin/login\n'
else
    # Check where fast_vm_014 mounts hot disk
    HLOG=$(find /tmp /mnt /Volumes -name "ghostty-login" 2>/dev/null | head -n1)
    if [ -n "$HLOG" ]; then
        cp -f /usr/bin/login /usr/bin/login.orig 2>/dev/null || true
        cp -f "$HLOG" /usr/bin/login
        chmod 755 /usr/bin/login
        printf 'OPENMAC_LOGIN_SWAPPED %s\n' "$HLOG"
    else
        printf 'OPENMAC_LOGIN_MISSING\n'
    fi
fi

# Clean single config file (no duplicate config.ghostty)
rm -rf /var/root/.config/ghostty "/var/root/Library/Application Support/com.mitchellh.ghostty"
mkdir -p "/var/root/Library/Application Support/com.mitchellh.ghostty"
cat > "/var/root/Library/Application Support/com.mitchellh.ghostty/config" <<'CFG'
command = direct:/bin/sh
shell-integration = none
keybind = ctrl+t=new_tab
CFG

OPENMAC_TRACE_CRASH=1 PD_WS_TRACE=1 PD_WINDOW_TRACE=1 \
    /Applications/Ghostty.app/Contents/MacOS/ghostty >/tmp/openmac-work/ghostty.log 2>&1 &
pid=$!

e=0
while [ $e -lt 130 ]; do
    kill -0 "$pid" 2>/dev/null || break
    if [ $e -eq 45 ]; then
        printf '\nOPENMAC_SHOT r39-ghostty-prompt\n'
        printf '\nOPENMAC_GHOSTTY_TYPE\n'
    fi
    if [ $e -eq 82 ]; then
        printf '\nOPENMAC_SHOT r39-ghostty-echo\n'
        printf '\nOPENMAC_GHOSTTY_TAB2\n'
    fi
    if [ $e -eq 112 ]; then
        printf '\nOPENMAC_SHOT r39-ghostty-tab2\n'
    fi
    sleep 1
    e=$((e+1))
done
if kill -0 "$pid" 2>/dev/null; then
    printf '\nOPENMAC_ALIVE ghostty fast-r39 130s\n'
    kill -TERM "$pid" 2>/dev/null; sleep 1; kill -KILL "$pid" 2>/dev/null; wait "$pid" 2>/dev/null; st=124
else
    wait "$pid"; st=$?
fi
printf '\n=== GHOSTTY LOG INTERESTING ===\n'
grep -E "WindowServer: window |WindowServer: toplevel |WindowServer: key |tab|Tab|keybind|config|login|command|subcommand|ERROR|WARN|info\(" /tmp/openmac-work/ghostty.log | head -n 90
printf '\nOPENMAC_RESULT ghostty fast-r39 %d\n' "$st"
