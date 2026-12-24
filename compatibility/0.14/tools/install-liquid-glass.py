#!/usr/bin/env python3
"""Install Liquid Glass chrome into a real OpenMacOS / PureDarwin disk image.

Writes the Liquid Glass theme, the AppKit glass renderer, and points
AppKit.framework/Versions/A/AppKit at that renderer. Real app windows,
including Terminal and third-party AppKit apps, load it with AppKit.
The source image is copied; the original is left unchanged.
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

MIB = 1024 * 1024
HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
THEME = ROOT / "themes" / "LiquidGlass.plist"
DYLIB = ROOT / "providers" / "liquid-glass" / "out" / "libOpenMacLiquidGlass.dylib"
PATCH = ROOT / "providers" / "chrome-runtime-fixes" / "scripts" / "patch-reexport.py"
APPKIT_ID = "/System/Library/Frameworks/AppKit.framework/Versions/A/AppKit"
GLASS_LIB = "/usr/lib/libOpenMacLiquidGlass.dylib"


def debugfs(image: Path, command: str, write: bool = False) -> str:
    args = ["/sbin/debugfs", *(["-w"] if write else []), "-R", command, str(image)]
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--dylib", type=Path, default=DYLIB)
    parser.add_argument("--theme", type=Path, default=THEME)
    args = parser.parse_args()
    if not args.dylib.is_file():
        raise SystemExit(f"build the glass renderer first: {args.dylib}")
    if not args.theme.is_file():
        raise SystemExit(f"theme not found: {args.theme}")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(args.image, args.output)

    with tempfile.TemporaryDirectory() as directory:
        scratch = Path(directory)
        root = scratch / "root.ext4"
        with args.output.open("rb") as source, root.open("wb") as destination:
            source.seek(61 * MIB)
            destination.write(source.read(1921 * MIB))

        appkit = scratch / "AppKit"
        debugfs_dump = subprocess.run(
            ["/sbin/debugfs", "-R", f"dump {APPKIT_ID} {appkit}", str(root)],
            check=True,
            capture_output=True,
            text=True,
        )
        if debugfs_dump.returncode != 0 or not appkit.is_file():
            raise SystemExit("could not extract AppKit from the image")
        original = appkit.read_bytes()
        if GLASS_LIB.encode() not in original:
            patched = scratch / "AppKit.glass"
            subprocess.run(
                [
                    sys.executable,
                    str(PATCH),
                    str(appkit),
                    str(patched),
                    hashlib.sha256(original).hexdigest(),
                    APPKIT_ID,
                    GLASS_LIB,
                ],
                check=True,
            )
        else:
            patched = appkit

        commands = scratch / "debugfs.cmds"
        commands.write_text(
            "\n".join(
                [
                    "rm /System/Library/Themes/Default.plist",
                    f'write "{args.theme}" /System/Library/Themes/Default.plist',
                    f'write "{args.dylib}" {GLASS_LIB}',
                    f"set_inode_field {GLASS_LIB} mode 0100755",
                    f"rm {APPKIT_ID}",
                    f'write "{patched}" {APPKIT_ID}',
                    f"set_inode_field {APPKIT_ID} mode 0100755",
                ]
            )
            + "\n"
        )
        result = subprocess.run(
            ["/sbin/debugfs", "-w", "-f", str(commands), str(root)],
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            raise SystemExit(result.stderr or result.stdout)
        with args.output.open("r+b") as destination, root.open("rb") as source:
            destination.seek(61 * MIB)
            destination.write(source.read())
    print(f"Installed Liquid Glass into {args.output}")


if __name__ == "__main__":
    main()
