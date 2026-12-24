#!/usr/bin/env python3
"""Install compatibility dylibs and a boot-time guest check into a disposable PureDarwin image."""
from __future__ import annotations

import argparse
import os
import stat
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def run_debugfs(image: str, cmd: str, write: bool = False) -> str:
    args = ["/sbin/debugfs", *(["-w"] if write else []), "-R", cmd, image]
    return subprocess.run(args, check=False, text=True, capture_output=True).stdout


def exists(image: str, path: str) -> bool:
    return "Inode:" in run_debugfs(image, f"stat {path}")


def mkdir_p(image: str, path: str) -> None:
    parts = Path(path).parts
    cur = ""
    for part in parts:
        if part == "/":
            cur = ""
            continue
        cur = f"{cur}/{part}"
        if not exists(image, cur):
            run_debugfs(image, f"mkdir {cur}", True)


def install(image: str, host: Path, guest: str, mode: int = 0o755) -> None:
    mkdir_p(image, str(Path(guest).parent))
    if exists(image, guest):
        run_debugfs(image, f"rm {guest}", True)
    run_debugfs(image, f'write "{host.resolve()}" {guest}', True)
    run_debugfs(image, f"set_inode_field {guest} mode 0{(stat.S_IFREG | mode):o}", True)


def symlink(image: str, target: str, guest: str) -> None:
    mkdir_p(image, str(Path(guest).parent))
    if exists(image, guest):
        run_debugfs(image, f"rm {guest}", True)
    run_debugfs(image, f"symlink {guest} {target}", True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("--offset", type=int, default=124928 * 512)
    args = ap.parse_args()
    part = f"{args.image}?offset={args.offset}"
    darwin = ROOT / "build" / "darwin"
    mapping = {
        darwin / "libsqlite3.dylib": "/usr/lib/libsqlite3.dylib",
        darwin / "libxml2.2.dylib": "/usr/lib/libxml2.2.dylib",
        darwin / "libcurl.4.dylib": "/usr/lib/libcurl.4.dylib",
        darwin / "libOMW_AppKitLaunch.dylib": "/usr/lib/libOMW_AppKitLaunch.dylib",
        darwin / "libOMW_FoundationGaps.dylib": "/usr/lib/libOMW_FoundationGaps.dylib",
        darwin / "libOMW_PDFKitReal.dylib": "/usr/lib/libOMW_PDFKitReal.dylib",
        darwin / "libOMW_AVFAudioReal.dylib": "/usr/lib/libOMW_AVFAudioReal.dylib",
        darwin / "libOMW_QuartzCoreReal.dylib": "/usr/lib/libOMW_QuartzCoreReal.dylib",
        darwin / "libOMW_WebKitReal.dylib": "/usr/lib/libOMW_WebKitReal.dylib",
        darwin / "libOMW_UTType.dylib": "/usr/lib/libOMW_UTType.dylib",
        darwin / "libOMW_Keychain.dylib": "/usr/lib/libOMW_Keychain.dylib",
        darwin / "libOMW_MoreFrameworks.dylib": "/usr/lib/libOMW_MoreFrameworks.dylib",
        darwin / "libOMW_RemainingFrameworks.dylib": "/usr/lib/libOMW_RemainingFrameworks.dylib",
        darwin / "omw-guest-check": "/usr/local/bin/omw-guest-check",
        darwin / "omw-cocoa-smoke": "/usr/local/bin/omw-cocoa-smoke",
    }
    for host, guest in mapping.items():
        if host.is_file():
            install(part, host, guest, 0o755 if "bin" in guest or guest.endswith("check") or guest.endswith("smoke") else 0o755)
            print("installed", guest)

    frameworks = {
        "EventKit": darwin / "EventKit",
        "MapKit": darwin / "MapKit",
        "SceneKit": darwin / "SceneKit",
    }
    for name, host in frameworks.items():
        if not host.is_file():
            continue
        base = f"/System/Library/Frameworks/{name}.framework"
        install(part, host, f"{base}/Versions/A/{name}")
        symlink(part, "A", f"{base}/Versions/Current")
        symlink(part, f"Versions/Current/{name}", f"{base}/{name}")
        print("installed framework", name)

    plist = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>org.openmac.guest-check</string>
	<key>ProgramArguments</key>
	<array>
		<string>/usr/local/bin/omw-guest-check</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>EnvironmentVariables</key>
	<dict>
		<key>XDG_RUNTIME_DIR</key>
		<string>/var/run/user/0</string>
		<key>WAYLAND_DISPLAY</key>
		<string>wayland-0</string>
		<key>HOME</key>
		<string>/var/root</string>
	</dict>
	<key>StandardOutPath</key>
	<string>/var/log/omw-guest-check.log</string>
	<key>StandardErrorPath</key>
	<string>/var/log/omw-guest-check.log</string>
</dict>
</plist>
"""
    with tempfile.TemporaryDirectory() as td:
        p = Path(td) / "org.openmac.guest-check.plist"
        p.write_text(plist)
        install(part, p, "/System/Library/LaunchDaemons/org.openmac.guest-check.plist", 0o644)
    cocoa_plist = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>org.openmac.cocoa-smoke</string>
	<key>ProgramArguments</key>
	<array>
		<string>/usr/local/bin/omw-cocoa-smoke</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>EnvironmentVariables</key>
	<dict>
		<key>XDG_RUNTIME_DIR</key>
		<string>/var/run/user/0</string>
		<key>WAYLAND_DISPLAY</key>
		<string>wayland-0</string>
		<key>HOME</key>
		<string>/var/root</string>
	</dict>
	<key>StandardOutPath</key>
	<string>/var/log/omw-cocoa-smoke.log</string>
	<key>StandardErrorPath</key>
	<string>/var/log/omw-cocoa-smoke.log</string>
</dict>
</plist>
"""
    with tempfile.TemporaryDirectory() as td:
        p = Path(td) / "org.openmac.cocoa-smoke.plist"
        p.write_text(cocoa_plist)
        install(part, p, "/System/Library/LaunchDaemons/org.openmac.cocoa-smoke.plist", 0o644)
    print("injected guest check")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
