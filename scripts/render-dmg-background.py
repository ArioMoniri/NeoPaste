#!/usr/bin/env python3
"""Render the DMG window background used by scripts/make-dmg.sh.

Writes packaging/dmg-background.png (660x480) and
packaging/dmg-background@2x.png (1320x960).

Requires Pillow:  python3 -m pip install Pillow
Usage:            python3 scripts/render-dmg-background.py

All coordinates are in points (1x). They must stay in sync with the icon
positions in scripts/make-dmg.sh: app at (170, 198), Applications at (490, 198).

Everything that matters sits in the top 360 points. The rest is breathing room
and a footer line, so a Finder that shows its path bar and status bar (they
take height from the window) crops only the footer.
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

WIDTH, HEIGHT = 660, 480
S = 4  # supersample: draw large, then downscale for smooth edges

APP_X, APPS_X, ICON_Y = 170, 490, 198
TILE_W, TILE_H, TILE_R = 188, 196, 40
TILE_TOP = 108

INK = (28, 36, 48)
MUTED = (96, 108, 122)
TEAL = (22, 168, 160)

FONT_DIRS = ["/usr/share/fonts/opentype/inter/", "/Library/Fonts/", ""]


def font(names, size):
    for name in names:
        for folder in FONT_DIRS:
            try:
                return ImageFont.truetype(folder + name, size * S)
            except OSError:
                continue
    for fallback in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
                     "/System/Library/Fonts/Helvetica.ttc", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(fallback, size * S)
        except OSError:
            continue
    sys.exit("No usable sans-serif font found; install Inter or DejaVu Sans.")


def symbols(size):
    for candidate in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
                      "/System/Library/Fonts/Apple Symbols.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(candidate, size * S)
        except OSError:
            continue
    return font([], size)


def bloom(canvas, centre, radius, colour, alpha):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    x, y = centre[0] * S, centre[1] * S
    r = radius * S
    ImageDraw.Draw(layer).ellipse([x - r, y - r, x + r, y + r], fill=colour + (alpha,))
    return Image.alpha_composite(canvas, layer.filter(ImageFilter.GaussianBlur(radius * S * 0.55)))


def glass_tile(canvas, cx):
    """A frosted tile behind an icon: soft shadow, translucent fill, bright rim."""
    box = [(cx - TILE_W / 2) * S, TILE_TOP * S, (cx + TILE_W / 2) * S, (TILE_TOP + TILE_H) * S]
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [box[0], box[1] + 10 * S, box[2], box[3] + 10 * S], TILE_R * S, fill=(30, 70, 100, 34))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(16 * S)))
    tile = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(tile)
    draw.rounded_rectangle(box, TILE_R * S, fill=(255, 255, 255, 150))
    draw.rounded_rectangle(box, TILE_R * S, outline=(255, 255, 255, 235), width=int(1.5 * S))
    return Image.alpha_composite(canvas, tile)


def chevrons(canvas):
    """Three chevrons that grow stronger towards Applications."""
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    y = (TILE_TOP + TILE_H / 2) * S
    for index, alpha in enumerate((70, 140, 230)):
        x = (304 + index * 22) * S
        half = 11 * S
        points = [(x, y - half), (x + half, y), (x, y + half)]
        draw.line(points, fill=TEAL + (alpha,), width=int(4 * S), joint="curve")
        r = 2 * S
        for px, py in (points[0], points[2]):
            draw.ellipse([px - r, py - r, px + r, py + r], fill=TEAL + (alpha,))
    return Image.alpha_composite(canvas, layer)


def centred(draw, text, y, face, fill):
    width = draw.textlength(text, font=face)
    draw.text(((WIDTH * S - width) / 2, y * S), text, font=face, fill=fill)


def keycap(draw, x, y, label, face):
    w = max(26 * S, draw.textlength(label, font=face) + 14 * S)
    draw.rounded_rectangle([x, y, x + w, y + 24 * S], 7 * S, fill=(255, 255, 255, 215),
                           outline=(170, 184, 198, 255), width=S)
    tw = draw.textlength(label, font=face)
    bbox = face.getbbox(label)
    draw.text((x + (w - tw) / 2, y + (24 * S - (bbox[3] + bbox[1])) / 2), label, font=face, fill=INK)
    return w


def render():
    canvas = Image.new("RGBA", (WIDTH * S, HEIGHT * S))
    draw = ImageDraw.Draw(canvas)
    top, bottom = (247, 251, 252), (226, 236, 242)
    for y in range(HEIGHT * S):
        t = y / (HEIGHT * S - 1)
        draw.line([(0, y), (WIDTH * S, y)],
                  fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))

    # Colour blooms in the logo's palette: the halo the app uses, at rest behind the icons.
    canvas = bloom(canvas, (APP_X, ICON_Y + 6), 120, (70, 226, 196), 120)
    canvas = bloom(canvas, (APP_X - 70, ICON_Y + 70), 80, (90, 190, 250), 70)
    canvas = bloom(canvas, (APPS_X, ICON_Y + 6), 120, (110, 180, 255), 110)
    canvas = bloom(canvas, (APPS_X + 80, ICON_Y - 60), 80, (160, 150, 250), 50)

    canvas = glass_tile(canvas, APP_X)
    canvas = glass_tile(canvas, APPS_X)
    canvas = chevrons(canvas)

    draw = ImageDraw.Draw(canvas)
    centred(draw, "Install NeoPaste", 28, font(["InterDisplay-SemiBold.otf", "Inter-SemiBold.otf"], 27), INK)
    centred(draw, "Drag the app onto the Applications folder", 66,
            font(["Inter-Regular.otf"], 14), MUTED)

    # Footer: what to do next, with the default shortcut as key caps.
    text_face = font(["Inter-Regular.otf"], 13)
    key_face = symbols(13)
    letter_face = font(["Inter-SemiBold.otf"], 13)
    lead, tail = "Then copy anything and press", "to save it as a file"
    gap = 6 * S
    caps = [("⇧", key_face), ("⌘", key_face), ("S", letter_face)]
    cap_w = sum(max(26 * S, draw.textlength(c, font=f) + 14 * S) for c, f in caps) + gap * 2
    total = draw.textlength(lead, font=text_face) + gap * 1.5 + cap_w + gap * 1.5 + draw.textlength(tail, font=text_face)
    x = (WIDTH * S - total) / 2
    y = 328 * S
    draw.text((x, y + 3 * S), lead, font=text_face, fill=MUTED)
    x += draw.textlength(lead, font=text_face) + gap * 1.5
    for label, face in caps:
        x += keycap(draw, x, y, label, face) + gap
    x += gap * 0.5
    draw.text((x, y + 3 * S), tail, font=text_face, fill=MUTED)

    # Bottom line: cropped first when Finder's own bars take height from the window.
    centred(draw, "Signed and notarized  ·  Updates itself  ·  macOS 13 or later", 438,
            font(["Inter-Regular.otf"], 11), (138, 150, 164))
    return canvas.convert("RGB")


def main():
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packaging")
    image = render()
    image.resize((WIDTH, HEIGHT), Image.LANCZOS).save(os.path.join(out, "dmg-background.png"))
    image.resize((WIDTH * 2, HEIGHT * 2), Image.LANCZOS).save(os.path.join(out, "dmg-background@2x.png"))
    print("wrote packaging/dmg-background.png and dmg-background@2x.png")


if __name__ == "__main__":
    main()
