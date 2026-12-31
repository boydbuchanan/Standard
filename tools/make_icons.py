"""Draws our own small pictures, in Standard/Media: the mouse ones the bars use
(mouse-{left,right,back,forward}.tga), the arrowhead on the arms of the D-pad menus (arrow.tga), the
plate with its raised D-pad under them in two sizes (dpad.tga, dpad-large.tga), the raised D-pad and round
pad with no plate for the bars' Action Pads (cross.tga, wheel.tga), the tab a menu's title stands on (tab.tga), the raised slab under the spellbook's rows (raised.tga) and the glow round what is
in use (glow.tga).

Run from the project folder:  python tools/make_icons.py [preview.png]
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "Standard" / "Media"
SIZE, BIG = 32, 256  # drawn large, then shrunk for smooth edges
DARK, LIGHT, GOLD = (20, 20, 20, 255), (215, 215, 215, 255), (255, 195, 0, 255)


BODY = (84, 8, 240, 248)
# The two thumb buttons stick out of the left side, Forward above Back.
SIDE = {"forward": (12, 84, 120, 148), "back": (12, 154, 120, 218)}


def mouse(button):
    image = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    # Under the body, so they are joined to it and only the part outside it shows.
    for name, box in SIDE.items():
        draw.rounded_rectangle(box, radius=22, fill=GOLD if name == button else LIGHT, outline=DARK, width=18)
    body = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(body).rounded_rectangle(BODY, radius=72, fill=255)
    fill = Image.new("RGBA", (BIG, BIG), LIGHT)
    patch = ImageDraw.Draw(fill)
    middle = (BODY[0] + BODY[2]) // 2
    if button == "left":
        patch.rectangle((0, 0, middle, 108), fill=GOLD)
    elif button == "right":
        patch.rectangle((middle, 0, BIG, 108), fill=GOLD)
    image.paste(fill, (0, 0), body)
    draw = ImageDraw.Draw(image)
    draw.line((BODY[0] + 8, 108, BODY[2] - 8, 108), fill=DARK, width=14)
    draw.line((middle, BODY[1] + 4, middle, 108), fill=DARK, width=14)
    draw.rounded_rectangle(BODY, radius=72, outline=DARK, width=18)
    return image.resize((SIZE, SIZE), Image.LANCZOS)


def arrowhead():
    """Pointing up, white so the game can colour it, in the middle so it can be turned about."""
    image = Image.new("RGBA", (BIG, BIG), (255, 255, 255, 0))
    draw = ImageDraw.Draw(image)
    corners = [(128, 68), (232, 188), (24, 188)]
    draw.polygon(corners, fill=(255, 255, 255, 255))
    draw.line(corners + corners[:2], fill=(255, 255, 255, 255), width=20, joint="curve")  # rounded
    return image.resize((SIZE, SIZE), Image.LANCZOS)


class Raised:
    """A picture measured in the game's units from its middle, with shapes standing off it: the D-pad's
    cross and the slab under a row. The colours are those of the game's round flyout."""

    def __init__(self, across, size):
        self.size, self.unit = size, size / across
        self.image = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    def mask(self, boxes):
        m = Image.new("L", (self.size, self.size), 0)
        d = ImageDraw.Draw(m)
        for x0, y0, x1, y1, r in boxes:
            d.rounded_rectangle([self.size / 2 + v * self.unit for v in (x0, y0, x1, y1)], r * self.unit, fill=255)
        return m

    def shift(self, m, by_x, by_y):
        out = Image.new("L", m.size, 0)
        out.paste(m, (int(by_x * self.unit), int(by_y * self.unit)))
        return out

    def blur(self, m, by):
        return m.filter(ImageFilter.GaussianBlur(by * self.unit))

    def paint(self, m, colour):
        layer = Image.new("RGBA", self.image.size, colour[:3] + (0,))
        layer.putalpha(m.point(lambda v: v * colour[3] // 255))
        self.image.alpha_composite(layer)

    def edge(self, m, by_x, by_y, soft):
        """The strip of m along one side: what moving it that far uncovers."""
        return ImageChops.multiply(self.blur(ImageChops.subtract(m, self.shift(m, by_x, by_y)), soft), m)

    def plate(self, half, radius=18, shadow=False):
        """The dark plate with its thin ring, half as wide as half."""
        def square(inset):
            side = half - inset
            return self.mask([(-side, -side, side, side, radius - inset)])

        if shadow:
            self.paint(self.blur(self.shift(square(0), 1, 1.5), 2), (0, 0, 0, 100))
        self.paint(square(0), (10, 8, 7, 255))      # a dark edge
        self.paint(square(1.2), (104, 94, 86, 255))  # a thin ring
        self.paint(square(2.8), (20, 16, 14, 248))   # darker than what is raised off it

    def raise_(self, shape):
        self.paint(self.blur(self.shift(shape, 1, 1.5), 1), (0, 0, 0, 150))
        self.paint(shape, (70, 60, 54, 255))
        self.paint(self.edge(shape, 1.6, 1.6, 0.4), (176, 160, 140, 210))  # lit along the top and left
        self.paint(self.edge(shape, -1.4, -1.4, 0.4), (14, 10, 8, 180))    # shaded along the bottom and right


def dpad(across, pixels, half, arm, reach):
    """A plate with a D-pad raised off it, its arms running out over the plate's border. In the game's
    units: the picture's width, the plate's half width (none for no plate), an arm's, and how far an arm
    reaches."""
    art = Raised(across, 4 * pixels)
    if half:
        art.plate(half, shadow=True)
    art.raise_(art.mask([(-arm, -reach, arm, reach, 7), (-reach, -arm, reach, arm, 7)]))
    return art.image.resize((pixels, pixels), Image.LANCZOS)


def wheel(across, pixels, arm, reach):
    """The round one, with no plate: a raised cross with round ends and curves where the arms meet. It
    goes under the face buttons."""
    art = Raised(across, 4 * pixels)
    cross = art.mask([(-arm, -reach, arm, reach, arm), (-reach, -arm, reach, arm, arm)])
    art.raise_(art.blur(cross, 7).point(lambda v: 255 if v > 127 else 0))
    return art.image.resize((pixels, pixels), Image.LANCZOS)


def square_mask():
    """The shape inside the game's square gamepad border, corners cut off, to clip what lies under it
    (Clusters.lua). The game's own SquareMask is solid to its edges and clips nothing. In 64ths of the
    border: 2 in from each side, under its frame, with the corners cut where the frame cuts them."""
    big, edge, cut = 16, 2, 8
    far = 64 - edge
    corners = [(cut - edge, edge), (64 - cut + edge, edge), (far, cut - edge), (far, 64 - cut + edge),
               (64 - cut + edge, far), (cut - edge, far), (edge, 64 - cut + edge), (edge, cut - edge)]
    shape = Image.new("L", (64 * big, 64 * big), 0)
    ImageDraw.Draw(shape).polygon([(x * big, y * big) for x, y in corners], fill=255)
    shape = shape.resize((64, 64), Image.LANCZOS)
    return Image.merge("RGBA", (shape, shape, shape, shape))


def tab():
    """A small plate, 32 across, that the game cuts in nine for the title's tab (Standard.TitleTab)."""
    art = Raised(32, 512)
    art.plate(16, radius=9)
    return art.image.resize((64, 64), Image.LANCZOS)


def slab():
    """One raised square, 32 across, that the game cuts in nine and stretches (Standard.Raised)."""
    art = Raised(32, 512)
    art.raise_(art.mask([(-13, -13, 13, 13, 9)]))
    return art.image.resize((64, 64), Image.LANCZOS)


def glow():
    """The gold glow round what is in use: 40 across, round a square of 26 with rounded corners, the
    game cutting it in nine (Standard.Glow). How strong it is, unit by unit outwards from the edge."""
    strength = [0.3, 0.6, 0.45, 0.3, 0.18, 0.09, 0.04, 0.0]
    pixels, across, half, radius = 128, 40, 13, 6
    image = Image.new("RGBA", (pixels, pixels), (255, 204, 51, 0))
    for y in range(pixels):
        for x in range(pixels):
            dx = abs((x + 0.5) * across / pixels - across / 2) - (half - radius)
            dy = abs((y + 0.5) * across / pixels - across / 2) - (half - radius)
            out = (max(dx, 0) ** 2 + max(dy, 0) ** 2) ** 0.5 + min(max(dx, dy), 0) - radius
            if out > 0:
                at = max(out - 0.5, 0)
                n = min(int(at), len(strength) - 2)
                a = strength[n] + (strength[n + 1] - strength[n]) * min(at - n, 1)
                image.putpixel((x, y), (255, 204, 51, round(255 * a * min(out * pixels / across, 1))))
    return image


icons = {name: mouse(name) for name in ("left", "right", "back", "forward")}
OUT.mkdir(exist_ok=True)
for name, image in icons.items():
    image.save(OUT / f"mouse-{name}.tga", compression=None)
if len(sys.argv) > 1:
    # Enlarged, and below that at about the size they appear on a 1440p screen.
    sheet = Image.new("RGBA", (4 * 140, 180), (60, 40, 30, 255))
    for i, name in enumerate(icons):
        big = icons[name].resize((128, 128), Image.NEAREST)
        sheet.paste(big, (i * 140 + 6, 6), big)
        small = icons[name].resize((24, 24), Image.LANCZOS)
        sheet.paste(small, (i * 140 + 58, 146), small)
    sheet.save(sys.argv[1])
arrowhead().save(OUT / "arrow.tga", compression=None)
dpad(180, 256, 82, 27, 83).save(OUT / "dpad.tga", compression=None)
dpad(270, 512, 126, 40, 127).save(OUT / "dpad-large.tga", compression=None)
dpad(180, 256, None, 27, 83).save(OUT / "cross.tga", compression=None)
wheel(180, 256, 29, 83).save(OUT / "wheel.tga", compression=None)
square_mask().save(OUT / "square-mask.tga", compression=None)
tab().save(OUT / "tab.tga", compression=None)
slab().save(OUT / "raised.tga", compression=None)
glow().save(OUT / "glow.tga", compression=None)
print("wrote dpad.tga, dpad-large.tga, cross.tga, wheel.tga, square-mask.tga, tab.tga, raised.tga, glow.tga, arrow.tga,", ", ".join(f"mouse-{n}.tga" for n in icons))
