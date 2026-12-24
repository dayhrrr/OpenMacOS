#!/usr/bin/env python3
"""Generate the original OpenMacOS desktop wallpaper and app icons."""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ICON_DIR = ROOT / "assets/icons"
WALLPAPER = ROOT / "assets/wallpaper/openmacos-desktop.png"
SIZE = 256


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/usr/share/fonts/truetype/macos/Inter-Bold.ttf" if bold else "/usr/share/fonts/truetype/macos/Inter-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def new_icon() -> Image.Image:
    return Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))


def save_icon(image: Image.Image, name: str) -> None:
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    image.save(ICON_DIR / f"{name}.png")


def rounded_mask(box: tuple[int, int, int, int], radius: int) -> Image.Image:
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=radius, fill=255)
    return mask


def squircle(fill: tuple[int, int, int, int], inset: int = 18, radius: int = 52) -> Image.Image:
    image = new_icon()
    mask = rounded_mask((inset, inset, SIZE - inset - 1, SIZE - inset - 1), radius)
    body = Image.new("RGBA", (SIZE, SIZE), fill)
    image.paste(body, (0, 0), mask)
    shine = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shine).ellipse((-20, -70, SIZE + 10, 110), fill=(255, 255, 255, 55))
    image = Image.alpha_composite(image, Image.composite(shine, new_icon(), mask))
    return image


def make_folder(name: str, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> None:
    image = new_icon()
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((28, 78, 228, 214), radius=22, fill=bottom + (255,))
    draw.rounded_rectangle((28, 58, 118, 96), radius=14, fill=top + (255,))
    draw.rounded_rectangle((28, 86, 228, 214), radius=22, fill=top + (255,))
    shade = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shade).rounded_rectangle((28, 168, 228, 214), radius=22, fill=(0, 40, 90, 40))
    image = Image.alpha_composite(image, shade)
    save_icon(image, name)


def make_finder() -> None:
    image = new_icon()
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((30, 78, 226, 214), radius=24, fill=(36, 122, 214, 255))
    draw.rounded_rectangle((30, 56, 122, 98), radius=16, fill=(92, 176, 245, 255))
    draw.rounded_rectangle((30, 88, 226, 214), radius=24, fill=(58, 150, 236, 255))
    draw.ellipse((78, 118, 118, 158), fill=(232, 244, 255, 255))
    draw.ellipse((138, 118, 178, 158), fill=(232, 244, 255, 255))
    draw.ellipse((90, 130, 108, 148), fill=(24, 64, 120, 255))
    draw.ellipse((150, 130, 168, 148), fill=(24, 64, 120, 255))
    draw.arc((92, 148, 164, 196), 20, 160, fill=(24, 64, 120, 255), width=6)
    save_icon(image, "finder")


def make_textedit() -> None:
    image = squircle((248, 248, 250, 255))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((62, 48, 194, 214), radius=10, fill=(255, 255, 255, 255), outline=(210, 214, 220, 255), width=3)
    for i, y in enumerate(range(78, 180, 18)):
        draw.line((80, y, 176 if i < 4 else 140, y), fill=(176, 184, 196, 255), width=4)
    draw.polygon([(168, 168), (206, 130), (220, 144), (182, 182)], fill=(242, 196, 64, 255))
    draw.polygon([(168, 168), (182, 182), (160, 190)], fill=(80, 64, 40, 255))
    save_icon(image, "textedit")


def make_calendar() -> None:
    image = squircle((250, 250, 252, 255))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((48, 52, 208, 210), radius=16, fill=(255, 255, 255, 255))
    draw.rounded_rectangle((48, 52, 208, 96), radius=16, fill=(232, 64, 64, 255))
    draw.rectangle((48, 80, 208, 96), fill=(232, 64, 64, 255))
    draw.text((78, 108), "24", font=font(72, bold=True), fill=(40, 44, 52, 255))
    save_icon(image, "calendar")


def make_contacts() -> None:
    image = squircle((196, 154, 96, 255))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((58, 46, 198, 214), radius=12, fill=(232, 214, 176, 255))
    draw.rectangle((58, 46, 78, 214), fill=(168, 112, 64, 255))
    draw.ellipse((104, 78, 164, 138), fill=(120, 84, 52, 255))
    draw.pieslice((88, 142, 180, 214), 200, 340, fill=(120, 84, 52, 255))
    save_icon(image, "contacts")


def make_settings() -> None:
    image = squircle((168, 174, 184, 255))
    draw = ImageDraw.Draw(image)
    cx = cy = 128
    for i in range(8):
        angle = i * math.pi / 4
        x = cx + math.cos(angle) * 58
        y = cy + math.sin(angle) * 58
        draw.ellipse((x - 18, y - 18, x + 18, y + 18), fill=(92, 98, 110, 255))
    draw.ellipse((78, 78, 178, 178), fill=(92, 98, 110, 255))
    draw.ellipse((104, 104, 152, 152), fill=(214, 218, 224, 255))
    save_icon(image, "settings")


def make_terminal(name: str = "terminal") -> None:
    image = squircle((28, 30, 34, 255))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((48, 58, 208, 198), radius=12, fill=(16, 18, 22, 255))
    draw.text((68, 96), ">_", font=font(54, bold=True), fill=(236, 240, 244, 255))
    save_icon(image, name)


def make_activity() -> None:
    image = squircle((22, 24, 28, 255))
    draw = ImageDraw.Draw(image)
    points = [(48, 150), (78, 150), (96, 86), (118, 186), (140, 118), (162, 150), (208, 150)]
    draw.line(points, fill=(72, 220, 120, 255), width=8)
    save_icon(image, "activity")


def make_chrome() -> None:
    image = squircle((248, 248, 250, 255))
    draw = ImageDraw.Draw(image)
    draw.ellipse((58, 58, 198, 198), fill=(66, 133, 244, 255))
    draw.pieslice((58, 58, 198, 198), 200, 330, fill=(234, 67, 53, 255))
    draw.pieslice((58, 58, 198, 198), 330, 80, fill=(251, 188, 5, 255))
    draw.pieslice((58, 58, 198, 198), 80, 200, fill=(52, 168, 83, 255))
    draw.ellipse((96, 96, 160, 160), fill=(255, 255, 255, 255))
    draw.ellipse((108, 108, 148, 148), fill=(66, 133, 244, 255))
    save_icon(image, "chrome")


def make_word() -> None:
    image = squircle((42, 92, 184, 255))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((78, 48, 196, 214), radius=8, fill=(255, 255, 255, 255))
    draw.rounded_rectangle((48, 78, 118, 178), radius=10, fill=(32, 78, 168, 255))
    draw.text((62, 104), "W", font=font(52, bold=True), fill=(255, 255, 255, 255))
    for y in (78, 104, 130, 156):
        draw.line((130, y, 180, y), fill=(176, 188, 208, 255), width=5)
    save_icon(image, "word")


def make_trash() -> None:
    image = new_icon()
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((78, 78, 178, 214), radius=16, fill=(214, 220, 228, 230))
    draw.rectangle((70, 62, 186, 82), fill=(196, 204, 214, 255))
    draw.rounded_rectangle((108, 46, 148, 66), radius=8, fill=(176, 184, 196, 255))
    for x in (100, 128, 156):
        draw.line((x, 98, x, 190), fill=(150, 158, 170, 255), width=6)
    save_icon(image, "trash")


def make_disk() -> None:
    image = new_icon()
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((36, 78, 220, 188), radius=18, fill=(214, 220, 228, 255))
    draw.rounded_rectangle((36, 78, 220, 118), radius=18, fill=(236, 240, 244, 255))
    draw.ellipse((168, 138, 196, 166), fill=(88, 196, 112, 255))
    draw.rectangle((56, 148, 140, 160), fill=(168, 176, 188, 255))
    save_icon(image, "disk")


def make_status(name: str, drawer) -> None:
    image = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    drawer(ImageDraw.Draw(image))
    save_icon(image, name)


def make_wallpaper() -> None:
    width, height = 1920, 1080
    image = Image.new("RGB", (width, height), (217, 120, 89))
    pixels = image.load()
    for y in range(height):
        v = y / (height - 1)
        for x in range(width):
            u = x / (width - 1)
            r = 217 + int(8 * (1 - v) - 6 * u)
            g = 120 + int(6 * (1 - v) - 4 * u)
            b = 89 + int(4 * (1 - v))
            pixels[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    WALLPAPER.parent.mkdir(parents=True, exist_ok=True)
    image.save(WALLPAPER)


def main() -> None:
    make_wallpaper()
    make_finder()
    make_folder("folder", (86, 168, 245), (36, 122, 214))
    make_folder("documents", (86, 168, 245), (36, 122, 214))
    make_textedit()
    make_calendar()
    make_contacts()
    make_settings()
    make_terminal("terminal")
    make_terminal("ghostty")
    make_activity()
    make_chrome()
    make_word()
    make_trash()
    make_disk()
    make_status("status-volume", lambda d: (
        d.polygon([(18, 26), (30, 26), (44, 14), (44, 50), (30, 38), (18, 38)], fill=(28, 28, 30, 255)),
        d.arc((40, 20, 56, 44), 300, 60, fill=(28, 28, 30, 255), width=3),
    ))
    make_status("status-battery", lambda d: (
        d.rounded_rectangle((10, 22, 50, 42), radius=4, outline=(28, 28, 30, 255), width=3),
        d.rectangle((50, 28, 56, 36), fill=(28, 28, 30, 255)),
        d.rounded_rectangle((14, 26, 44, 38), radius=2, fill=(28, 28, 30, 255)),
    ))
    make_status("status-search", lambda d: (
        d.ellipse((14, 14, 40, 40), outline=(28, 28, 30, 255), width=4),
        d.line((36, 36, 52, 52), fill=(28, 28, 30, 255), width=4),
    ))
    print("generated original desktop assets")


if __name__ == "__main__":
    main()
