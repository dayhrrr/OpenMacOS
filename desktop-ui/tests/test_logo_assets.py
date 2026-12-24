#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

SIZES = (16, 32, 64, 128, 256, 512)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    args = parser.parse_args()
    root = args.root
    failures = 0

    def check(condition: bool, message: str) -> None:
        nonlocal failures
        print(("PASS: " if condition else "FAIL: ") + message)
        if not condition:
            failures += 1

    for size in SIZES:
        path = root / f"assets/logo/png/openmacos-{size}.png"
        check(path.exists(), f"{path.name} exists")
        if path.exists():
            image = Image.open(path)
            check(image.size == (size, size), f"{path.name} is {size}x{size}")
            check(image.mode == "RGBA", f"{path.name} has alpha")
            extrema = image.getextrema()
            check(extrema[3][0] == 0 and extrema[3][1] == 255, f"{path.name} uses transparent and opaque pixels")

    svg = root / "assets/logo/svg/openmacos-logo.svg"
    check(svg.exists() and "<svg" in svg.read_text(encoding="utf-8"), "vector SVG logo exists")
    icns = root / "assets/logo/icns/OpenMacOS.icns"
    check(icns.exists() and icns.read_bytes()[:4] == b"icns", "macOS icns logo exists")
    iconset = root / "assets/logo/iconset/OpenMacOS.iconset/icon_512x512.png"
    check(iconset.exists(), "iconset contains 512px artwork")
    manifest = json.loads((root / "assets/manifest.json").read_text(encoding="utf-8"))
    check("menu bar system button" in manifest["usage"], "manifest lists menu bar branding")
    wallpaper = root / "assets/wallpaper/openmacos-desktop.png"
    check(wallpaper.exists(), "desktop wallpaper exists")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
