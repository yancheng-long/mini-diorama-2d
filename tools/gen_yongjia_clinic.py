"""Generate B2-3: 1:1 Enterable 2-Story Landmark — 圣恩社区门诊部 (Sheng'en Community Clinic).

Real-world reference (Hard Rule 0 / Rule 15):
- Directly modeled on the left-side landmark in the user's Baidu Maps Yongjia Rd streetscape
  (圣恩门诊部, Xuhui District, Shanghai):
  - Exterior 1F (35 slices, 104x112, West-facing front facade at x=4..6 onto N-S Avenue):
    Warm beige rusticated stone facade, cantilevered metal-framed glass rain canopy, black
    wrought-iron barred clinic windows, vintage orange-red signboard ("圣恩门诊部") + white-red
    cross medical lightbox, recessed glass/iron double-framed clinic door.
  - Exterior 2F + Pitched Roof (56 slices = 32-slice 2F stucco + 24-slice terracotta roof, fades
    smoothly with roof_alpha when player enters 1F!):
    Off-white pebble-dash stucco 2F, tall dark-framed windows, outdoor AC unit, terracotta tile
    pitched roof with dormer.
  - Interior 1F (3D-printed into clinic_shell.png, zero clipping):
    Mint-white terrazzo clinic floor, pale hospital-green wainscoting, reception/triage counter,
    2 examination beds with sky-blue privacy curtains & steel IV stands, steel waiting chairs,
    and wall-mounted Red-Cross Emergency Medicine Cabinet (searchable container w/ 1:1 hover proxy!).
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from gen_yongjia_pavement import hash2

OUT = Path(__file__).resolve().parents[1] / "assets" / "sprites"
W, H = 104, 112   # 104u deep (X: 84..188), 112u frontage along N-S Ave (Y: -286..-174)
SHELL_SLICES = 35
UPPER_SLICES = 54  # 32-slice 2F stucco + 22-slice terracotta roof
DOOR_SLICES = 25
CORNER_X, CORNER_Y = 84, -286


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


def build_clinic():
    # 1. Clean pale-mint & white hospital terrazzo floor
    floor = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for y in range(2, H - 2):
        for x in range(4, W - 2):
            tile = (x // 6 + y // 6) % 2
            rgb = (182, 192, 186) if tile else (164, 178, 172)
            g = (hash2(x, y) - 0.5) * 10
            if x % 6 == 0 or y % 6 == 0:
                g -= 12
            floor.putpixel((x, y), shade(rgb, g) + (255,))
    floor.save(OUT / "clinic_floor.png")
    print("Saved clinic_floor.png")

    sign_bm = render_cn_sign("圣恩门诊部", 54, 10, font_size=9)
    # Walls: North (y=2..4), South (y=107..109), East back (x=99..101); West front is x=4..6 (door at y=46..63)
    walls = ((4, 2, 101, 4), (4, 107, 101, 109), (99, 2, 101, 109))

    def paint_shell(draw, z):
        # 1. Outer & inner walls (hospital pale-green wainscoting z<=13, crisp white plaster above)
        for x0, y0, x1, y1 in walls:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    is_in = (y == 4 or y == 107 or x == 99)
                    if is_in:
                        base = (128, 162, 146) if z <= 13 else (210, 212, 206)
                    else:
                        joint = -14 if (z % 6 == 0) else 0
                        base = shade((168, 152, 128) if z >= 5 else (112, 110, 104), joint)
                    draw.point((x, y), shade(base, (hash2(x // 2, z + y) - 0.5) * 14))

        # 2. West Front Facade (x=4..6): door opening y=46..63 (z<25), barred clinic windows y=12..40 & y=69..98
        for y in range(2, H - 2):
            if 46 <= y <= 63 and z < DOOR_SLICES:
                continue
            n = (hash2(y, z) - 0.5) * 12
            in_win = (12 <= y <= 40 or 69 <= y <= 98) and (7 <= z <= 22)
            if in_win:
                is_bar = (y in (12, 40, 69, 98) or z in (7, 22) or y % 5 == 0 or z == 14)
                if is_bar:
                    col = shade((44, 48, 52), n)
                elif (y + z * 2) % 21 < 2:
                    col = (168, 194, 198, 110)
                else:
                    col = (112, 154, 162, 74)
            else:
                joint = -14 if (z % 6 == 0) else 0
                col = shade((170, 154, 130) if z >= 5 else (110, 108, 102), n + joint)
            draw.line((4, y, 6, y), fill=col)

        # 3. Vintage Orange-Red Clinic Signboard ("圣恩门诊部") on West front (x=1..3, y=24..88, z=25..34)
        if 25 <= z <= 34:
            draw.rectangle((1, 24, 3, 88), fill=(166, 72, 48))
            if z in (25, 34):
                draw.rectangle((1, 24, 1, 88), fill=(116, 46, 32))
            bm_y = 34 - z
            if 0 <= bm_y < 10:
                for bx in range(54):
                    if sign_bm.getpixel((bx, bm_y)) > 105:
                        draw.point((1, 29 + bx), fill=(242, 236, 218))
        # Iconic Medical Red-Cross Lightbox protruding on West-South edge (x=0..3, y=92..99, z=24..33)
        if 24 <= z <= 33:
            for y in range(92, 100):
                is_b = (y in (92, 99) or z in (24, 33))
                is_x = (27 <= z <= 30 and 93 <= y <= 98) or (25 <= z <= 32 and 95 <= y <= 96)
                c = (72, 76, 80) if is_b else ((188, 44, 40) if is_x else (234, 236, 232))
                draw.line((0, y, 3, y), fill=c)
        # Cantilevered Glass & Steel Rain Canopy above Clinic Entrance (x=0..4, y=38..72, z=23..24)
        if z in (23, 24):
            for y in range(38, 73):
                for x in range(0, 4):
                    is_beam = (y in (38, 55, 72) or x == 0)
                    draw.point((x, y), (74, 80, 86, 255) if is_beam else (136, 168, 178, 165))

        # 4. BAKED 1F CLINIC INTERIOR FURNITURE (3D-printed zero clipping!)
        # 4a. Reception & Triage Desk (挂号分诊台: x=26..36, y=16..42, z=0..15) + glass partition (z=16..23)
        if z <= 15:
            for y in range(16, 43):
                for x in range(26, 37):
                    c = (188, 194, 190) if (z == 15) else ((122, 148, 138) if (x in (26, 36) or y in (16, 42)) else (164, 176, 170))
                    draw.point((x, y), c)
        elif 16 <= z <= 23:
            for y in range(18, 41):
                c = (152, 184, 190, 110) if (y not in (18, 40) and z != 23) else (84, 96, 98, 255)
                draw.point((26, y), c)

        # 4b. Waiting Room Steel Row-Chairs along South wall (x=22..54, y=97..104, z=0..11)
        if z <= 11:
            for y in range(97, 105):
                for x in range(22, 55):
                    if z <= 5:
                        if x in (24, 38, 52) and y in (98, 103):
                            draw.point((x, y), (92, 98, 104))
                    elif z in (6, 7):
                        c = (68, 108, 134) if (x % 8 != 0) else (104, 110, 116)
                        draw.point((x, y), c)
                    elif y in (103, 104):
                        c = (64, 102, 128) if (x % 8 != 0) else (104, 110, 116)
                        draw.point((x, y), c)

        # 4c. 2 Examination / Infusion Beds in East clinic bay (x=66..93, y=14..28 & y=44..58, z=0..12)
        for by0 in (14, 44):
            if z <= 12:
                for y in range(by0, by0 + 15):
                    for x in range(66, 94):
                        if z <= 6:
                            if x in (67, 92) and y in (by0 + 1, by0 + 13):
                                draw.point((x, y), (146, 152, 158))
                        elif z <= 9:
                            draw.point((x, y), (218, 222, 218) if (x < 84) else (196, 206, 212))
                        elif x >= 85 and (by0 + 2 <= y <= by0 + 12):
                            # White hospital pillow
                            draw.point((x, y), (232, 234, 232))
                        elif x in (66, 93) and z <= 12:
                            draw.point((x, y), (146, 152, 158))
            # Tall Stainless Steel IV Drip Stand beside each bed (z=0..25)
            if z <= 25:
                draw.point((64, by0 + 2), (168, 174, 180))
                if z in (22, 23):
                    draw.point((64, by0 + 3), (186, 214, 222))  # Saline bottle!
        # Pale-blue privacy curtain divider between the 2 beds (x=64..96, y=35, z=6..24)
        if 6 <= z <= 24:
            for x in range(64, 97):
                c = (132, 176, 198, 220) if (x % 3 != 0) else (112, 156, 178, 220)
                draw.point((x, 35), c)

        # 4d. Wall-mounted White-Enamel Red-Cross Emergency Medicine Cabinet (x=86..98, y=72..100, z=0..26) -> Searchable!
        if z <= 26:
            for y in range(72, 101):
                for x in range(86, 99):
                    if z in (0, 26) or y in (72, 100) or x == 98:
                        c = (156, 164, 166)
                    elif x == 86:
                        # Front doors with red medical cross emblem + glass upper shelf!
                        is_cross = (16 <= z <= 21 and 84 <= y <= 88 and (z in (18, 19) or y in (85, 86)))
                        if is_cross:
                            c = (188, 46, 42)
                        elif 14 <= z <= 24 and (75 <= y <= 97) and y != 86:
                            c = (164, 196, 202)
                        elif y == 86 or z == 12:
                            c = (118, 126, 130)
                        else:
                            c = (212, 218, 216)
                    else:
                        c = (196, 204, 202)
                    draw.point((x, y), c)

    make_atlas("clinic_shell", W, H, SHELL_SLICES, paint_shell)

    # 2. 2F Stucco Upper Story (32 slices) + Terracotta Pitched Roof (22 slices) = 54 slices total!
    # Smoothly fades out together when player enters 1F clinic!
    def paint_upper(draw, z):
        if z < 32:
            # 2F Off-white Yongjia Rd stucco with dark-framed tall windows & AC unit
            for y in range(2, H - 2):
                for x in range(4, W - 2):
                    on_edge = (x <= 7 or x >= W - 5 or y <= 5 or y >= H - 5)
                    if not on_edge:
                        if z in (0, 1, 31):
                            draw.point((x, y), (46, 48, 50))
                        continue
                    n = (hash2(x, y + z * 3) - 0.5) * 14
                    c = shade((146, 142, 132) if z in (0, 1, 30, 31) else (196, 192, 180), n)
                    draw.point((x, y), c)
            # West-facing 2F tall casement windows (3 bays)
            if 6 <= z <= 25:
                for (wy0, wy1) in ((14, 32), (47, 65), (80, 98)):
                    for y in range(wy0, wy1 + 1):
                        if z == 6:
                            draw.line((3, y, 5, y), fill=(144, 140, 130))
                        elif y in (wy0, wy1, (wy0 + wy1) // 2) or z in (7, 16, 25):
                            draw.line((4, y, 5, y), fill=(48, 46, 44))
                        else:
                            draw.line((4, y, 5, y), fill=(28, 38, 46))
            # Side AC unit on West 2F wall
            if 4 <= z <= 11:
                draw.rectangle((1, 36, 3, 43), fill=(192, 190, 182))
        else:
            # Steep terracotta pitched roof along N-S ridge (x ridge at W//2)
            rs = z - 32
            inset = int(round(rs * 2.1))
            rx0 = min(W // 2 - 1, 2 + inset)
            rx1 = max(W // 2, W - 2 - inset)
            for y in range(1, H - 1):
                for x in range(rx0, rx1 + 1):
                    n = (hash2(x, y + z) - 0.5) * 14
                    if rs == 0 and (x in (rx0, rx1) or y in (1, H - 2)):
                        c = (68, 68, 70)
                    else:
                        rib = 10 if (y % 3 == 0) else -8
                        c = shade((130, 62, 48), n + rib)
                    draw.point((x, y), c)
    make_atlas("clinic_roof", W, H, UPPER_SLICES, paint_upper)

    # 3. West-facing Clinic Door (3x18 x 25 slices: vertical dark-iron & glass door!)
    def paint_door(draw, z):
        for y in range(18):
            for x in range(3):
                is_f = (y in (0, 1, 16, 17) or z in (0, 1, 23, 24) or z < 8)
                if is_f:
                    c = (56, 76, 72, 255)
                elif z in (10, 11) and y in (13, 14):
                    c = (198, 176, 102, 255)
                else:
                    c = (132, 172, 176, 86)
                draw.point((x, y), c)
    make_atlas("clinic_door", 3, 18, DOOR_SLICES, paint_door)

    # 4. 1:1 Pixel-Exact Hover Proxy for Red-Cross Medicine Cabinet (x=86..98 -> 13px, y=72..100 -> 29px + 1px pad = 15x31, 27 slices)
    def paint_cabinet_hover(draw, z):
        draw.rectangle((1, 1, 13, 29), fill=(212, 218, 216, 255))
    make_atlas("clinic_cabinet_hover", 15, 31, 27, paint_cabinet_hover)

    # 5. Occupancy maps (closed & open door)
    for opened, suffix in ((False, "occ"), (True, "occ_open")):
        loc = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(loc)
        d.rectangle((4, 2, 101, 109), fill=64)
        d.rectangle((4, 2, 101, 4), fill=255)
        d.rectangle((4, 107, 101, 109), fill=255)
        d.rectangle((99, 2, 101, 109), fill=255)
        d.rectangle((4, 2, 6, 45), fill=255)
        d.rectangle((4, 64, 6, 109), fill=255)
        d.rectangle((4, 12, 6, 40), fill=135)
        d.rectangle((4, 69, 6, 98), fill=135)
        d.rectangle((4, 46, 6, 63), fill=135 if opened else 255)
        with Image.open(OUT / "district_occ.png") as orig:
            dist = orig.convert("L").resize((960, 960), Image.Resampling.NEAREST)
        dist.paste(loc, (CORNER_X + 480, CORNER_Y + 480))
        dist.save(OUT / f"clinic_{suffix}.png")


if __name__ == "__main__":
    build_clinic()
