#!/usr/bin/env python3
"""Write Support/AppIcon.icns for Timewise — no iconutil, so it runs on Linux.

A clock face: dark rounded square, light ring with 12 ticks, orange hands at 10:10.
Run:  python3 Support/make_icon.py
      python3 Support/make_icon.py --preview /tmp/timewise.png
"""

import io
import math
import struct
import sys

from PIL import Image, ImageDraw

SIZE = 1024
BG_TOP = (42, 42, 46)
BG_BOTTOM = (14, 14, 16)
RING = (238, 238, 243)
TICK = (150, 150, 158)
ORANGE = (255, 159, 10)

ENTRIES = {
    "ic07": 128,
    "ic08": 256,
    "ic09": 512,
    "ic10": 1024,
    "ic11": 32,
    "ic12": 64,
    "ic13": 256,
    "ic14": 512,
}


def gradient(size=SIZE):
    img = Image.new("RGB", (size, size))
    draw = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        colour = tuple(int(a + (b - a) * t) for a, b in zip(BG_TOP, BG_BOTTOM))
        draw.line([(0, y), (size, y)], fill=colour)
    return img


def hand(draw, centre, angle_deg, length, width, colour):
    """A hand from `centre` at `angle_deg` (0 = 12 o'clock, timewise), rounded tip."""
    rad = math.radians(angle_deg - 90)
    cx, cy = centre
    tip = (cx + length * math.cos(rad), cy + length * math.sin(rad))
    draw.line([centre, tip], fill=colour, width=width)
    r = width / 2
    draw.ellipse([tip[0] - r, tip[1] - r, tip[0] + r, tip[1] + r], fill=colour)
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=colour)


def clock_face(size=SIZE):
    """RGBA icon: rounded square with a clock face, supersampled art."""
    scale = 2
    s = size * scale
    canvas = gradient(size).resize((s, s), Image.LANCZOS).convert("RGBA")
    draw = ImageDraw.Draw(canvas)
    centre = (s / 2, s / 2)
    radius = s * 0.335

    # Ring
    ring_w = int(s * 0.030)
    draw.ellipse(
        [centre[0] - radius, centre[1] - radius, centre[0] + radius, centre[1] + radius],
        outline=RING,
        width=ring_w,
    )

    # Hour ticks
    for hour in range(12):
        angle = hour * 30
        rad = math.radians(angle - 90)
        inner = radius - ring_w * 2.4
        outer = radius - ring_w * 0.9
        x1 = centre[0] + inner * math.cos(rad)
        y1 = centre[1] + inner * math.sin(rad)
        x2 = centre[0] + outer * math.cos(rad)
        y2 = centre[1] + outer * math.sin(rad)
        major = hour % 3 == 0
        draw.line([(x1, y1), (x2, y2)], fill=RING if major else TICK, width=int(s * (0.013 if major else 0.007)))

    # Hands at 10:10 (hour 10h10m -> 305deg, minute 10m -> 60deg)
    hand(draw, centre, 305, radius * 0.50, int(s * 0.042), RING)
    hand(draw, centre, 60, radius * 0.74, int(s * 0.030), ORANGE)

    # Centre pin
    pin = s * 0.026
    draw.ellipse(
        [centre[0] - pin, centre[1] - pin, centre[0] + pin, centre[1] + pin],
        fill=ORANGE,
    )

    canvas = canvas.resize((size, size), Image.LANCZOS)

    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size * 4 - 1, size * 4 - 1], radius=int(size * 0.2255 * 4), fill=255
    )
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(canvas, (0, 0), mask.resize((size, size), Image.LANCZOS))
    return out


def write_icns(image, path):
    chunks = []
    for code, px in ENTRIES.items():
        buf = io.BytesIO()
        image.resize((px, px), Image.LANCZOS).save(buf, format="PNG")
        data = buf.getvalue()
        chunks.append(code.encode("ascii") + struct.pack(">I", len(data) + 8) + data)
    body = b"".join(chunks)
    with open(path, "wb") as fh:
        fh.write(b"icns" + struct.pack(">I", len(body) + 8) + body)


def ink_margins(image, colour=ORANGE, tolerance=40):
    import numpy as np

    arr = np.array(image.convert("RGB"))
    hit = (
        (abs(arr[:, :, 0].astype(int) - colour[0]) < tolerance)
        & (abs(arr[:, :, 1].astype(int) - colour[1]) < tolerance)
        & (abs(arr[:, :, 2].astype(int) - colour[2]) < tolerance)
    )
    ys, xs = np.where(hit)
    if len(xs) == 0:
        return None
    size = arr.shape[0]
    return {
        "left": int(xs.min()),
        "right": int(size - 1 - xs.max()),
        "top": int(ys.min()),
        "bottom": int(size - 1 - ys.max()),
    }


if __name__ == "__main__":
    args = sys.argv[1:]
    image = clock_face()
    if args and args[0] == "--preview":
        target = args[1] if len(args) > 1 else "/tmp/timewise-1024.png"
        image.save(target)
        print("wrote", target, "orange-ink margins:", ink_margins(image))
    else:
        target = args[0] if args else "Support/AppIcon.icns"
        write_icns(image, target)
        print("wrote", target, "orange-ink margins:", ink_margins(image))
