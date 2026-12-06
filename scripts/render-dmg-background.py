#!/usr/bin/env python3
"""Render the DMG window background used by scripts/make-dmg.sh.

Writes packaging/dmg-background.png (660x420) and
packaging/dmg-background@2x.png (1320x840).

Requires Pillow:  python3 -m pip install Pillow
Usage:            python3 scripts/render-dmg-background.py

All coordinates below are in points (1x). They must stay in sync with the
icon positions in scripts/make-dmg.sh: app at (165, 190), Applications at
(495, 190).
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFont

WIDTH, HEIGHT = 660, 420
TOP = (0xF7, 0xF7, 0xF9)
BOTTOM = (0xEC, 0xEC, 0xF1)
ARROW = (0xB4, 0xB4, 0xBE)
TEXT = (0x55, 0x55, 0x5F)

ARROW_Y = 190
ARROW_X0, ARROW_X1 = 250, 410
ARROW_WIDTH = 3.0
CHEVRON = 11  # horizontal and vertical extent of each chevron stroke

CAPTION = "Drag NeoPaste to Applications"
CAPTION_Y = 330
CAPTION_SIZE = 15

SUPERSAMPLE = 4  # draw large, then downscale for smooth edges

FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/Library/Fonts/DejaVuSans.ttf",
    "DejaVuSans.ttf",  # Pillow can usually locate this one by name
    "/System/Library/Fonts/Helvetica.ttc",
]


def load_font(size):
    for candidate in FONT_CANDIDATES:
        try:
            return ImageFont.truetype(candidate, size)
        except OSError:
            continue
    sys.exit("No usable sans-serif font found; install DejaVu Sans.")


def round_line(draw, p0, p1, width, fill):
    """A line with round caps."""
    draw.line([p0, p1], fill=fill, width=int(round(width)))
    r = width / 2.0
    for x, y in (p0, p1):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def render(scale):
    s = scale * SUPERSAMPLE
    w, h = WIDTH * s, HEIGHT * s

    # Vertical gradient: one column, stretched horizontally.
    column = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        column.putpixel(
            (0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
        )
    image = column.resize((w, h), Image.NEAREST)
    draw = ImageDraw.Draw(image)

    # Arrow: shaft plus a two-stroke chevron head.
    y = ARROW_Y * s
    tip = (ARROW_X1 * s, y)
    stroke = ARROW_WIDTH * s
    round_line(draw, (ARROW_X0 * s, y), tip, stroke, ARROW)
    for direction in (-1, 1):
        tail = ((ARROW_X1 - CHEVRON) * s, y + direction * CHEVRON * s)
        round_line(draw, tail, tip, stroke, ARROW)

    # Caption, centred on (WIDTH / 2, CAPTION_Y).
    font = load_font(CAPTION_SIZE * s)
    draw.text((w / 2, CAPTION_Y * s), CAPTION, font=font, fill=TEXT, anchor="mm")

    return image.resize((WIDTH * scale, HEIGHT * scale), Image.LANCZOS)


def main():
    out_dir = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "packaging"
    )
    os.makedirs(out_dir, exist_ok=True)
    for scale, name in ((1, "dmg-background.png"), (2, "dmg-background@2x.png")):
        path = os.path.join(out_dir, name)
        # 72 dpi at 1x and 144 dpi at 2x, so tiffutil -cathidpicheck pairs them.
        render(scale).save(path, dpi=(72 * scale, 72 * scale), optimize=True)
        print("wrote", path)


if __name__ == "__main__":
    main()
