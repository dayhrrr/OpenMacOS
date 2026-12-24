#!/usr/bin/env python3
"""Generate OpenMacOS Liquid Glass logo assets from the official source image.

Produces PNG icons with a clean alpha/squircle mask, a matching SVG, a macOS
iconset, and a PNG-based .icns. Does not bundle Apple assets.
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import zlib
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SIZES = (16, 32, 64, 128, 256, 512)
ICONSET = (
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
)

# PNG ICNS types used by modern macOS.
ICNS_PNG_TYPES = {
    16: b"icp4",
    32: b"icp5",
    64: b"icp6",
    128: b"ic07",
    256: b"ic08",
    512: b"ic09",
    1024: b"ic10",
}


def squircle_mask(size: int, exponent: float = 4.6, inset: float = 0.0) -> Image.Image:
    """Superellipse mask approximating the logo's continuous-corner squircle."""
    mask = Image.new("L", (size, size), 0)
    pixels = mask.load()
    cx = cy = (size - 1) / 2.0
    radius = (size / 2.0) - inset
    for y in range(size):
        ny = abs((y - cy) / radius)
        for x in range(size):
            nx = abs((x - cx) / radius)
            value = nx**exponent + ny**exponent
            if value <= 1.0:
                pixels[x, y] = 255
            elif value < 1.08:
                pixels[x, y] = int(255 * (1.08 - value) / 0.08)
    return mask.filter(ImageFilter.GaussianBlur(radius=max(0.4, size / 256.0)))


def extract_logo(source: Path) -> Image.Image:
    image = Image.open(source).convert("RGBA")
    width, height = image.size
    pixels = image.load()

    # Flood-fill near-black background from the corners so the translucent glass body stays.
    background = [[False] * width for _ in range(height)]
    stack = [(0, 0), (width - 1, 0), (0, height - 1), (width - 1, height - 1)]
    while stack:
        x, y = stack.pop()
        if x < 0 or y < 0 or x >= width or y >= height or background[y][x]:
            continue
        r, g, b, _ = pixels[x, y]
        if max(r, g, b) > 28:
            continue
        background[y][x] = True
        stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

    extracted = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    out = extracted.load()
    min_x, min_y, max_x, max_y = width, height, 0, 0
    for y in range(height):
        for x in range(width):
            r, g, b, _ = pixels[x, y]
            if background[y][x]:
                continue
            luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
            alpha = 255 if luma > 18 else int(max(0, min(255, (luma - 6) * 18)))
            if alpha <= 0:
                continue
            out[x, y] = (r, g, b, alpha)
            min_x = min(min_x, x)
            min_y = min(min_y, y)
            max_x = max(max_x, x)
            max_y = max(max_y, y)

    cropped = extracted.crop((min_x, min_y, max_x + 1, max_y + 1))
    side = max(cropped.size)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(cropped, ((side - cropped.size[0]) // 2, (side - cropped.size[1]) // 2), cropped)

    # Work at 1024 so every derived size stays sharp.
    canvas = canvas.resize((1024, 1024), Image.Resampling.LANCZOS)
    mask = squircle_mask(1024, inset=18)
    masked = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    masked.paste(canvas, (0, 0), mask)
    return masked


def write_svg(path: Path) -> None:
    """Crisp vector recreation of the glass squircle and open geometric ring."""
    svg = """<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" role="img" aria-label="OpenMacOS">
  <defs>
    <linearGradient id="glassFill" x1="18%" y1="8%" x2="86%" y2="94%">
      <stop offset="0%" stop-color="#d7ecff" stop-opacity="0.55"/>
      <stop offset="42%" stop-color="#7fb4e8" stop-opacity="0.28"/>
      <stop offset="100%" stop-color="#1b3d6e" stop-opacity="0.42"/>
    </linearGradient>
    <linearGradient id="rim" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#ffffff" stop-opacity="0.95"/>
      <stop offset="35%" stop-color="#9fd4ff" stop-opacity="0.55"/>
      <stop offset="70%" stop-color="#7a8cff" stop-opacity="0.35"/>
      <stop offset="100%" stop-color="#f4fbff" stop-opacity="0.8"/>
    </linearGradient>
    <linearGradient id="ring" x1="20%" y1="10%" x2="80%" y2="90%">
      <stop offset="0%" stop-color="#f7fcff"/>
      <stop offset="45%" stop-color="#8ec8ff"/>
      <stop offset="100%" stop-color="#d7e9ff"/>
    </linearGradient>
    <linearGradient id="prism" x1="0%" y1="100%" x2="100%" y2="0%">
      <stop offset="0%" stop-color="#5ce1ff" stop-opacity="0.0"/>
      <stop offset="40%" stop-color="#7af0ff" stop-opacity="0.55"/>
      <stop offset="70%" stop-color="#c084fc" stop-opacity="0.45"/>
      <stop offset="100%" stop-color="#ffffff" stop-opacity="0.0"/>
    </linearGradient>
    <filter id="soft" x="-20%" y="-20%" width="140%" height="140%">
      <feGaussianBlur stdDeviation="6"/>
    </filter>
  </defs>
  <path d="M148 36h216c62 0 112 50 112 112v216c0 62-50 112-112 112H148C86 476 36 426 36 364V148C36 86 86 36 148 36z"
        fill="url(#glassFill)" stroke="url(#rim)" stroke-width="10"/>
  <path d="M148 48h216c55 0 100 45 100 100v216c0 55-45 100-100 100H148C93 464 48 419 48 364V148C48 93 93 48 148 48z"
        fill="none" stroke="#ffffff" stroke-opacity="0.28" stroke-width="3"/>
  <path d="M92 392c28 28 78 18 118-8" fill="none" stroke="url(#prism)" stroke-width="18" stroke-linecap="round" filter="url(#soft)"/>
  <path d="M318 118c-78-46-176 8-176 118 0 78 58 132 128 132 18 0 28-16 20-30-10-18-34-16-52-28-28-18-42-48-42-80 0-62 54-104 112-86 16 5 28-10 22-24-2-6-6-10-12-12z"
        fill="url(#ring)" fill-opacity="0.92"/>
  <path d="M214 392c78 46 176-8 176-118 0-78-58-132-128-132-18 0-28 16-20 30 10 18 34 16 52 28 28 18 42 48 42 80 0 62-54 104-112 86-16-5-28 10-22 24 2 6 6 10 12 12z"
        fill="url(#ring)" fill-opacity="0.92"/>
  <path d="M168 168c28-36 78-52 122-40" fill="none" stroke="#ffffff" stroke-opacity="0.7" stroke-width="8" stroke-linecap="round"/>
</svg>
"""
    path.write_text(svg, encoding="utf-8")


def write_icns(path: Path, images: dict[int, Image.Image]) -> None:
    chunks = []
    for size, type_code in ICNS_PNG_TYPES.items():
        image = images.get(size)
        if image is None:
            continue
        from io import BytesIO

        buffer = BytesIO()
        image.save(buffer, format="PNG")
        payload = buffer.getvalue()
        chunks.append(type_code + struct.pack(">I", 8 + len(payload)) + payload)
    body = b"".join(chunks)
    path.write_bytes(b"icns" + struct.pack(">I", 8 + len(body)) + body)


def write_wallpaper(path: Path, width: int = 1920, height: int = 1080) -> None:
    image = Image.new("RGB", (width, height))
    pixels = image.load()
    for y in range(height):
        v = y / (height - 1)
        for x in range(width):
            u = x / (width - 1)
            r = int(8 + 18 * u + 10 * (1 - v))
            g = int(16 + 42 * (1 - v) + 18 * u)
            b = int(36 + 70 * (1 - abs(u - 0.45)) + 40 * v)
            # Soft light orbs
            d1 = math.hypot(u - 0.22, v - 0.28)
            d2 = math.hypot(u - 0.78, v - 0.62)
            glow1 = max(0.0, 1.0 - d1 / 0.38)
            glow2 = max(0.0, 1.0 - d2 / 0.42)
            r = min(255, int(r + 40 * glow1 + 18 * glow2))
            g = min(255, int(g + 70 * glow1 + 36 * glow2))
            b = min(255, int(b + 90 * glow1 + 70 * glow2))
            pixels[x, y] = (r, g, b)
    image = image.filter(ImageFilter.GaussianBlur(radius=1.2))
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    root: Path = args.root
    source = root / "assets/logo/source/openmacos-logo.jpg"
    png_dir = root / "assets/logo/png"
    svg_dir = root / "assets/logo/svg"
    iconset = root / "assets/logo/iconset/OpenMacOS.iconset"
    icns_dir = root / "assets/logo/icns"
    for directory in (png_dir, svg_dir, iconset, icns_dir):
        directory.mkdir(parents=True, exist_ok=True)

    master = extract_logo(source)
    master.save(png_dir / "openmacos-1024.png")
    rendered: dict[int, Image.Image] = {1024: master}
    for size in SIZES:
        icon = master.resize((size, size), Image.Resampling.LANCZOS)
        icon.save(png_dir / f"openmacos-{size}.png")
        rendered[size] = icon

    for name, size in ICONSET:
        if size not in rendered:
            rendered[size] = master.resize((size, size), Image.Resampling.LANCZOS)
        rendered[size].save(iconset / name)

    write_svg(svg_dir / "openmacos-logo.svg")
    write_icns(icns_dir / "OpenMacOS.icns", rendered)
    write_wallpaper(root / "assets/wallpaper/openmacos-desktop.png")

    manifest = {
        "name": "OpenMacOS Liquid Glass logo",
        "source": "assets/logo/source/openmacos-logo.jpg",
        "png": [f"assets/logo/png/openmacos-{size}.png" for size in SIZES] + ["assets/logo/png/openmacos-1024.png"],
        "svg": "assets/logo/svg/openmacos-logo.svg",
        "iconset": "assets/logo/iconset/OpenMacOS.iconset",
        "icns": "assets/logo/icns/OpenMacOS.icns",
        "wallpaper": "assets/wallpaper/openmacos-desktop.png",
        "usage": [
            "menu bar system button",
            "dock launcher / About badge",
            "About OpenMacOS panel",
            "login, boot, and lock screen branding",
        ],
    }
    (root / "assets/manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print("generated logo assets")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
