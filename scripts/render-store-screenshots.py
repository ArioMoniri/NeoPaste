#!/usr/bin/env python3
"""Compose the Mac App Store screenshots and the header banner.

Inputs:  docs/media/captures/*.png  (real captures of the app, plus background.png)
Outputs: fastlane/screenshots/en-US/0N_*.png  (2880x1800)
         docs/media/header.png                (3840x1646 banner)

Requires Pillow and the Inter font family.  Usage: python3 scripts/render-store-screenshots.py
"""

import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CAPTURES = os.path.join(ROOT, "docs", "media", "captures")
OUT = os.path.join(ROOT, "fastlane", "screenshots", "en-US")
W, H = 2880, 1800
FONT_DIRS = ["/usr/share/fonts/opentype/inter/", "/Library/Fonts/", os.path.expanduser("~/Library/Fonts/"), ""]


def font(name, size):
    for folder in FONT_DIRS:
        try:
            return ImageFont.truetype(folder + name, size)
        except OSError:
            continue
    raise SystemExit(f"Font {name} not found; install Inter (https://rsms.me/inter/).")


def background(size, shift=0.0, darken=0.25):
    bg = Image.open(os.path.join(CAPTURES, "background.png")).convert("RGB")
    scale = max(size[0] / bg.width, size[1] / bg.height) * 1.15
    bg = bg.resize((int(bg.width * scale), int(bg.height * scale)), Image.LANCZOS)
    x = int((bg.width - size[0]) * shift)
    y = (bg.height - size[1]) // 2
    bg = bg.crop((x, y, x + size[0], y + size[1])).filter(ImageFilter.GaussianBlur(6))
    return Image.blend(bg, Image.new("RGB", size, (6, 22, 40)), darken).convert("RGBA")


def card(canvas, capture, box, radius=44):
    """Place a capture as a rounded screen with a soft shadow. box = (x, y, width)."""
    shot = Image.open(os.path.join(CAPTURES, capture + ".png")).convert("RGB")
    x, y, width = box
    height = int(shot.height * width / shot.width)
    shot = shot.resize((width, height), Image.LANCZOS)
    mask = Image.new("L", (width, height), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, width, height], radius, fill=255)
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x, y + 36, x + width, y + height + 36], radius, fill=(0, 10, 30, 150))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(48)))
    canvas.paste(shot, (x, y), mask)
    rim = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle([x, y, x + width, y + height], radius, outline=(255, 255, 255, 110), width=3)
    return Image.alpha_composite(canvas, rim)


def headline(canvas, lines, sub, x, y, align="left", size=150):
    draw = ImageDraw.Draw(canvas)
    face = font("InterDisplay-SemiBold.otf", size)
    small = font("Inter-Regular.otf", int(size * 0.36))
    for line in lines:
        width = draw.textlength(line, font=face)
        draw.text((x - width / 2 if align == "center" else x, y), line, font=face, fill=(255, 255, 255, 255))
        y += int(size * 1.12)
    y += int(size * 0.18)
    for line in sub:
        width = draw.textlength(line, font=small)
        draw.text((x - width / 2 if align == "center" else x, y), line, font=small, fill=(226, 244, 246, 235))
        y += int(size * 0.5)
    return canvas


def logo(size):
    path = os.path.join(ROOT, "NeoPaste", "Assets.xcassets", "Logo.imageset", "logo@2x.png")
    return Image.open(path).convert("RGBA").resize((size, size), Image.LANCZOS)


def slides():
    # 1. Hero: headline centred, the confirmation pill below.
    c = background((W, H), 0.2)
    c = headline(c, ["Copy. Press ⇧⌘S.", "It’s a file."], ["Text, code, screenshots and files — saved where you want them."],
                 W // 2, 150, "center", 168)
    c = card(c, "hud", (360, 860, 2160))
    yield "01_save", c

    # 2. Menu bar: text left, menu right.
    c = background((W, H), 0.6)
    c = headline(c, ["Everything", "in the menu bar"], ["Save as any format, review first,", "or reopen what you saved."], 180, 520, size=150)
    c = card(c, "menu", (1420, 330, 1700))
    yield "02_menu", c

    # 3. Batch mode.
    c = background((W, H), 0.9)
    c = headline(c, ["Save every copy,", "hands free"], ["Batch Mode files each thing you copy into one folder."], W // 2, 150, "center", 160)
    c = card(c, "batch", (360, 830, 2160))
    yield "03_batch", c

    # 4. Review window: card left, text right.
    c = background((W, H), 0.4)
    c = card(c, "review", (170, 250, 1560))
    c = headline(c, ["Check it", "before it lands"], ["Edit the text, name the file,", "pick the format."], 1860, 560, size=140)
    yield "04_review", c

    # 5. Privacy.
    c = background((W, H), 0.0)
    c = headline(c, ["Private", "by design"], ["No account. No analytics.", "Asks only when a feature needs it."], 180, 560, size=150)
    c = card(c, "privacy", (1180, 240, 1560))
    yield "05_privacy", c


def header():
    size = (3840, 1646)
    c = background(size, 0.35, darken=0.3)
    mark = logo(620)
    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([430, 430, 1230, 1230], fill=(90, 255, 210, 150))
    c = Image.alpha_composite(c, glow.filter(ImageFilter.GaussianBlur(170)))
    c.alpha_composite(mark, (520, 500))
    draw = ImageDraw.Draw(c)
    draw.text((1380, 520), "NeoPaste", font=font("InterDisplay-SemiBold.otf", 300), fill=(255, 255, 255, 255))
    draw.text((1392, 900), "Save your clipboard as a file.", font=font("Inter-Regular.otf", 110), fill=(226, 244, 246, 240))
    return c


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, image in slides():
        image.convert("RGB").save(os.path.join(OUT, name + ".png"), optimize=True)
        print("wrote", name)
    header().convert("RGB").save(os.path.join(ROOT, "docs", "media", "header.png"), optimize=True)
    print("wrote docs/media/header.png")


if __name__ == "__main__":
    main()
