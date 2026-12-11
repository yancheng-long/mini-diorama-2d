import math
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\admin\.gemini\antigravity\scratch\mini-diorama-2d"
SPRITES = os.path.join(ROOT, "assets", "sprites")


def c8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def sh(rgb, k: float, a: int = 255):
    return (c8(rgb[0] * k), c8(rgb[1] * k), c8(rgb[2] * k), a)


def fill(px, ox, x0, y0, x1, y1, col):
    for y in range(int(y0), int(y1)):
        for x in range(int(x0), int(x1)):
            px[ox + x, y] = col


def gen_guardrail():
    # Ref: Yongjia Rd grey galvanized 2-rail tubular pedestrian guardrail (32x5, 11 slices = 9.35 Z ~ 0.85m)
    sw, sh_h, slices = 32, 5, 11
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    posts = [1, 15, 30]
    for s in range(slices):
        ox = s * sw
        zk = 0.74 + (s / (slices - 1)) * 0.34
        steel = (138, 144, 150)
        dark_steel = (88, 94, 100)
        # Base mounting plates (s=0..1)
        if s <= 1:
            for p in posts:
                fill(px, ox, max(0, p - 1), 1, min(sw, p + 2), 4, sh(dark_steel, zk))
        # Main vertical posts (s=2..10)
        else:
            for p in posts:
                px[ox + p, 2] = sh(steel, zk * 1.05)
                if s <= 9:
                    px[ox + p, 1] = sh(dark_steel, zk)
                    px[ox + p, 3] = sh(dark_steel, zk)
        # Lower horizontal bar (s=3) & crisp top tubular handrail (s=9..10)
        if s == 3 or s >= 9:
            col = (166, 172, 178) if s == 10 else steel
            for x in range(1, sw - 1):
                px[ox + x, 2] = sh(col, zk * (0.94 + 0.08 * ((x % 3) / 2.0)))
                if s == 9:
                    px[ox + x, 1] = sh(dark_steel, zk)
        # Fine vertical picket bars between lower & upper rails (s=4..8, every 4px!)
        if 4 <= s <= 8:
            for x in range(4, sw - 3, 4):
                px[ox + x, 2] = sh((122, 128, 134), zk)
    img.save(os.path.join(SPRITES, "prop_yj_guardrail.png"))


def gen_phone_booth():
    # Ref: Shanghai Yongjia Rd iconic bright-red double-bay public telephone booth (20x12, 27 slices = 23 Z ~ 2.1m)
    sw, sh_h, slices = 20, 12, 27
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    red = (176, 42, 38)
    red_hi = (198, 56, 48)
    red_dk = (128, 28, 26)
    glass = (138, 176, 194)
    for s in range(slices):
        ox = s * sw
        zk = 0.72 + (s / (slices - 1)) * 0.34
        if s <= 1:
            # Dark cast-iron plinth slab
            fill(px, ox, 1, 1, 19, 11, sh((52, 56, 62), zk))
        elif s <= 20:
            # Back solid red wall (y=2) & 3 red steel pillars (x=2, x=9..10, x=17)
            fill(px, ox, 2, 2, 18, 3, sh(red, zk))
            for px0 in [2, 9, 10, 17]:
                fill(px, ox, px0, 2, px0 + 1, 10, sh(red_hi if s >= 14 else red, zk))
            # Solid lower kick-plate (s=2..4)
            if s <= 4:
                fill(px, ox, 2, 9, 18, 10, sh(red_dk, zk))
                fill(px, ox, 2, 2, 3, 10, sh(red_dk, zk))
                fill(px, ox, 17, 2, 18, 10, sh(red_dk, zk))
            else:
                # Translucent glass panes on front (y=9) and sides (x=2, x=17)
                for x in [3, 4, 5, 6, 7, 8, 11, 12, 13, 14, 15, 16]:
                    px[ox + x, 9] = sh(glass, zk, 132)
                for y in range(4, 9):
                    px[ox + 2, y] = sh(glass, zk, 126)
                    px[ox + 17, y] = sh(glass, zk, 126)
                # Twin grey payphone boxes + dark handsets mounted on inner back wall (visible through glass!)
                if 11 <= s <= 16:
                    for bx in [4, 12]:
                        fill(px, ox, bx, 3, bx + 3, 5, sh((86, 92, 98), zk))
                        if 12 <= s <= 15:
                            px[ox + bx + 3, 4] = sh((34, 36, 40), zk)  # black handset
        elif s <= 22:
            # Classic cream/white illuminated "TEL / 电话" header fascia band
            fill(px, ox, 1, 1, 19, 11, sh(red, zk))
            fill(px, ox, 3, 10, 17, 11, sh((214, 210, 196), zk))
            fill(px, ox, 3, 1, 17, 2, sh((214, 210, 196), zk))
            if s == 21:
                for lx in [5, 7, 12, 14]:
                    px[ox + lx, 10] = sh(red_dk, zk)  # tiny red lettering hints
        else:
            # Stepped overhanging red canopy roof (s=23..26)
            inset = max(0, s - 24)
            fill(px, ox, inset, inset, sw - inset, sh_h - inset, sh(red_hi if s == 26 else red, zk))
    img.save(os.path.join(SPRITES, "prop_yj_phone_booth.png"))


def gen_utility_pole():
    # Ref: Yongjia Rd concrete utility pole with yellow-black diagonal hazard base, pole-mounted transformer & double crossarm (14x14, 46 slices)
    sw, sh_h, slices = 14, 14, 46
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 6.5, 6.5
    for s in range(slices):
        ox = s * sw
        zk = 0.72 + (s / (slices - 1)) * 0.34
        # Concrete shaft tapers slightly with height
        r_pole = 2.3 if s < 14 else (2.0 if s < 30 else 1.7)
        for y in range(sh_h):
            for x in range(sw):
                if math.hypot(x - cx, y - cy) <= r_pole:
                    if s < 12:
                        # Crisp yellow-and-black diagonal warning stripes at pole base!
                        stripe = ((x + y + s) // 2) % 2 == 0
                        col = (206, 170, 42) if stripe else (36, 38, 42)
                    else:
                        grime = 0.90 if ((x * 5 + s * 3) % 7 == 0) else 1.0
                        col = (140 * grime, 142 * grime, 144 * grime)
                    px[ox + x, y] = sh(col, zk)
        # Pole-mounted steel CDM electrical transformer box on east side (s=26..35)
        if 26 <= s <= 35:
            fill(px, ox, 9, 4, 13, 10, sh((104, 110, 116) if s < 34 else (136, 140, 144), zk))
            if s == 27 or s == 34:
                fill(px, ox, 7, 6, 9, 8, sh((74, 78, 84), zk))  # mounting brackets
        # Steel crossarm & tiny brown ceramic insulators near top (s=41..45)
        if 41 <= s <= 42:
            fill(px, ox, 1, 6, 13, 8, sh((92, 96, 102), zk))
        if 43 <= s <= 44:
            for ix in [2, 4, 9, 11]:
                px[ox + ix, 6] = sh((118, 72, 52), zk)
                px[ox + ix, 7] = sh((118, 72, 52), zk)
    img.save(os.path.join(SPRITES, "prop_yj_utility_pole.png"))


def gen_hydrant():
    # Ref: Yongjia Rd red cast-iron sidewalk fire hydrant with brass side caps (8x8, 11 slices = 9.35 Z ~ 0.80m)
    sw, sh_h, slices = 8, 8, 11
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 3.5, 3.5
    for s in range(slices):
        ox = s * sw
        zk = 0.74 + (s / (slices - 1)) * 0.34
        if s <= 1:
            # Concrete collar flange
            for y in range(sh_h):
                for x in range(sw):
                    if math.hypot(x - cx, y - cy) <= 2.9:
                        px[ox + x, y] = sh((116, 118, 120), zk)
        elif s <= 8:
            r_lim = 2.4 if s == 8 else 2.0
            for y in range(sh_h):
                for x in range(sw):
                    if math.hypot(x - cx, y - cy) <= r_lim:
                        px[ox + x, y] = sh((182, 40, 36), zk)
            # Side brass/silver hose nozzle caps (s=5..6)
            if 5 <= s <= 6:
                px[ox + 1, 3] = sh((192, 168, 96), zk)
                px[ox + 1, 4] = sh((192, 168, 96), zk)
                px[ox + 6, 3] = sh((192, 168, 96), zk)
                px[ox + 6, 4] = sh((192, 168, 96), zk)
        else:
            # Domed red cap + brass pentagon nut on top
            r_lim = 1.6 if s == 9 else 0.9
            col = (196, 52, 46) if s == 9 else (204, 176, 94)
            for y in range(sh_h):
                for x in range(sw):
                    if math.hypot(x - cx, y - cy) <= r_lim:
                        px[ox + x, y] = sh(col, zk)
    img.save(os.path.join(SPRITES, "prop_yj_hydrant.png"))


def junction_stack(name, width, depth, count, render):
    atlas = Image.new("RGBA", (width * count, depth))
    for z in range(count):
        tile = Image.new("RGBA", (width, depth))
        render(ImageDraw.Draw(tile), z)
        atlas.paste(tile, (z * width, 0))
    atlas.save(os.path.join(SPRITES, name + ".png"))


def signal_pole(draw, z, x, y, pole_top):
    if z < 2:
        draw.rectangle((x - 2, y - 2, x + 2, y + 2), fill=(86, 89, 86))
    if z <= pole_top:
        draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=(117, 126, 124))
        draw.point((x - 1, y + 1), fill=(156, 163, 155))
        draw.point((x + 1, y - 1), fill=(81, 91, 92))


def gen_vehicle_signal():
    def paint(draw, z):
        signal_pole(draw, z, 7, 4, 42)
        if z in (36, 42):
            draw.line((3, 4, 7, 4), fill=(103, 111, 108))
        if 31 <= z <= 49:
            draw.rounded_rectangle((0, 2, 6, 6), radius=1, fill=(42, 47, 47), outline=(99, 105, 103))
            draw.line((1, 6, 5, 6), fill=(40, 44, 44))
        for center_z, lamp in ((35, (42, 58, 50)), (40, (59, 51, 38)), (45, (200, 63, 44))):
            dz = abs(z - center_z)
            if dz == 2:
                draw.line((1, 7, 5, 7), fill=(36, 43, 43))
            elif dz <= 1:
                draw.line((2 if dz else 1, 7, 4 if dz else 5, 7), fill=lamp)
                if not dz and center_z == 45:
                    draw.point((3, 7), fill=(238, 114, 72))
    junction_stack("prop_yj_vehicle_signal", 15, 9, 50, paint)


def gen_ped_signal():
    def paint(draw, z):
        signal_pole(draw, z, 5, 4, 25)
        if 24 <= z <= 35:
            draw.rounded_rectangle((2, 2, 8, 6), radius=1, fill=(41, 46, 45), outline=(87, 92, 88))
        if z in (24, 30, 35):
            draw.line((2, 7, 8, 7), fill=(38, 43, 43))
        if z in (31, 32, 34):
            draw.point((5, 7), fill=(213, 68, 47))
        if z in (31, 33):
            for x in (4, 6):
                draw.point((x, 7), fill=(181, 53, 38))
        if 26 <= z <= 28:
            draw.line((4, 7, 6, 7), fill=(45, 57, 49))
    junction_stack("prop_yj_ped_signal", 11, 9, 36, paint)


def gen_street_sign():
    font_path = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts", "msyh.ttc")
    font = ImageFont.truetype(font_path, 7)
    names = []
    for name in ("永嘉路", "太原路"):
        bitmap = Image.new("L", (23, 7))
        ImageDraw.Draw(bitmap).text((1, -1), name, font=font, fill=255)
        names.append(bitmap)

    def paint(draw, z):
        signal_pole(draw, z, 12, 12, 41)
        for start, axis, name in ((27, "x", names[0]), (35, "y", names[1])):
            if not start <= z <= start + 7:
                continue
            border = z in (start, start + 7)
            blue = (65, 109, 147)
            white = (198, 206, 191)
            for side in (11, 13):
                for i in range(1, 24):
                    back = side == (11 if axis == "x" else 13)
                    glyph_x = 23 - i if back else i - 1
                    ink = not border and name.getpixel((glyph_x, start + 6 - z)) > 96
                    color = white if border or i in (1, 23) or ink else blue
                    draw.point((i, side) if axis == "x" else (side, i), fill=color)
    junction_stack("prop_yj_street_sign", 25, 25, 43, paint)


if __name__ == "__main__":
    gen_guardrail()
    gen_phone_booth()
    gen_utility_pole()
    gen_hydrant()
    gen_vehicle_signal()
    gen_ped_signal()
    gen_street_sign()
    print("Generated all 4 bespoke 1:1 Yongjia Rd streetscape props!")
