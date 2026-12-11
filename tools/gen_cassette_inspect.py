"""Build the appraisal atlases from the two cropped cover textures."""
from math import cos, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw


SPRITES = Path(__file__).resolve().parents[1] / "assets" / "sprites"
WIDTH, HEIGHT, LAYERS = 240, 152, 48
PIXEL_SIZE = (88, 56)
SHELL = (4, 4, 235, 147)
HUBS = (78, 162)
CORNERS = ((17, 17), (222, 17), (17, 134), (222, 134), (120, 126))


def disk(draw, x, y, radius, fill, outline=None):
    draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill, outline)


def reel(draw, x, radius, face):
    y = 73
    disk(draw, x, y, radius, (48, 34, 27, 255), (23, 18, 17, 255))
    for r in range(radius - 2, 16, -2):
        disk(draw, x, y, r, None, (98 - r, 74 - r, 63 - r, 255))
    disk(draw, x, y, 15, (177, 181, 173, 255), (229, 234, 224, 255))
    disk(draw, x, y, 11, (37, 44, 49, 255), (101, 111, 113, 255))
    if face:
        draw.arc((x - 14, y - 14, x + 14, y + 14), 200, 322, (253, 249, 232, 255), 2)
    for tooth in range(6):
        a = tooth * pi / 3
        points = [(x + r * cos(a + b), y + r * sin(a + b))
                  for r, b in ((11, -.14), (11, .14), (7, .17), (7, -.17))]
        draw.polygon(points, (220, 226, 217, 255))


def label(cover, blue):
    art = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(art)
    ground = (18, 58, 91, 255) if blue else (100, 26, 22, 255)
    draw.rounded_rectangle((23, 18, 216, 105), 7, ground)
    portrait = cover.convert("RGB").resize((43, 32), Image.Resampling.NEAREST)
    portrait = portrait.quantize(colors=18, dither=Image.Dither.NONE).convert("RGBA")
    art.alpha_composite(portrait.resize((116, 87), Image.Resampling.NEAREST), (24, 19))
    draw = ImageDraw.Draw(art)
    ink = (198, 224, 239, 255) if blue else (251, 223, 192, 255)
    draw.rounded_rectangle((23, 18, 216, 105), 7, outline=ink, width=2)
    draw.text((145, 23), "SIDE A / 01", fill=ink)
    draw.text((145, 34), "NORMAL BIAS", fill=ink)
    draw.line((145, 47, 205, 47), fill=ink)
    draw.text((29, 92), "COMPACT CASSETTE", fill=ink, stroke_width=1, stroke_fill=ground)
    draw.text((173, 92), "TYPE I", fill=ink)
    draw.rounded_rectangle((54, 54, 186, 90), 17, fill=(0, 0, 0, 0), outline=ink, width=2)
    return art


def build_atlas(color):
    cover = Image.open(SPRITES / f"cassette_cover_{color}.png").convert("RGBA")
    sticker = label(cover, color == "blue")
    pixel_w, pixel_h = PIXEL_SIZE
    atlas = Image.new("RGBA", (pixel_w * LAYERS, pixel_h))
    for layer in range(LAYERS):
        plane = Image.new("RGBA", (WIDTH, HEIGHT))
        draw = ImageDraw.Draw(plane)
        bevel = min(layer, LAYERS - 1 - layer)
        inset = max(0, 3 - bevel)
        rim = tuple(v + inset if i < 2 else v - inset for i, v in enumerate(SHELL))
        draw.rounded_rectangle(rim, 8, outline=(112, 141, 151, 32), width=2)
        if 6 <= layer <= 38:
            reel(draw, HUBS[0], 27, layer == 38)
            reel(draw, HUBS[1], 23, layer == 38)
        if 4 <= layer <= 36:
            draw.line((39, 123, 79, 132, 160, 132, 198, 123), (83, 51, 34, 215), 2)
            for x in (39, 198):
                disk(draw, x, 122, 6, (109, 124, 131, 135), (177, 193, 195, 125))
        if layer in (2, 10, 24, 41):
            draw.rounded_rectangle((8, 8, 231, 143), 8, outline=(169, 192, 203, 75))
            draw.line((24, 111, 215, 111), (186, 212, 217, 58))
        if layer == 44:
            glaze = Image.new("RGBA", plane.size)
            g = ImageDraw.Draw(glaze)
            g.rounded_rectangle((7, 7, 232, 144), 8, fill=(99, 155, 173, 25), outline=(187, 213, 223, 225), width=3)
            g.rounded_rectangle((12, 12, 227, 139), 7, outline=(115, 160, 180, 95), width=2)
            g.line((26, 12, 169, 12, 180, 16), (235, 252, 253, 200), 2)
            g.line((9, 29, 9, 89), (218, 239, 243, 166), 2)
            g.line((194, 138, 223, 138, 228, 131), (204, 235, 240, 149), 2)
            g.rounded_rectangle((52, 52, 188, 92), 19, outline=(235, 248, 246, 155))
            g.line((94, 58, 110, 58, 120, 86, 113, 86), (209, 246, 251, 95), 2)
            g.polygon(((75, 112), (164, 112), (179, 140), (61, 140)), fill=(62, 79, 84, 61), outline=(172, 205, 211, 175))
            for x in (84, 101, 138, 155):
                g.rounded_rectangle((x - 5, 133, x + 5, 140), 2, fill=(16, 25, 28, 210), outline=(153, 195, 209, 175))
            for x, y in CORNERS:
                disk(g, x, y, 6, (54, 75, 82, 176), (210, 227, 230, 190))
                disk(g, x, y, 4, (166, 176, 178, 255), (239, 247, 246, 255))
                g.line((x - 2, y - 2, x + 2, y + 2), (45, 54, 57, 255), 1)
                g.line((x + 2, y - 2, x - 2, y + 2), (45, 54, 57, 255), 1)
            rng = Random(260)
            for _ in range(36):
                x, y = rng.randrange(11, 226), rng.choice((rng.randrange(8, 17), rng.randrange(112, 143)))
                g.line((x, y, x + 3, y - 1), (192, 220, 225, rng.randrange(15, 49)))
            plane.alpha_composite(glaze)
        if layer == 45:
            # Paper edge follows the same die-cut window and has its own depth.
            edge = Image.new("RGBA", plane.size, (109, 114, 108, 255))
            edge.putalpha(sticker.getchannel("A"))
            plane.alpha_composite(edge)
        elif layer == 46:
            plane.alpha_composite(sticker)
        # Sample authored pixels directly. Averaging here bleeds clear plastic
        # into the label outline and invents translucent pixels at cutouts.
        atlas.paste(plane.resize(PIXEL_SIZE, Image.Resampling.NEAREST), (layer * pixel_w, 0))
    atlas.save(SPRITES / f"ui_inspect_cassette_{color}.png", optimize=True)


if __name__ == "__main__":
    for variant in ("red", "blue"):
        build_atlas(variant)
