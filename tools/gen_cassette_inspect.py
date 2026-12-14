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


def label(cover, color):
    blue = color == "blue"
    art = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(art)
    ground = (18, 58, 91, 255) if blue else (100, 26, 22, 255)
    if color == "ash":
        ground = "#427769"
    elif color == "home":
        ground = "#a56b2b"
    elif color == "elegy":
        ground = "#47352d"
    elif color == "neon":
        ground = "#2c1e42"
    elif color == "alley":
        ground = "#4a7068"
    elif color == "mist":
        ground = "#3c4c57"
    elif color == "ferry":
        ground = "#1f344d"
    elif color == "requiem":
        ground = "#4d1f1d"
    elif color == "guofeng":
        ground = "#2c4c48"
    elif color == "mandopop":
        ground = "#6e3e28"
    elif color == "country":
        ground = "#7a5832"
    elif color == "blues":
        ground = "#243252"
    elif color == "jpop":
        ground = "#7a3b64"
    elif color == "anime":
        ground = "#234e78"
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
    if color in ("home", "ash", "elegy", "neon", "alley", "mist", "ferry", "requiem", "guofeng", "mandopop", "country", "blues", "jpop", "anime"):
        cover = Image.new("RGBA", (43,32), "#f3ad54")
        d = ImageDraw.Draw(cover)
        disk(d,29,9,6,"#fff0af")
        d.polygon([(0,18),(10,8),(21,16),(40,6),(43,10),(43,32),(0,32)],"#98533b")
        d.polygon([(0,13),(17,19),(42,12),(42,32),(0,32)],"#31363a")
        d.polygon([(22,17),(32,32),(7,32)],"#ddad72")
        if color == "ash":
            d.rectangle((0,0,42,31),"#8da89e")
            disk(d,28,9,7,"#cc5140")
            for x,y,w in [(0,12,8),(9,4,5),(15,9,4),(20,16,9),(30,13,5),(36,6,7)]:
                d.rectangle((x,y,x+w,31),"#293839")
        elif color == "elegy":
            d.rectangle((0,0,42,31),"#2d2729")
            d.rectangle((0,12,42,22),"#5c382c")
            d.rectangle((0,18,42,25),"#8c4a32")
            disk(d,27,15,6,"#d6944b")
            for x,y,w in [(0,10,7),(8,6,5),(14,14,6),(22,19,8),(31,11,5),(37,7,6)]:
                d.rectangle((x,y,x+w,31),"#1a1719")
            d.line((0,23,42,21),"#3d3331",2)
        elif color == "neon":
            d.rectangle((0,0,42,31),"#161224")
            d.rectangle((0,18,42,31),"#211b36")
            for x,y,w in [(2,6,7),(11,9,6),(19,4,8),(29,8,6),(36,11,6)]:
                d.rectangle((x,y,x+w,24),"#0d0a17")
            d.line((4,11,16,11),"#e055a8",2)
            d.line((21,9,33,9),"#48d6e0",2)
            d.line((8,26,35,26),"#a84be0",1)
        elif color == "alley":
            d.rectangle((0,0,42,31),"#a8c4b8")
            disk(d,31,8,5,"#f4e8c1")
            d.polygon([(0,20),(14,12),(26,18),(42,10),(42,31),(0,31)],"#506b5c")
            d.rectangle((0,22,42,31),"#3b4642")
            d.line((12,22,22,31),"#d8d2be",2)
        elif color == "mist":
            d.rectangle((0,0,42,31),"#6a7a84")
            d.rectangle((0,13,42,23),"#8b9ca6")
            d.rectangle((0,22,42,31),"#323c42")
            d.line((6,31,18,16),"#1b2126",2)
            d.line((36,31,24,16),"#1b2126",2)
            disk(d,21,11,4,"#dce6eb")
        elif color == "ferry":
            d.rectangle((0,0,42,31),"#132238")
            d.rectangle((0,18,42,31),"#1c3554")
            d.polygon([(8,19),(34,19),(31,24),(11,24)],"#0e141c")
            d.rectangle((14,14,28,19),"#c48e47")
            d.line((14,26,28,26),"#e8b86b",1)
        elif color == "requiem":
            d.rectangle((0,0,42,31),"#291214")
            d.rectangle((0,12,42,23),"#7a2622")
            disk(d,21,14,8,"#e67e38")
            for x,y,w in [(0,14,8),(10,8,5),(17,17,7),(26,9,6),(34,13,9)]:
                d.rectangle((x,y,x+w,31),"#140b0c")
        elif color == "guofeng":
            # Ink-wash mountains & full moon
            d.rectangle((0,0,42,31),"#c4cfc8")
            disk(d,30,9,6,"#f5eedc")
            d.polygon([(0,22),(11,11),(22,19),(35,12),(42,18),(42,31),(0,31)],"#435c57")
            d.polygon([(0,25),(16,17),(29,24),(42,19),(42,31),(0,31)],"#1e2e2b")
        elif color == "mandopop":
            # Warm retro 90s amber cassette dusk
            d.rectangle((0,0,42,31),"#d68a47")
            d.rectangle((0,15,42,23),"#9e482b")
            disk(d,20,14,7,"#fae1a5")
            d.rectangle((0,23,42,31),"#2b211e")
        elif color == "country":
            # Dusty golden desert highway
            d.rectangle((0,0,42,31),"#d4a66a")
            d.rectangle((0,16,42,31),"#8f5d32")
            d.polygon([(17,16),(25,16),(34,31),(8,31)],"#4a3b2e")
            d.line((21,17,21,30),"#e8cb7d",1)
        elif color == "blues":
            # Midnight indigo juke-joint neon
            d.rectangle((0,0,42,31),"#131b30")
            d.rectangle((0,19,42,31),"#1d2945")
            d.rectangle((10,9,32,20),"#2e4c7d","#669ee8")
            disk(d,21,14,3,"#f0c060")
        elif color == "jpop":
            # Pastel sunset Tokyo train silhouette
            d.rectangle((0,0,42,31),"#e88ca5")
            d.rectangle((0,12,42,22),"#f2b880")
            d.rectangle((0,21,42,31),"#342c47")
            d.rectangle((5,17,37,22),"#e8ecf2")
            d.line((5,20,37,20),"#5298d6",2)
        elif color == "anime":
            # Bright dawn sky & soaring wing clouds
            d.rectangle((0,0,42,31),"#3b82c4")
            d.rectangle((0,14,42,25),"#8cc8f2")
            disk(d,21,19,7,"#fff6cf")
            d.polygon([(0,24),(15,19),(27,23),(42,17),(42,31),(0,31)],"#1e3354")
        shell_bg = {"elegy":"#282524","neon":"#1e182b","alley":"#d2d8d0","mist":"#343b40","ferry":"#1c2633","requiem":"#241818","guofeng":"#263633","mandopop":"#3d2920","country":"#473624","blues":"#1b2438","jpop":"#f0e4e8","anime":"#1e344d"}.get(color, "#383933")
        shell_rim = {"elegy":"#9b876a","neon":"#8b6bb8","alley":"#7c968b","mist":"#7f929e","ferry":"#b88d52","requiem":"#c98d4a","guofeng":"#8fb5a8","mandopop":"#d6955a","country":"#c9a26b","blues":"#6a8ec4","jpop":"#d97c9b","anime":"#68b5eb"}.get(color, "#9b9886")
        lbl_map = {"ash":"#86beaa","elegy":"#b88246","neon":"#7c4eb8","alley":"#8ab5a4","mist":"#7c93a3","ferry":"#3d628c","requiem":"#b84735","guofeng":"#497a71","mandopop":"#b5653a","country":"#b38246","blues":"#345082","jpop":"#c9698b","anime":"#3b7ec2"}
        for w,h,n,suffix in [(60,38,6,""),(10,6,3,"_inventory"),(4,4,1,"_world")]:
            strip = Image.new("RGBA",(w*n,h))
            for i in range(n):
                face = Image.new("RGBA",(60,38))
                pen = ImageDraw.Draw(face)
                pen.rounded_rectangle((0,0,59,37),3,shell_bg,shell_rim)
                if i == n-1:
                    pen.rectangle((5,4,54,28),lbl_map.get(color, "#ffb642"))
                    face.paste(cover.resize((25,19),Image.Resampling.NEAREST),(6,5))
                    pen.rounded_rectangle((14,13,46,23),5,"#37271c")
                    for cx in [20,40]:
                        disk(pen,cx,18,4,"#e3dec5")
                        disk(pen,cx,18,2,"#272421")
                strip.paste(face.resize((w,h),Image.Resampling.NEAREST),(i*w,0))
            strip.save(SPRITES / f"cassette_tape_{color}{suffix}.png")
    else:
        cover = Image.open(SPRITES / f"cassette_cover_{color}.png").convert("RGBA")
    sticker = label(cover, color)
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
    for variant in ("red", "blue", "home", "ash", "elegy", "neon", "alley", "mist", "ferry", "requiem", "guofeng", "mandopop", "country", "blues", "jpop", "anime"):
        build_atlas(variant)
