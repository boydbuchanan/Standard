"""Draws our own attack pictures for the nameplates' distance, in StandardContext/Media
(range-{charge,throw,judgement,instant,bolt,shoot,nuke,snipe}.tga). Each is in the color of its
yards: white for the close-in ones, yellow for ranged, orange for the farthest.

Run from the project folder:  python tools/make_range_icons.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "StandardContext" / "Media"
SIZE = 32
UNIT = 4  # shapes are given on a 128 square and drawn this much larger, for smooth edges
DARK = (15, 10, 5)
WHITE, WHITE_SHADE = (255, 255, 255), (170, 190, 220)
YELLOW, YELLOW_PALE = (255, 209, 0), (255, 244, 190)
ORANGE, ORANGE_PALE = (255, 128, 0), (255, 222, 190)


def scaled(points):
    return [(x * UNIT, y * UNIT) for x, y in points]


def poly(*points):
    return lambda draw: draw.polygon(scaled(points), fill=255)


def box(cx, cy, r):
    return scaled([(cx - r, cy - r), (cx + r, cy + r)])


def disc(cx, cy, r):
    return lambda draw: draw.ellipse(box(cx, cy, r), fill=255)


def line(a, b, width):
    """With round ends."""
    def shape(draw):
        draw.line(scaled([a, b]), fill=255, width=width * UNIT)
        for x, y in (a, b):
            disc(x, y, width / 2)(draw)
    return shape


def arc(r, start, end, width):
    """Part of a circle about the middle; degrees clockwise from three o'clock."""
    def shape(draw):
        draw.arc(box(64, 64, r), start, end, fill=255, width=width * UNIT)
        for angle in (start, end):
            middle = r - width / 2
            disc(64 + middle * math.cos(math.radians(angle)), 64 + middle * math.sin(math.radians(angle)),
                 width / 2)(draw)
    return shape


# Each picture is a list of (color, shape), the later over the earlier.
ICONS = {
    # Two chevrons at speed.
    "charge": [
        (WHITE_SHADE, line((10, 50), (32, 50), 11)), (WHITE_SHADE, line((10, 78), (32, 78), 11)),
        (WHITE, poly((30, 16), (52, 16), (86, 64), (52, 112), (30, 112), (64, 64))),
        (WHITE, poly((66, 16), (88, 16), (122, 64), (88, 112), (66, 112), (100, 64))),
    ],
    # An axe turning over in the air: nothing like a sword or dagger.
    "throw": [
        (YELLOW_PALE, arc(60, 135, 215, 10)), (YELLOW_PALE, arc(40, 150, 212, 9)),
        (YELLOW, line((46, 104), (92, 40), 15)),
        (YELLOW, poly((62, 26), (80, 8), (106, 12), (122, 34), (120, 62), (102, 74), (96, 50), (82, 36))),
    ],
    # A hammer.
    "judgement": [
        (WHITE_SHADE, line((16, 110), (70, 48), 17)),
        (WHITE, poly((63, 6), (120, 56), (93, 88), (36, 38))),
    ],
    # A bolt of lightning, for what is cast at once.
    "instant": [
        (WHITE, poly((76, 6), (26, 72), (56, 72), (44, 122), (102, 50), (70, 50), (96, 6))),
    ],
    # A fireball.
    "bolt": [
        (YELLOW, poly((52, 82), (10, 56), (48, 60), (8, 10), (64, 44), (52, 6), (108, 58), (112, 80), (80, 116))),
        (YELLOW, disc(82, 84, 36)), (YELLOW_PALE, disc(88, 90, 20)),
    ],
    # An arrow.
    "shoot": [
        (YELLOW, line((30, 98), (90, 38), 13)),
        (YELLOW, poly((122, 6), (106, 62), (92, 36), (66, 22))),
        (YELLOW_PALE, poly((44, 84), (18, 82), (6, 98), (30, 98))),
        (YELLOW_PALE, poly((44, 84), (46, 110), (30, 122), (30, 98))),
    ],
    # A bullseye.
    "nuke": [
        (ORANGE, disc(64, 64, 60)), (ORANGE_PALE, disc(64, 64, 43)),
        (ORANGE, disc(64, 64, 27)), (ORANGE_PALE, disc(64, 64, 11)),
    ],
    # A sight's crosshair.
    "snipe": [
        (ORANGE, arc(50, 0, 360, 13)),
        (ORANGE, line((64, 8), (64, 36), 13)), (ORANGE, line((64, 92), (64, 120), 13)),
        (ORANGE, line((8, 64), (36, 64), 13)), (ORANGE, line((92, 64), (120, 64), 13)),
        (ORANGE, disc(64, 64, 11)),
    ],
}


def render(name, size=SIZE):
    """The picture with a dark edge round it, so it stands out from the ground behind."""
    shapes = Image.new("RGBA", (128 * UNIT, 128 * UNIT), (0, 0, 0, 0))
    for color, shape in ICONS[name]:
        mask = Image.new("L", shapes.size, 0)
        shape(ImageDraw.Draw(mask))
        shapes.paste(Image.new("RGBA", shapes.size, color + (255,)), (0, 0), mask)
    shapes = shapes.resize((128, 128), Image.LANCZOS)
    edge = shapes.getchannel("A").filter(ImageFilter.MaxFilter(11))
    picture = Image.new("RGBA", (128, 128), DARK + (0,))
    picture.paste(Image.new("RGBA", (128, 128), DARK + (255,)), (0, 0), edge)
    picture.alpha_composite(shapes)
    return picture.resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for icon in ICONS:
        render(icon).save(OUT / f"range-{icon}.tga", compression=None)
    print("wrote", ", ".join(f"range-{n}.tga" for n in ICONS), "in", OUT)
