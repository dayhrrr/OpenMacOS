#!/usr/bin/env python3
"""Generate OpenMacOS desktop wallpaper and app icon artwork."""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]
ICON_DIR = ROOT / "assets/icons"
WALLPAPER = ROOT / "assets/wallpaper/openmacos-desktop.png"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/usr/share/fonts/truetype/macos/Inter-Bold.ttf" if bold else "/usr/share/fonts/truetype/macos/Inter-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def squircle_mask(size: int, inset: int = 8) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((inset, inset, size - inset - 1, size - inset - 1), radius=int(size * 0.22), fill=255)
    return mask


def make_icon(name: str, top: tuple[int, int, int], bottom: tuple[int, int, int], glyph: str) -> None:
    size = 256
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    body = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pixels = body.load()
    for y in range(size):
        t = y / (size - 1)
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
        for x in range(size):
            pixels[x, y] = color
    mask = squircle_mask(size)
    image.paste(body, (0, 0), mask)

    shine = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shine_draw = ImageDraw.Draw(shine)
    shine_draw.ellipse((-40, -80, size + 20, 120), fill=(255, 255, 255, 70))
    image = Image.alpha_composite(image, Image.composite(shine, Image.new("RGBA", (size, size)), mask))

    draw = ImageDraw.Draw(image)
    glyph_font = font(92, bold=True)
    bbox = draw.textbbox((0, 0), glyph, font=glyph_font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.text(((size - tw) / 2, (size - th) / 2 - 8), glyph, font=glyph_font, fill=(255, 255, 255, 235))
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    image.save(ICON_DIR / f"{name}.png")


def make_wallpaper() -> None:
    width, height = 1920, 1080
    image = Image.new("RGB", (width, height))
    pixels = image.load()
    for y in range(height):
        v = y / (height - 1)
        for x in range(width):
            u = x / (width - 1)
            r = 8 + 36 * (1 - v) + 22 * u
            g = 18 + 40 * (1 - v) + 16 * math.sin(u * 3.1)
            b = 42 + 70 * (1 - abs(v - 0.28)) + 24 * u
            d1 = math.hypot(u - 0.16, v - 0.18)
            d2 = math.hypot(u - 0.82, v - 0.22)
            d3 = math.hypot(u - 0.48, v - 0.86)
            glow1 = max(0.0, 1.0 - d1 / 0.46) ** 1.45
            glow2 = max(0.0, 1.0 - d2 / 0.34) ** 1.7
            glow3 = max(0.0, 1.0 - d3 / 0.42) ** 1.4
            r = min(255, int(r + 120 * glow1 + 40 * glow2 + 70 * glow3))
            g = min(255, int(g + 150 * glow1 + 70 * glow2 + 30 * glow3))
            b = min(255, int(b + 160 * glow1 + 120 * glow2 + 110 * glow3))
            pixels[x, y] = (r, g, b)
    image = image.filter(ImageFilter.GaussianBlur(radius=1.4))
    WALLPAPER.parent.mkdir(parents=True, exist_ok=True)
    image.save(WALLPAPER)


def main() -> None:
    make_wallpaper()
    make_icon("finder", (86, 168, 255), (28, 92, 214), "F")
    make_icon("ghostty", (70, 74, 86), (22, 24, 30), "G")
    make_icon("chrome", (255, 214, 74), (232, 92, 48), "C")
    make_icon("word", (74, 132, 230), (28, 72, 168), "W")
    make_icon("about", (168, 214, 255), (72, 132, 214), "O")
    make_icon("trash", (196, 204, 214), (110, 120, 136), "T")
    make_icon("disk", (210, 220, 232), (120, 140, 168), "HD")
    print("generated UI assets")


if __name__ == "__main__":
    main()
