"""Draws our own small pictures, in Standard/Media: the mouse ones the bars use
(mouse-{left,right,back,forward}.tga) and the arrowhead round the grid menus (arrow.tga).

Run from the project folder:  python tools/make_icons.py [preview.png]
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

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
print("wrote arrow.tga,", ", ".join(f"mouse-{n}.tga" for n in icons))
