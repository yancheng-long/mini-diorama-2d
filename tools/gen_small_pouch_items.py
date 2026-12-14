"""Bake small inventory sprites to match the existing 20-texel water bottle."""
from pathlib import Path

from PIL import Image, ImageDraw


def sponge(draw, layer):
    color = (157 + 6 * layer, 128 + 4 * layer, 62) if layer < 4 else (47, 81 + layer * 3, 54)
    draw.rounded_rectangle((1, 1, 10, 7), radius=1, fill=color)
    pores = tuple(channel - 25 for channel in color)
    draw.point(((3, 2), (6, 2), (8, 4), (4, 5), (7, 6), (2, 6)), fill=pores)


def battery(draw, layer):
    right = 3 if layer in (1, 2) else 2
    draw.rectangle((2, 2, right, 6), fill=(43, 49, 50))
    draw.line((2, 2, right, 2), fill=(172, 110, 70))
    if layer in (1, 2):
        draw.point((2, 1), fill=(164, 170, 161))
        draw.point((3, 5), fill=(94, 101, 98))


def round_ammo(draw, layer):
    draw.line((2, 2, 2, 4), fill=(184, 146, 72) if layer else (112, 79, 40))
    if layer == 1:
        draw.line((3, 2, 3, 4), fill=(112, 79, 40))
    draw.point((2, 1), fill=(149, 98, 70))
    draw.point((2, 4), fill=(205, 166, 90))


def bake(name, width, height, count, paint):
    atlas = Image.new("RGBA", (width * count, height))
    for layer in range(count):
        tile = Image.new("RGBA", (width, height))
        paint(ImageDraw.Draw(tile), layer)
        atlas.paste(tile, (width * layer, 0))
    path = Path(__file__).resolve().parents[1] / "assets" / "sprites" / f"ui_pouch_{name}.png"
    atlas.save(path)


if __name__ == "__main__":
    bake("sponge", 12, 9, 6, sponge)
    bake("battery", 6, 8, 4, battery)
    bake("ammo", 5, 6, 3, round_ammo)
