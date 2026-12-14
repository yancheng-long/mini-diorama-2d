"""Generate B2-2: 1:1 Enterable Yongjia Road Streetfront Shops (永嘉大药房 & 永嘉老面馆).

Strictly based on 1980s Shanghai old-brand pharmacy & Yongjia Rd Benbang noodle shop references:
- Shared streetfront scale with BarberShop (108x86x35):
  - Pharmacy:    CORNER = (-310, 76), SIZE = (112, 86), 35-slice shell + 5-slice roof + 25-slice door
  - Noodle Shop: CORNER = (-196, 76), SIZE = (112, 86), 35-slice shell + 5-slice roof + 25-slice door
  Together with BarberShop at (-422, 76), all 3 enterable shops form a 338u wall-to-wall street terrace!
- Front facade is on the -Y (north) edge (y=4..6) facing Yongjia Road, matching BarberShop 100%!
- Static interior furniture is 3D-printed directly into each shop's shell for zero Z-clipping at 360 deg.
- Searchable containers (Pharmacy Herb Baizi Cabinet, Noodle Shop Kitchen Fridge) also output 1:1
  pixel-aligned hover silhouette proxies (Rule 6) & occupancy maps (Rule 4).
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from gen_yongjia_pavement import hash2

OUT = Path(__file__).resolve().parents[1] / "assets" / "sprites"
W, H = 112, 86
SHELL_SLICES = 35
DOOR_SLICES = 25


def shade(rgb, delta):
    return tuple(max(0, min(255, int(c + delta))) for c in rgb)


def make_atlas(name, width, height, slices, paint):
    img = Image.new("RGBA", (width * slices, height), (0, 0, 0, 0))
    for z in range(slices):
        layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        paint(ImageDraw.Draw(layer), z)
        img.paste(layer, (width * z, 0))
    out_p = OUT / f"{name}.png"
    img.save(out_p)
    print(f"Saved {out_p.name}: {img.size}")


def render_cn_sign(text: str, width: int, height: int, font_size: int = 9) -> Image.Image:
    bm = Image.new("L", (width, height), 0)
    font_path = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts" / "msyh.ttc"
    try:
        font = ImageFont.truetype(str(font_path), font_size)
    except Exception:
        font = ImageFont.load_default()
    draw = ImageDraw.Draw(bm)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = max(0, (width - tw) // 2 - bbox[0])
    ty = max(0, (height - th) // 2 - bbox[1])
    draw.text((tx, ty), text, font=font, fill=255)
    return bm


def bake_shop_occ(shop_prefix: str, corner_x: int, corner_y: int, front_segments, window_spans, door_span):
    """Bake 960x960 district occupancy maps (closed & open door) with all 3 SW shops' footprints."""
    occ_local_closed = Image.new("L", (W, H), 0)
    occ_local_open = Image.new("L", (W, H), 0)
    for opened, im in ((False, occ_local_closed), (True, occ_local_open)):
        d = ImageDraw.Draw(im)
        d.rectangle((2, 4, W - 3, H - 4), fill=64)  # Indoor space (0.25)
        # Side & back solid walls (1.0)
        d.rectangle((2, 4, 4, H - 4), fill=255)
        d.rectangle((W - 5, 4, W - 3, H - 4), fill=255)
        d.rectangle((2, H - 6, W - 3, H - 4), fill=255)
        for (fx0, fx1) in front_segments:
            d.rectangle((fx0, 4, fx1, 6), fill=255)
        for (wx0, wx1) in window_spans:
            d.rectangle((wx0, 4, wx1, 6), fill=135)  # Window light transmittance (0.53)
        d.rectangle((door_span[0], 4, door_span[1], 6), fill=135 if opened else 255)

    # Paste onto base district_occ (960x960 centered at (-480, -480))
    px_x = corner_x + 480
    px_y = corner_y + 480
    for suffix, loc in (("occ", occ_local_closed), ("occ_open", occ_local_open)):
        with Image.open(OUT / "district_occ.png") as orig:
            dist = orig.convert("L").resize((960, 960), Image.Resampling.NEAREST)
        dist.paste(loc, (px_x, px_y))
        dist.save(OUT / f"{shop_prefix}_{suffix}.png")


# =============================================================================
# 1. 永嘉大药房 (CORNER = (-310, 76), SIZE = (112, 86), Door at x=16..33)
# =============================================================================
def build_pharmacy():
    # Floor: authentic 1980s Shanghai dark-red & warm-grey terrazzo tiles
    floor = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(4, H - 4):
        for x in range(2, W - 2):
            tile = (x // 6 + y // 6) % 2
            rgb = (138, 126, 114) if tile else (118, 94, 86)
            g = (hash2(x, y) - 0.5) * 14
            if x % 6 == 0 or y % 6 == 0:
                g -= 16
            floor.putpixel((x, y), shade(rgb, g) + (255,))
    floor.save(OUT / "pharmacy_floor.png")
    print("Saved pharmacy_floor.png")

    sign_bm = render_cn_sign("永嘉大药房", 54, 10, font_size=9)
    walls = ((2, 4, 4, 82), (107, 4, 109, 82), (2, 80, 109, 82))

    def paint_shell(draw, z):
        # 1. Outer & inner walls (lower dark-green wainscoting z<=12, upper off-white plaster)
        for x0, y0, x1, y1 in walls:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    is_in = (x == 4 or x == 107 or y == 80)
                    if is_in:
                        base = (76, 104, 84) if z <= 12 else (196, 192, 178)
                    else:
                        base = (114, 112, 102) if z < 6 else (178, 172, 154)
                    draw.point((x, y), shade(base, (hash2(x // 2, z + y) - 0.5) * 16))

        # 2. North front facade (y=4..6): door opening at x=16..33 (z<25), wide dark-green framed window at x=38..103
        for x in range(2, W - 2):
            if 16 <= x <= 33 and z < DOOR_SLICES:
                continue
            n = (hash2(x, z) - 0.5) * 14
            if 38 <= x <= 103 and 6 <= z <= 23:
                if x in (38, 54, 70, 86, 103) or z in (6, 23):
                    col = shade((52, 86, 66), n)
                elif 12 <= z <= 15 and ((42 <= x <= 50) or (74 <= x <= 82)):
                    # Authentic 1980s red-paper window slogans ("中西成药")
                    col = (152, 52, 44, 175)
                elif (x + z * 2) % 23 < 2:
                    col = (158, 178, 170, 110)
                else:
                    col = (94, 134, 122, 72)
            else:
                col = shade((176, 168, 148) if z > 5 else (106, 106, 98), n)
            draw.line((x, 4, x, 6), fill=col)

        # 3. Signboard fascia ("永嘉大药房" gold lettering on deep burgundy-mahogany plaque, z=25..34)
        if 25 <= z <= 34:
            draw.rectangle((22, 1, 90, 3), fill=(68, 32, 28))
            if z in (25, 34):
                draw.rectangle((22, 1, 90, 1), fill=(142, 116, 68))
            bm_y = 34 - z
            if 0 <= bm_y < 10:
                for bx in range(54):
                    if sign_bm.getpixel((bx, bm_y)) > 105:
                        draw.point((82 - bx, 1), fill=(236, 210, 138))
        # Iconic Pharmacy Green Cross Lightbox protruding at west side (x=6..13, z=24..33)
        if 24 <= z <= 33:
            for x in range(6, 14):
                is_border = (x in (6, 13) or z in (24, 33))
                is_cross = (27 <= z <= 30 and 7 <= x <= 12) or (25 <= z <= 32 and 9 <= x <= 10)
                col = (58, 72, 64) if is_border else ((46, 142, 78) if is_cross else (226, 228, 220))
                draw.line((x, 0, x, 3), fill=col)
        # Small dark-green metal rain eave above door & window (z=24)
        if z == 24:
            draw.rectangle((4, 0, 107, 4), fill=(58, 86, 68))

        # 4. BAKED INTERIOR FURNITURE (3D-printed zero-clipping!)
        # 4a. South-wall Herb Baizi Cabinet (中药百子柜: x=38..98, y=71..79, z=0..28) -> also searchable container!
        if z <= 28:
            for y in range(71, 80):
                for x in range(38, 99):
                    if z in (0, 28) or x in (38, 98) or y == 79:
                        c = (68, 42, 28)
                    elif y == 71:
                        # Front face of Baizi Cabinet: matrix of small herb drawers + brass pulls + white paper labels!
                        if z < 8:
                            # Lower double storage doors
                            c = (62, 38, 24) if (x % 12 == 0 or z == 7) else (88, 56, 36)
                        else:
                            # Dense herb drawer grid (every 5px wide x 4px tall)
                            if (x - 38) % 5 == 0 or (z - 8) % 4 == 0:
                                c = (52, 32, 20)
                            elif (x - 38) % 5 == 2 and (z - 8) % 4 == 2:
                                c = (198, 168, 92)  # Tiny brass drawer pull!
                            elif (x - 38) % 5 in (1, 3) and (z - 8) % 4 == 1:
                                c = (212, 204, 184)  # Tiny white herb label!
                            else:
                                c = shade((104, 66, 42), (hash2(x, z) - 0.5) * 10)
                    else:
                        c = (86, 54, 34)
                    draw.point((x, y), c)

        # 4b. L-Shaped Wooden & Glass Pharmacy Counter (x=36..96, y=46..54, z=0..14) + side wing (x=36..44, y=54..66)
        if z <= 14:
            for y in range(46, 55):
                for x in range(36, 97):
                    if z <= 7:
                        c = (74, 48, 32) if (y in (46, 54) or x in (36, 96)) else (96, 64, 42)
                    elif z == 14:
                        # Glass counter top with subtle medicine boxes & vintage brass scale
                        if x in (36, 96) or y in (46, 54):
                            c = (76, 50, 34)
                        else:
                            c = (138, 168, 164, 150)
                    else:
                        if x in (36, 56, 76, 96) or (y in (46, 54) and z == 8):
                            c = (74, 48, 32)
                        elif y in (46, 54):
                            c = (132, 164, 160, 108)
                        else:
                            # Medicine boxes (red/white/blue) inside glass showcase!
                            if z in (9, 10, 11) and (x % 7 in (2, 3, 4)) and (48 <= y <= 52):
                                box_cols = ((176, 62, 54), (218, 214, 198), (74, 128, 156), (92, 146, 98))
                                c = box_cols[(x // 7) % 4]
                            else:
                                c = (0, 0, 0, 0)
                    if len(c) == 3 or c[3] > 0:
                        draw.point((x, y), c)
            # Side counter return (x=36..43, y=55..66)
            for y in range(55, 67):
                for x in range(36, 44):
                    c = (74, 48, 32) if (z in (0, 14) or x in (36, 43) or y == 66) else (96, 64, 42)
                    draw.point((x, y), c)
        # Vintage counter dial scale (x=46..51, y=48..52, z=15..19)
        if 15 <= z <= 19:
            for y in range(48, 53):
                for x in range(46, 52):
                    c = (212, 212, 204) if (z in (17, 18) and 47 <= x <= 50) else (86, 114, 98)
                    draw.point((x, y), c)

        # 4c. West-wall wooden waiting bench (x=7..14, y=38..68, z=0..11)
        if z <= 11:
            for y in range(38, 69):
                for x in range(7, 15):
                    if z <= 5:
                        if y in (39, 40, 66, 67) and x in (8, 13):
                            draw.point((x, y), (78, 52, 34))
                    elif z in (6, 7):
                        draw.point((x, y), (112, 76, 48) if (y % 2 == 0) else (98, 66, 42))
                    elif x in (7, 8):
                        draw.point((x, y), (94, 62, 38))

    make_atlas("pharmacy_shell", W, H, SHELL_SLICES, paint_shell)

    # Roof (5 slices parapet + tar deck)
    def paint_roof(draw, z):
        inset = 0 if z <= 1 else 1
        for y in range(inset, H - inset):
            for x in range(inset, W - inset):
                if z > 2 and not (x in (1, 2, W - 3, W - 2) or y in (1, 2, H - 3, H - 2)):
                    continue
                n = (hash2(x // 3, y // 5) - 0.5) * 14
                c = shade((126, 124, 114) if z > 2 else (94, 92, 86), n)
                draw.point((x, y), c)
    make_atlas("pharmacy_roof", W, H, 5, paint_roof)

    # Door (18x3 x 25 slices: dark-green wooden framed glass pharmacy door)
    def paint_door(draw, z):
        for y in range(3):
            for x in range(18):
                is_f = (x in (0, 1, 16, 17) or z in (0, 1, 23, 24) or z < 8)
                if is_f:
                    c = (52, 86, 66, 255)
                elif z in (10, 11) and x in (13, 14):
                    c = (196, 172, 98, 255)
                else:
                    c = (118, 154, 144, 86)
                draw.point((x, y), c)
    make_atlas("pharmacy_door", 18, 3, DOOR_SLICES, paint_door)

    # 1:1 Pixel-Exact Hover Proxy for the Herb Baizi Cabinet (x=38..98 -> 61px wide, y=71..79 -> 9px deep + 1px pad = 63x11, 29 slices)
    def paint_cabinet_hover(draw, z):
        draw.rectangle((1, 1, 61, 9), fill=(104, 66, 42, 255))
    make_atlas("pharmacy_cabinet_hover", 63, 11, 29, paint_cabinet_hover)

    bake_shop_occ("pharmacy", -310, 76, ((2, 15), (34, 109)), ((38, 103),), (16, 33))


# =============================================================================
# 2. 永嘉老面馆 (CORNER = (-196, 76), SIZE = (112, 86), Door at x=76..93)
# =============================================================================
def build_noodle_shop():
    # Floor: weathered dark-grey anti-slip ceramic square tiles
    floor = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(4, H - 4):
        for x in range(2, W - 2):
            rgb = (108, 106, 102) if ((x // 5 + y // 5) % 2 == 0) else (98, 96, 92)
            g = (hash2(x, y) - 0.5) * 14
            if x % 5 == 0 or y % 5 == 0:
                g -= 15
            floor.putpixel((x, y), shade(rgb, g) + (255,))
    floor.save(OUT / "noodle_floor.png")
    print("Saved noodle_floor.png")

    sign_bm = render_cn_sign("永嘉老面馆", 54, 10, font_size=9)
    walls = ((2, 4, 4, 82), (107, 4, 109, 82), (2, 80, 109, 82))

    def paint_shell(draw, z):
        # 1. Outer & inner walls (classic Shanghai noodle shop white square tile wainscoting z<=14!)
        for x0, y0, x1, y1 in walls:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    is_in = (x == 4 or x == 107 or y == 80)
                    if is_in:
                        if z <= 14:
                            grout = -18 if (z % 4 == 0 or (x + y) % 4 == 0) else 0
                            base = shade((204, 206, 198), grout)
                        else:
                            base = (188, 180, 162)
                    else:
                        base = (112, 108, 100) if z < 6 else (168, 162, 148)
                    draw.point((x, y), shade(base, (hash2(x // 2, z + y) - 0.5) * 15))

        # 2. North front facade (y=4..6): door at x=76..93 (z<25), wide storefront window at x=10..70
        for x in range(2, W - 2):
            if 76 <= x <= 93 and z < DOOR_SLICES:
                continue
            n = (hash2(x, z) - 0.5) * 14
            if 10 <= x <= 70 and 6 <= z <= 23:
                if x in (10, 25, 40, 55, 70) or z in (6, 23):
                    col = shade((68, 52, 40), n)
                elif 12 <= z <= 19 and x in (14, 15, 16, 29, 30, 31, 44, 45, 46):
                    # Red-paper vertical menu strips ("葱油拌面 / 辣肉面 / 大排面") pasted on window!
                    col = (168, 54, 42, 185)
                elif (x + z * 2) % 21 < 2:
                    col = (172, 178, 164, 106)
                else:
                    col = (114, 134, 126, 68)
            else:
                col = shade((166, 158, 142) if z > 5 else (104, 102, 96), n)
            draw.line((x, 4, x, 6), fill=col)

        # 3. Carved dark-wood gold signboard ("永嘉老面馆", z=25..34)
        if 25 <= z <= 34:
            draw.rectangle((16, 1, 86, 3), fill=(42, 34, 28))
            if z in (25, 34):
                draw.rectangle((16, 1, 86, 1), fill=(156, 126, 72))
            bm_y = 34 - z
            if 0 <= bm_y < 10:
                for bx in range(54):
                    if sign_bm.getpixel((bx, bm_y)) > 105:
                        draw.point((78 - bx, 1), fill=(238, 206, 128))
        # Red-cream striped short awning over window & door (z=22..24)
        if 22 <= z <= 24:
            y_out = 4 - (24 - z) * 2
            for x in range(8, 98):
                stripe = (154, 58, 48) if ((x // 5) % 2 == 0) else (216, 206, 186)
                draw.line((x, max(0, y_out - 1), x, min(4, y_out + 1)), fill=stripe)
        # Galvanized kitchen exhaust duct running up east exterior edge (x=99..104)
        for y in range(2, 5):
            for x in range(99, 105):
                draw.point((x, y), (138, 144, 148) if (z % 6 != 0) else (98, 102, 108))

        # 4. BAKED INTERIOR FURNITURE
        # 4a. Open Noodle Kitchen Stove Counter (明档面灶: x=68..105, y=54..78, z=0..15)
        if z <= 15:
            for y in range(54, 79):
                for x in range(68, 106):
                    if y < 62 or x < 76:
                        # White-tiled L-shaped noodle stove & topping display bar
                        if z == 15:
                            c = (156, 162, 166)  # Stainless steel worktop
                        elif z % 4 == 0 or (x + y) % 4 == 0:
                            c = (168, 170, 164)
                        else:
                            c = (206, 208, 200)
                        draw.point((x, y), c)
        # Twin large boiling noodle soup pots (z=16..20) + topping trays (浇头盆)
        if 16 <= z <= 20:
            for (px0, py0) in ((82, 57), (96, 57)):
                for y in range(py0 - 4, py0 + 5):
                    for x in range(px0 - 4, px0 + 5):
                        d2 = (x - px0) ** 2 + (y - py0) ** 2
                        if d2 <= 18:
                            c = (212, 196, 152) if (z == 20 and d2 <= 10) else (142, 148, 154)
                            draw.point((x, y), c)
        # Topping bowls on side pass-through bar (x=70..74, y=64..76, z=16..18)
        if 16 <= z <= 18:
            top_cols = ((146, 68, 42), (168, 86, 46), (118, 132, 66))
            for idx, ty0 in enumerate((65, 69, 73)):
                for y in range(ty0, ty0 + 3):
                    for x in range(70, 75):
                        c = top_cols[idx] if (z == 18 and 71 <= x <= 73) else (152, 156, 160)
                        draw.point((x, y), c)

        # 4b. Searchable Kitchen Supply Freezer/Cabinet (x=82..105, y=69..79, z=0..22) -> searchable container!
        if z <= 22:
            for y in range(69, 80):
                for x in range(82, 106):
                    if z in (0, 22) or x in (82, 105) or y in (69, 79):
                        c = (126, 132, 136)
                    else:
                        c = (176, 182, 184) if y == 69 else (158, 164, 168)
                    draw.point((x, y), c)

        # 4c. 3 Classic Old-Wood Square Dining Tables + Wooden Benches (left & center dining hall)
        tables = [(18, 28), (48, 28), (18, 60)]
        for (tx, ty) in tables:
            # Table (16x14, z=0..12)
            if z <= 12:
                for y in range(ty - 7, ty + 7):
                    for x in range(tx - 8, tx + 8):
                        if z <= 9:
                            if x in (tx - 7, tx + 6) and y in (ty - 6, ty + 5):
                                draw.point((x, y), (84, 54, 34))
                        else:
                            c = (118, 78, 48) if ((x + y) % 3 != 0) else (106, 70, 42)
                            draw.point((x, y), c)
            # Table condiments (red chili oil jar, soy sauce bottle, chopstick cup) at z=13..15
            if 13 <= z <= 15:
                draw.point((tx - 2, ty), (168, 52, 42))
                draw.point((tx + 2, ty - 1), (46, 36, 30))
                draw.point((tx, ty + 2), (206, 198, 182))
            # North & South wooden benches (z=0..7)
            if z <= 7:
                for by in (ty - 12, ty + 10):
                    for y in range(by, by + 3):
                        for x in range(tx - 6, tx + 6):
                            if z <= 5:
                                if x in (tx - 5, tx + 4) and y == by + 1:
                                    draw.point((x, y), (74, 48, 30))
                            else:
                                draw.point((x, y), (108, 72, 44))

        # 4d. Small wooden cashier desk by the entrance (x=54..66, y=12..20, z=0..13)
        if z <= 13:
            for y in range(12, 21):
                for x in range(54, 67):
                    c = (78, 52, 34) if (z in (0, 13) or x in (54, 66) or y in (12, 20)) else (102, 68, 44)
                    draw.point((x, y), c)

    make_atlas("noodle_shell", W, H, SHELL_SLICES, paint_shell)

    # Roof (5 slices parapet + tar deck + kitchen exhaust fan hood)
    def paint_roof(draw, z):
        inset = 0 if z <= 1 else 1
        for y in range(inset, H - inset):
            for x in range(inset, W - inset):
                if z > 2 and not (x in (1, 2, W - 3, W - 2) or y in (1, 2, H - 3, H - 2)):
                    continue
                n = (hash2(x // 3, y // 5) - 0.5) * 14
                c = shade((122, 118, 110) if z > 2 else (90, 88, 84), n)
                draw.point((x, y), c)
        # Galvanized exhaust hood over kitchen
        draw.rectangle((86, 56, 102, 70), fill=(134, 140, 144))
    make_atlas("noodle_roof", W, H, 5, paint_roof)

    # Door (18x3 x 25 slices: warm dark-wood framed glass noodle shop door)
    def paint_door(draw, z):
        for y in range(3):
            for x in range(18):
                is_f = (x in (0, 1, 16, 17) or z in (0, 1, 23, 24) or z < 8)
                if is_f:
                    c = (72, 52, 38, 255)
                elif z in (10, 11) and x in (3, 4):
                    c = (196, 172, 98, 255)
                else:
                    c = (128, 152, 144, 84)
                draw.point((x, y), c)
    make_atlas("noodle_door", 18, 3, DOOR_SLICES, paint_door)

    # 1:1 Pixel-Exact Hover Proxy for Kitchen Freezer/Cabinet (x=82..105 -> 24px wide, y=69..79 -> 11px deep + 1px pad = 26x13, 23 slices)
    def paint_freezer_hover(draw, z):
        draw.rectangle((1, 1, 24, 11), fill=(176, 182, 184, 255))
    make_atlas("noodle_freezer_hover", 26, 13, 23, paint_freezer_hover)

    bake_shop_occ("noodle", -196, 76, ((2, 75), (94, 109)), ((10, 70),), (76, 93))


if __name__ == "__main__":
    build_pharmacy()
    build_noodle_shop()
