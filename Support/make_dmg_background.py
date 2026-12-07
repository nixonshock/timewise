#!/usr/bin/env python3
"""Write Support/dmg-background.png — the 660x420 backdrop create-dmg lays icons on.

Same shape as the MacDay installer: dark vertical gradient, rounded frame, app name,
one line of instruction, and a hollow right-pointing arrow between the two icons
(app at 170,230 / Applications link at 490,230 — both measured from the bottom-left
by create-dmg, so the arrow sits ~190 px from the top).
"""

import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 660, 420
TOP = (42, 45, 49)
BOTTOM = (30, 33, 36)
BORDER = (90, 94, 99)
WHITE = (255, 255, 255)
GREY = (154, 160, 166)
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
REG = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def gradient():
    img = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(img)
    for y in range(H):
        t = y / (H - 1)
        draw.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return img


def centred(draw, text, font, y, colour):
    box = draw.textbbox((0, 0), text, font=font)
    width = box[2] - box[0]
    draw.text(((W - width) / 2, y), text, font=font, fill=colour)


def arrow(draw, cx, cy, shaft=60, head=26, half=13, colour=BORDER, width=3):
    """Hollow right-pointing arrow: straight shaft plus an open triangular head."""
    left = cx - (shaft + head) / 2
    right = cx + (shaft + head) / 2
    tip_x = right
    body_right = right - head
    draw.line([(left, cy), (body_right, cy)], fill=colour, width=width)
    draw.line([(body_right, cy - half), (tip_x, cy)], fill=colour, width=width)
    draw.line([(body_right, cy + half), (tip_x, cy)], fill=colour, width=width)


def build(name="Timewise"):
    canvas = gradient()
    # Rounded frame with a thin outline, matching the MacDay installer.
    mask = Image.new("L", (W * 2, H * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, W * 2 - 1, H * 2 - 1], radius=72, fill=255)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(canvas, (0, 0), mask.resize((W, H), Image.LANCZOS))

    draw = ImageDraw.Draw(out)
    draw.rounded_rectangle([0, 0, W - 1, H - 1], radius=36, outline=BORDER, width=1)

    centred(draw, name, ImageFont.truetype(BOLD, 42), 48, WHITE)
    centred(draw, "Drag " + name + " onto Applications", ImageFont.truetype(REG, 17), 104, GREY)
    arrow(draw, W / 2, 190)
    return out


if __name__ == "__main__":
    target = sys.argv[1] if len(sys.argv) > 1 else "Support/dmg-background.png"
    build().save(target)
    print("wrote", target)
