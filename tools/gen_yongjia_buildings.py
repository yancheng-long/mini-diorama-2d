"""Generate B2-1 (v2): True 1:1 Modular Yongjia Rd Rowhouse & Street-Canyon Cluster Assets.

Strictly calibrated to real Shanghai Yongjia Rd / 1980s lane-house surveying & game scale (1m ~= 12u):
- Player: 24 slices (1.75m) | BarberShop: 35 slices | 5F Apartment: 32 slices/floor
- 1F Commercial / Lobby: 36 slices (~3.1m)
- 2F-4F Residential Standard Floor: 32 slices/floor (~2.75m) -> stackable for 2F/3F/4F variation!
- Roof Modules: 18-28 slices (terracotta pitched roof + dormers + chimneys OR flat roof + water tank/solar)
- Footprint: 112-120u wide (9.5-10m) x 96-104u deep (8-8.7m) -> wall-to-wall street-canyon cluster!

All front street-facing facades are on the +Y (south) edge (rot=0 faces South, rot=PI faces North).
"""
import os
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "sprites"


def clamp8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade(c: tuple[int, int, int, int], mul: float = 1.0, d: int = 0) -> tuple[int, int, int, int]:
    return (clamp8(c[0] * mul + d), clamp8(c[1] * mul + d), clamp8(c[2] * mul + d), c[3])


def make_strip(w: int, h: int, slices: int, rows: int = 1) -> Image.Image:
    return Image.new("RGBA", (w * slices, h * rows), (0, 0, 0, 0))


def put_px(px, w: int, h: int, s: int, x: int, y: int, col, row: int = 0):
    if 0 <= x < w and 0 <= y < h:
        px[s * w + x, row * h + y] = col


def fill_rect(px, w: int, h: int, s: int, x0: int, y0: int, x1: int, y1: int, col, row: int = 0):
    ox, oy = s * w, row * h
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(max(0, x0), min(w, x1 + 1)):
            px[ox + x, oy + y] = col


def nhash(x: int, y: int, z: int, seed: int = 0) -> int:
    n = (x * 374761393 + y * 668265263 + z * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFF


def render_cn_bitmap(text: str, width: int, height: int, font_size: int = 9) -> Image.Image:
    """Render crisp pixelized Chinese text bitmap for authentic street signboards (msyh.ttc)."""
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


def draw_downspout(px, W, H, s, dx, dy):
    """Vertical grey PVC / cast-iron rainwater pipe with dark bracket collars every 9 slices."""
    col = (72, 76, 80, 255) if (s % 9 == 0) else (112, 118, 124, 255)
    put_px(px, W, H, s, dx, dy, col)
    put_px(px, W, H, s, dx + 1, dy, shade(col, 0.86))


def draw_ac_unit(px, W, H, s, z0, x0, wall_y):
    """Realistic steel-bracketed outdoor AC unit protruding +5px from wall_y."""
    lz = s - z0
    if lz == 0:
        # Steel L-brackets
        for bx in (x0 + 1, x0 + 7):
            for by in range(wall_y + 1, wall_y + 5):
                put_px(px, W, H, s, bx, by, (66, 68, 72, 255))
    elif 1 <= lz <= 8:
        for y in range(wall_y + 1, wall_y + 6):
            for x in range(x0, x0 + 9):
                is_fan = (y == wall_y + 5 and 2 <= lz <= 7 and x0 + 1 <= x <= x0 + 6)
                is_grill = (is_fan and (lz % 2 == 0))
                if is_fan:
                    c = (56, 58, 62, 255) if is_grill else (32, 34, 38, 255)
                elif x == x0 + 8:
                    c = (156, 154, 146, 255)
                else:
                    c = shade((196, 192, 182, 255), 0.92 + 0.10 * (lz / 8.0))
                put_px(px, W, H, s, x, y, c)


def draw_recessed_window(px, W, H, s, lz, z0, z1, wx0, wx1, wy, facing_south=True,
                         frame_col=(48, 42, 36, 255), sill_col=(142, 136, 126, 255),
                         curtain_col=(118, 112, 98, 255), has_shutters=False):
    """Recessed 2px tall Shanghai steel/wood casement window with sill, interior curtain depth & optional shutters."""
    if not (z0 <= lz <= z1):
        return
    in_dir = -1 if facing_south else 1
    out_dir = 1 if facing_south else -1
    if lz == z0:
        # Protruding molded stone sill
        for x in range(wx0 - 1, wx1 + 2):
            put_px(px, W, H, s, x, wy, sill_col)
            put_px(px, W, H, s, x, wy + out_dir, shade(sill_col, 0.92))
        return
    # Optional green-grey wooden louvered shutters flanking window
    if has_shutters and z0 + 1 <= lz <= z1:
        sh_c = (78, 94, 82, 255) if (lz % 2 == 0) else (62, 76, 66, 255)
        for sx in (wx0 - 3, wx0 - 2, wx1 + 2, wx1 + 3):
            put_px(px, W, H, s, sx, wy + out_dir, sh_c)
    mid_x = (wx0 + wx1) // 2
    mid_z = (z0 + z1) // 2 + 2
    for x in range(wx0, wx1 + 1):
        # Clear outer wall pixel to create real 2px recess shadow!
        put_px(px, W, H, s, x, wy, (0, 0, 0, 0))
        is_frame = (x in (wx0, wx1, mid_x) or lz in (z0 + 1, mid_z, z1))
        if is_frame:
            put_px(px, W, H, s, x, wy + in_dir, frame_col)
            put_px(px, W, H, s, x, wy + in_dir * 2, shade(frame_col, 0.78))
        else:
            # Subtle interior curtain on left/right edges + dim deep glass in center
            is_curtain = (x <= wx0 + 2 or x >= wx1 - 2) and (lz > z0 + 3)
            if is_curtain:
                put_px(px, W, H, s, x, wy + in_dir, shade(curtain_col, 0.72))
            else:
                g = (32, 46, 56, 255) if ((x + lz) % 9 == 0) else (22, 32, 40, 255)
                put_px(px, W, H, s, x, wy + in_dir, g)
            put_px(px, W, H, s, x, wy + in_dir * 2, (16, 18, 22, 255))


# =============================================================================
# FAMILY A: 永嘉路拉毛粉墙底商老洋房 (116 x 96, 1F=36, MID=32, ROOF=26)
# =============================================================================
def gen_shop_1f():
    W, H, S = 116, 96, 36
    img = make_strip(W, H, S)
    px = img.load()

    stone = (168, 152, 128, 255)
    stone_dk = (134, 120, 100, 255)
    plinth = (96, 94, 90, 255)
    iron_dk = (36, 38, 42, 255)
    iron_hi = (68, 72, 78, 255)
    shutter_a = (128, 132, 136, 255)
    shutter_b = (98, 102, 108, 255)
    sign_bg = (138, 46, 38, 255)
    sign_trim = (76, 30, 26, 255)
    sign_txt = (232, 212, 158, 255)
    awn_a = (56, 94, 114, 255)     # Classic muted Shanghai blue-white striped canvas awning
    awn_b = (206, 202, 188, 255)
    glass = (34, 52, 60, 255)

    sign_bm = render_cn_bitmap("永嘉烟杂", 46, 9, font_size=9)
    x0, x1 = 2, 113
    y0, y1 = 4, 83  # Leaves y=84..95 for protruding striped awning (9px) + signboard!

    for s in range(S):
        zm = 0.86 + 0.16 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 1, 34, 35):
                        put_px(px, W, H, s, x, y, (42, 42, 44, 255))
                    continue
                nh = nhash(x, y, s, 101)
                d = (nh % 11) - 5
                if s < 5:
                    col = shade(plinth, zm, d)
                elif s >= 34:
                    col = shade((138, 132, 122, 255), zm * 1.04, d // 2)
                else:
                    joint = (s % 6 == 0) or ((x + y + (s // 6) * 5) % 12 == 0)
                    col = shade(stone_dk if joint else stone, zm, d)
                put_px(px, W, H, s, x, y, col)

        # Left 1F wrought-iron barred shop window (x=10..38, z=7..24) with dim interior shelves
        if 7 <= s <= 24:
            for x in range(10, 39):
                put_px(px, W, H, s, x, y1, (0, 0, 0, 0))
                is_bar = (x in (10, 38) or s in (7, 24) or (x - 10) % 4 == 0 or s == 15)
                if is_bar:
                    put_px(px, W, H, s, x, y1 - 1, iron_dk)
                else:
                    shelf_hit = (s in (11, 18) and (x % 3 != 0))
                    put_px(px, W, H, s, x, y1 - 1, (72, 62, 50, 255) if shelf_hit else glass)
                put_px(px, W, H, s, x, y1 - 2, (20, 22, 26, 255))
            if s == 7:
                for x in range(9, 40):
                    put_px(px, W, H, s, x, y1 + 1, (128, 122, 112, 255))

        # Center 1F recessed locked iron security door (x=46..67, z=0..25)
        if s <= 25:
            for x in range(46, 68):
                put_px(px, W, H, s, x, y1, (0, 0, 0, 0))
                put_px(px, W, H, s, x, y1 - 1, (22, 22, 26, 255))
                is_f = (x in (46, 47, 56, 57, 66, 67) or s in (0, 1, 24, 25) or s == 13)
                is_gr = (14 <= s <= 23 and (x % 3 == 0 or s == 18))
                c = iron_hi if is_f else (iron_dk if is_gr else ((34, 38, 44, 255) if s < 13 else glass))
                if s in (11, 12) and x in (55, 58):
                    c = (182, 152, 84, 255)
                put_px(px, W, H, s, x, y1 - 2, c)

        # Right 1F closed corrugated steel roller shutter (x=76..106, z=0..24) + shutter box (z=25..28)
        if s <= 24:
            for x in range(76, 107):
                put_px(px, W, H, s, x, y1, (0, 0, 0, 0))
                if x in (76, 106) or s in (0, 24):
                    put_px(px, W, H, s, x, y1 - 1, iron_dk)
                else:
                    sc = shutter_a if (s % 2 == 0) else shutter_b
                    rust = -14 if (s < 6 and nhash(x, s, 0, 3) % 4 == 0) else 0
                    put_px(px, W, H, s, x, y1 - 1, shade(sc, zm, rust))
        elif 25 <= s <= 28:
            for x in range(75, 108):
                put_px(px, W, H, s, x, y1 + 1, shade(shutter_b, zm))

        # Authentic Chinese signboard fascia ("永嘉烟杂") at z=27..35, x=24..88
        if 27 <= s <= 35:
            for x in range(24, 89):
                c = sign_trim if (s in (27, 35) or x in (24, 88)) else sign_bg
                put_px(px, W, H, s, x, y1 + 1, c)
                put_px(px, W, H, s, x, y1 + 2, shade(c, 0.96))
            # Map Chinese bitmap (top-down row 0 -> s=35, row 8 -> s=27)
            bm_y = 35 - s
            if 0 <= bm_y < 9:
                for bx in range(46):
                    if sign_bm.getpixel((bx, bm_y)) > 100:
                        put_px(px, W, H, s, 33 + bx, y1 + 2, sign_txt)

        # Protruding sloped blue-white striped retractable canvas awning (x=8..70, z=19..25, sits cleanly below signboard!)
        if 19 <= s <= 25:
            # Slopes outward as s drops from 25 (y1+1) down to 20 (y1+9); s=19 is scalloped valance!
            if s == 19:
                for x in range(8, 71):
                    if (x // 2) % 2 == 0:
                        stripe = awn_a if ((x // 5) % 2 == 0) else awn_b
                        put_px(px, W, H, s, x, y1 + 9, shade(stripe, 0.85))
            else:
                t = (25 - s) / 5.0
                y_start = y1 + 1 + int(round(t * 6.0))
                y_end = min(y1 + 9, y_start + 3)
                for y in range(y_start, y_end + 1):
                    for x in range(8, 71):
                        stripe = awn_a if ((x // 5) % 2 == 0) else awn_b
                        put_px(px, W, H, s, x, y, shade(stripe, 0.88 + 0.14 * (1.0 - t)))

        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_shop_1f.png")
    print(f"Saved bldg_yj_shop_1f.png: {img.size}")


def gen_shop_mid():
    W, H, S = 116, 96, 32
    img = make_strip(W, H, S)
    px = img.load()

    stucco_a = (198, 192, 180, 255)
    stucco_b = (182, 176, 164, 255)
    trim = (144, 138, 128, 255)
    iron = (42, 44, 48, 255)
    x0, x1 = 2, 113
    y0, y1 = 4, 83

    for s in range(S):
        zm = 0.88 + 0.14 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 31):
                        put_px(px, W, H, s, x, y, (44, 44, 46, 255))
                    continue
                nh = nhash(x, y, s, 111)
                d = (nh % 13) - 6
                if s in (0, 1, 30, 31):
                    col = shade(trim, zm, d // 2)
                else:
                    base = stucco_a if (nh & 1) else stucco_b
                    # Authentic vertical rain staining beneath sill/eave
                    stain = -14 if ((s > 25 or s < 6) and (nhash(x, 0, 0, 7) % 6 == 0)) else 0
                    col = shade(base, zm, d + stain)
                put_px(px, W, H, s, x, y, col)

        # 3 Tall narrow recessed Shanghai windows on Front (+Y) & Back (-Y)
        for (wx0, wx1) in [(14, 29), (50, 65), (86, 101)]:
            draw_recessed_window(px, W, H, s, s, 6, 26, wx0, wx1, y1, facing_south=True)
            draw_recessed_window(px, W, H, s, s, 6, 26, wx0, wx1, y0, facing_south=False)

        # Left window: protruding 3px black iron anti-theft security cage (防盗窗铁笼) + flowerpots!
        if 6 <= s <= 26:
            for x in range(13, 31):
                for y in range(y1 + 1, y1 + 4):
                    is_edge = (s in (6, 26) or x in (13, 30) or (y == y1 + 3 and ((x - 13) % 3 == 0 or s in (13, 20))))
                    if is_edge:
                        put_px(px, W, H, s, x, y, iron)
            if 7 <= s <= 10:
                for fx in (16, 24):
                    put_px(px, W, H, s, fx, y1 + 2, (148, 78, 56, 255) if s <= 8 else (68, 102, 62, 255))
                    put_px(px, W, H, s, fx + 1, y1 + 2, (148, 78, 56, 255) if s <= 8 else (58, 92, 54, 255))

        # Center window: French wrought-iron Juliet balcony (法式铁艺小阳台, protrudes 5px)
        if 4 <= s <= 15:
            for x in range(47, 69):
                if s in (4, 5):
                    for y in range(y1 + 1, y1 + 6):
                        put_px(px, W, H, s, x, y, shade(trim, 0.92))
                else:
                    if x in (47, 68) or s == 15:
                        for y in range(y1 + 1, y1 + 6):
                            if y == y1 + 5 or x in (47, 68):
                                put_px(px, W, H, s, x, y, iron)
                    elif (x - 47) % 3 == 0:
                        put_px(px, W, H, s, x, y1 + 5, iron)

        # Right side: outdoor AC unit + bamboo laundry pole with hanging cloth
        draw_ac_unit(px, W, H, s, 4, 73, y1)
        if s == 14:
            for x in range(84, 104):
                put_px(px, W, H, s, x, y1 + 4, (136, 118, 82, 255))
        if 8 <= s <= 13:
            for x in range(88, 95):
                put_px(px, W, H, s, x, y1 + 4, (152, 162, 172, 255))
            for x in range(97, 102):
                put_px(px, W, H, s, x, y1 + 4, (168, 134, 118, 255))

        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_shop_mid.png")
    print(f"Saved bldg_yj_shop_mid.png: {img.size}")


def gen_shop_roof():
    W, H, S = 116, 96, 26
    img = make_strip(W, H, S)
    px = img.load()

    tile_a = (132, 62, 48, 255)
    tile_b = (104, 48, 38, 255)
    ridge = (118, 58, 46, 255)
    gutter = (68, 68, 70, 255)
    stucco = (188, 182, 170, 255)
    x0, x1 = 0, 115
    y0, y1 = 2, 85
    cy = (y0 + y1) // 2

    for s in range(S):
        zm = 0.88 + 0.16 * (s / float(S - 1))
        inset = int(round(s * 1.62))
        ry0 = min(cy - 1, y0 + inset)
        ry1 = max(cy, y1 - inset)
        for y in range(ry0, ry1 + 1):
            for x in range(x0, x1 + 1):
                nh = nhash(x, y, s, 121)
                if s == 0 and (y in (ry0, ry1) or x in (x0, x1)):
                    col = gutter
                elif ry1 - ry0 <= 2:
                    col = shade(ridge, zm, (nh % 7) - 3)
                else:
                    rib = 1.07 if (x % 3 == 0) else 0.93
                    row_sh = 0.95 if (s % 2 == 0) else 1.04
                    col = shade(tile_a if (nh % 4 != 0) else tile_b, zm * rib * row_sh, (nh % 9) - 4)
                put_px(px, W, H, s, x, y, col)

        # Two authentic Shanghai gable dormers (老虎窗) on front slope
        if 2 <= s <= 17:
            for (dx0, dx1) in [(22, 40), (76, 94)]:
                dy1 = y1 - 3
                dy0 = max(ry0, dy1 - 15)
                if s <= 12:
                    for y in range(dy0, dy1 + 1):
                        for x in range(dx0, dx1 + 1):
                            if x in (dx0, dx0 + 1, dx1 - 1, dx1) or y == dy1:
                                put_px(px, W, H, s, x, y, shade(stucco, zm))
                    if 3 <= s <= 10:
                        for x in range(dx0 + 3, dx1 - 2):
                            c = (46, 42, 38, 255) if (x in (dx0 + 3, dx1 - 3, (dx0 + dx1) // 2) or s in (3, 10)) else (26, 36, 44, 255)
                            put_px(px, W, H, s, x, dy1, c)
                else:
                    di = s - 12
                    for y in range(dy0, dy1 + 2):
                        for x in range(dx0 - 1 + di, dx1 + 2 - di):
                            put_px(px, W, H, s, x, y, shade(tile_a, zm))

        # Red-brick chimney on north slope
        if s <= 22:
            for y in range(20, 28):
                for x in range(52, 62):
                    if s >= 20 or x in (52, 61) or y in (20, 27):
                        c = (44, 42, 42, 255) if (s == 22 and 54 <= x <= 59 and 22 <= y <= 25) else shade((114, 58, 46, 255), zm)
                        put_px(px, W, H, s, x, y, c)

    img.save(OUT_DIR / "bldg_yj_shop_roof_gable.png")
    print(f"Saved bldg_yj_shop_roof_gable.png: {img.size}")


# =============================================================================
# FAMILY B: 永嘉路红砖门套花园洋房 (112 x 100, 1F=36, MID=32, ROOF=28)
# =============================================================================
def gen_villa_1f():
    W, H, S = 112, 100, 36
    img = make_strip(W, H, S)
    px = img.load()

    stucco = (180, 170, 152, 255)
    stucco_w = (168, 158, 140, 255)
    brick_a = (138, 70, 54, 255)
    brick_b = (102, 52, 40, 255)
    plinth = (108, 104, 98, 255)
    iron_dk = (36, 38, 42, 255)
    iron_hi = (70, 74, 80, 255)
    sconce = (196, 148, 82, 255)
    plaque_bg = (42, 74, 118, 255)
    plaque_txt = (232, 236, 240, 255)

    x0, x1 = 3, 108
    y0, y1 = 4, 86  # Leaves y=87..99 for front brick arch + low courtyard iron fence!

    for s in range(S):
        zm = 0.86 + 0.16 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 1, 34, 35):
                        put_px(px, W, H, s, x, y, (42, 40, 38, 255))
                    continue
                nh = nhash(x, y, s, 201)
                d = (nh % 11) - 5
                if s < 6:
                    col = shade(plinth, zm, d)
                elif s >= 34:
                    col = shade((142, 134, 122, 255), zm * 1.04, d // 2)
                else:
                    # Red-brick quoins at all 4 corners (alternating long/short courses!)
                    quoin_len = 8 if ((s // 4) % 2 == 0) else 5
                    is_quoin = ((x < x0 + quoin_len or x > x1 - quoin_len) and (y < y0 + quoin_len or y > y1 - quoin_len))
                    if is_quoin:
                        col = shade(brick_a if ((s // 2 + x // 3) % 2 == 0) else brick_b, zm, d)
                    else:
                        col = shade(stucco if (nh & 1) else stucco_w, zm, d)
                put_px(px, W, H, s, x, y, col)

        # Red-brick semi-circular arched entrance surround (x=38..73, z=0..30) + locked iron double gate
        if s <= 30:
            for x in range(38, 74):
                dx = abs(x - 55.5)
                in_arch = (s <= 21) or (dx * dx + (s - 21) * (s - 21) <= 12.5 * 12.5)
                is_brick_ring = (x <= 42 or x >= 69 or s >= 27 or not in_arch)
                if is_brick_ring:
                    bc = brick_a if ((s // 2 + x // 3) % 2 == 0) else brick_b
                    put_px(px, W, H, s, x, y1, shade(bc, zm))
                    put_px(px, W, H, s, x, y1 + 1, shade(bc, zm * 0.96))
                    put_px(px, W, H, s, x, y1 + 2, shade(bc, zm * 0.92))
                else:
                    put_px(px, W, H, s, x, y1, (0, 0, 0, 0))
                    put_px(px, W, H, s, x, y1 - 1, (20, 20, 24, 255))
                    is_f = (x in (43, 44, 55, 56, 67, 68) or s in (0, 1, 13, 21))
                    is_bar = (s > 13 and x % 3 == 0)
                    c = iron_hi if is_f else (iron_dk if is_bar else ((30, 32, 36, 255) if s < 13 else (28, 38, 46, 255)))
                    if s in (11, 12) and x in (54, 57):
                        c = (188, 156, 86, 255)
                    put_px(px, W, H, s, x, y1 - 2, c)
            # Heritage warm wall sconces on brick piers
            if s in (18, 19, 20):
                for sx in (40, 71):
                    put_px(px, W, H, s, sx, y1 + 3, sconce if s == 19 else iron_dk)
            # Authentic Shanghai blue-white lane plaque ("718弄") on right brick pier
            if 13 <= s <= 16:
                for x in range(70, 74):
                    put_px(px, W, H, s, x, y1 + 3, plaque_txt if (s in (14, 15) and x in (71, 72)) else plaque_bg)

        # Flanking tall windows with wooden louvered shutters
        for (wx0, wx1) in [(13, 28), (83, 98)]:
            draw_recessed_window(px, W, H, s, s, 7, 27, wx0, wx1, y1, facing_south=True, has_shutters=True)
            draw_recessed_window(px, W, H, s, s, 7, 27, wx0, wx1, y0, facing_south=False, has_shutters=False)

        # Low front courtyard brick plinth + black wrought-iron picket fence (y = y1+10, leaves entry opening at x=42..69)
        if s <= 13:
            fy = y1 + 10
            for x in range(x0, x1 + 1):
                if 42 <= x <= 69:
                    continue
                is_pier = (x <= x0 + 3 or x >= x1 - 3 or x in (40, 41, 70, 71))
                if is_pier:
                    put_px(px, W, H, s, x, fy, shade(brick_a if s % 2 == 0 else brick_b, zm))
                    put_px(px, W, H, s, x, fy - 1, shade(brick_b, zm))
                elif s < 5:
                    put_px(px, W, H, s, x, fy, shade(brick_a, zm))
                elif s in (5, 13) or x % 3 == 0:
                    put_px(px, W, H, s, x, fy, iron_dk)

        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_villa_1f.png")
    print(f"Saved bldg_yj_villa_1f.png: {img.size}")


def gen_villa_mid():
    W, H, S = 112, 100, 32
    img = make_strip(W, H, S)
    px = img.load()

    stucco = (182, 172, 154, 255)
    stucco_w = (170, 160, 142, 255)
    brick_a = (138, 70, 54, 255)
    brick_b = (102, 52, 40, 255)
    trim = (146, 138, 126, 255)
    iron = (40, 42, 46, 255)
    x0, x1 = 3, 108
    y0, y1 = 4, 86

    for s in range(S):
        zm = 0.88 + 0.14 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 31):
                        put_px(px, W, H, s, x, y, (42, 40, 38, 255))
                    continue
                nh = nhash(x, y, s, 211)
                d = (nh % 13) - 6
                if s in (0, 1, 30, 31):
                    col = shade(trim, zm, d // 2)
                else:
                    quoin_len = 8 if ((s // 4) % 2 == 0) else 5
                    is_quoin = ((x < x0 + quoin_len or x > x1 - quoin_len) and (y < y0 + quoin_len or y > y1 - quoin_len))
                    if is_quoin:
                        col = shade(brick_a if ((s // 2 + x // 3) % 2 == 0) else brick_b, zm, d)
                    else:
                        col = shade(stucco if (nh & 1) else stucco_w, zm, d)
                put_px(px, W, H, s, x, y, col)

        for (wx0, wx1) in [(13, 28), (48, 63), (83, 98)]:
            draw_recessed_window(px, W, H, s, s, 6, 26, wx0, wx1, y1, facing_south=True, has_shutters=(wx0 != 48))
            draw_recessed_window(px, W, H, s, s, 6, 26, wx0, wx1, y0, facing_south=False)

        # Central wrought-iron balcony + terracotta flowerpots
        if 4 <= s <= 15:
            for x in range(44, 68):
                if s in (4, 5):
                    for y in range(y1 + 1, y1 + 6):
                        put_px(px, W, H, s, x, y, shade(trim, 0.92))
                elif x in (44, 67) or s == 15:
                    for y in range(y1 + 1, y1 + 6):
                        if y == y1 + 5 or x in (44, 67):
                            put_px(px, W, H, s, x, y, iron)
                elif (x - 44) % 3 == 0:
                    put_px(px, W, H, s, x, y1 + 5, iron)
            if 6 <= s <= 9:
                for fx in (48, 60):
                    c = (152, 74, 52, 255) if s <= 7 else (64, 98, 58, 255)
                    put_px(px, W, H, s, fx, y1 + 4, c)
                    put_px(px, W, H, s, fx + 1, y1 + 4, c)

        draw_ac_unit(px, W, H, s, 4, 33, y1)
        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_villa_mid.png")
    print(f"Saved bldg_yj_villa_mid.png: {img.size}")


def gen_villa_roof():
    W, H, S = 112, 100, 28
    img = make_strip(W, H, S)
    px = img.load()

    tile_a = (124, 56, 44, 255)
    tile_b = (94, 42, 34, 255)
    brick_a = (134, 68, 52, 255)
    stucco = (180, 170, 152, 255)
    x0, x1 = 0, 111
    y0, y1 = 2, 88
    cy = (y0 + y1) // 2

    for s in range(S):
        zm = 0.88 + 0.16 * (s / float(S - 1))
        inset = int(round(s * 1.56))
        ry0 = min(cy - 1, y0 + inset)
        ry1 = max(cy, y1 - inset)
        for y in range(ry0, ry1 + 1):
            for x in range(x0, x1 + 1):
                nh = nhash(x, y, s, 221)
                if s == 0 and (y in (ry0, ry1) or x in (x0, x1)):
                    col = (66, 66, 68, 255)
                elif ry1 - ry0 <= 2:
                    col = shade((112, 54, 44, 255), zm, (nh % 7) - 3)
                else:
                    rib = 1.07 if (x % 3 == 0) else 0.93
                    col = shade(tile_a if (nh % 5 != 0) else tile_b, zm * rib, (nh % 9) - 4)
                put_px(px, W, H, s, x, y, col)

        # Prominent central red-brick-trimmed gable dormer (老虎窗)
        if 2 <= s <= 19:
            dx0, dx1 = 42, 69
            dy1 = y1 - 3
            dy0 = max(ry0, dy1 - 18)
            if s <= 13:
                for y in range(dy0, dy1 + 1):
                    for x in range(dx0, dx1 + 1):
                        if x in (dx0, dx0 + 1, dx1 - 1, dx1) or y == dy1:
                            c = brick_a if (x in (dx0, dx1)) else stucco
                            put_px(px, W, H, s, x, y, shade(c, zm))
                if 3 <= s <= 11:
                    for x in range(dx0 + 4, dx1 - 3):
                        c = (46, 40, 36, 255) if (x in (dx0 + 4, dx1 - 4, 55, 56) or s in (3, 11)) else (24, 34, 42, 255)
                        put_px(px, W, H, s, x, dy1, c)
            else:
                di = (s - 13) * 2
                for y in range(dy0, dy1 + 2):
                    for x in range(dx0 - 1 + di, dx1 + 2 - di):
                        put_px(px, W, H, s, x, y, shade(tile_a, zm))

        # Twin red-brick chimneys
        if s <= 24:
            for cx0 in (18, 86):
                for y in range(22, 30):
                    for x in range(cx0, cx0 + 8):
                        if s >= 22 or x in (cx0, cx0 + 7) or y in (22, 29):
                            c = (40, 38, 38, 255) if (s == 24 and cx0 + 2 <= x <= cx0 + 5 and 24 <= y <= 27) else shade(brick_a, zm)
                            put_px(px, W, H, s, x, y, c)

    img.save(OUT_DIR / "bldg_yj_villa_roof.png")
    print(f"Saved bldg_yj_villa_roof.png: {img.size}")


# =============================================================================
# FAMILY C: 80-90年代水刷石玻璃底商大楼 · 困尸大厅 (120 x 104, 1F=36, MID=32, ROOF=18)
# =============================================================================
def gen_lobby_1f():
    W, H, S = 120, 104, 36
    img = make_strip(W, H, S)
    px = img.load()

    granite = (96, 94, 92, 255)
    granite_dk = (74, 72, 70, 255)
    conc = (134, 132, 128, 255)
    lobby_fl = (58, 56, 52, 255)
    lobby_wall = (28, 30, 34, 255)
    sign_bg = (44, 62, 78, 255)
    sign_txt = (228, 224, 206, 255)
    sign_bm = render_cn_bitmap("永嘉商厦", 48, 9, font_size=9)

    x0, x1 = 2, 117
    y0, y1 = 4, 94  # Leaves y=95..103 for concrete marquee canopy!
    lob_x0, lob_x1 = 32, 87  # 56px wide true-scale lobby opening!
    lob_back_y = 74          # 20px deep hollow lobby cavity!

    for s in range(S):
        zm = 0.86 + 0.16 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if 1 <= s <= 28 and lob_x0 <= x <= lob_x1 and y > lob_back_y:
                    if x in (lob_x0, lob_x0 + 1, lob_x1 - 1, lob_x1) or y in (lob_back_y + 1, lob_back_y + 2):
                        put_px(px, W, H, s, x, y, lobby_wall)
                    continue
                if s == 0 and lob_x0 <= x <= lob_x1 and y > lob_back_y:
                    chk = 1.08 if (((x // 4) + (y // 4)) % 2 == 0) else 0.90
                    put_px(px, W, H, s, x, y, shade(lobby_fl, chk))
                    continue

                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 1, 29, 34, 35):
                        put_px(px, W, H, s, x, y, (38, 40, 44, 255))
                    continue
                nh = nhash(x, y, s, 301)
                d = (nh % 9) - 4
                if s >= 29:
                    col = shade(conc, zm, d // 2)
                else:
                    seam = (s % 7 == 0) or ((x + y) % 12 == 0)
                    col = shade(granite_dk if seam else granite, zm, d)
                put_px(px, W, H, s, x, y, col)

        # Flanking dark display windows
        for (wx0, wx1) in [(8, 25), (94, 111)]:
            draw_recessed_window(px, W, H, s, s, 5, 25, wx0, wx1, y1, facing_south=True)

        # Overhanging concrete marquee canopy above glass lobby (z=27..29, protrudes 6px)
        if 27 <= s <= 29:
            for y in range(y1 + 1, y1 + 7):
                for x in range(lob_x0 - 4, lob_x1 + 5):
                    c = shade(conc, zm * (1.06 if s == 29 else 0.86))
                    put_px(px, W, H, s, x, y, c)
        # Authentic Chinese building signboard ("永嘉商厦") mounted cleanly atop marquee front (z=27..35)
        if 27 <= s <= 35:
            for x in range(lob_x0 + 2, lob_x1 - 1):
                put_px(px, W, H, s, x, y1 + 7, sign_bg)
            bm_y = 35 - s
            if 0 <= bm_y < 9:
                for bx in range(48):
                    if sign_bm.getpixel((bx, bm_y)) > 100:
                        put_px(px, W, H, s, lob_x0 + 4 + bx, y1 + 7, sign_txt)

        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_lobby_1f.png")
    print(f"Saved bldg_yj_lobby_1f.png: {img.size}")


def gen_lobby_mid():
    W, H, S = 120, 104, 32
    img = make_strip(W, H, S)
    px = img.load()

    tile_a = (164, 158, 148, 255)
    tile_b = (150, 144, 134, 255)
    conc = (122, 120, 116, 255)
    x0, x1 = 2, 117
    y0, y1 = 4, 94

    for s in range(S):
        zm = 0.88 + 0.14 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_edge = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                if not on_edge:
                    if s in (0, 31):
                        put_px(px, W, H, s, x, y, (38, 40, 44, 255))
                    continue
                nh = nhash(x, y, s, 311)
                d = (nh % 11) - 5
                if s in (0, 1, 30, 31):
                    col = shade(conc, zm, d // 2)
                else:
                    base = tile_a if ((x // 5 + s // 4) % 2 == 0) else tile_b
                    stain = -12 if (s > 26 and nhash(x, 0, 0, 19) % 5 == 0) else 0
                    col = shade(base, zm, d + stain)
                put_px(px, W, H, s, x, y, col)

        # 4 wide recessed office/apartment windows across Front & Back
        for (wx0, wx1) in [(9, 27), (35, 53), (66, 84), (92, 110)]:
            draw_recessed_window(px, W, H, s, s, 6, 25, wx0, wx1, y1, facing_south=True)
            draw_recessed_window(px, W, H, s, s, 6, 25, wx0, wx1, y0, facing_south=False)

        # Protruding AC units between central windows
        draw_ac_unit(px, W, H, s, 4, 55, y1)
        draw_downspout(px, W, H, s, x0 + 1, y1 + 1)
        draw_downspout(px, W, H, s, x1 - 2, y1 + 1)

    img.save(OUT_DIR / "bldg_yj_lobby_mid.png")
    print(f"Saved bldg_yj_lobby_mid.png: {img.size}")


def gen_lobby_roof():
    W, H, S = 120, 104, 18
    img = make_strip(W, H, S)
    px = img.load()

    conc = (126, 124, 120, 255)
    tar = (84, 82, 80, 255)
    tank = (144, 150, 156, 255)
    solar_panel = (42, 62, 88, 255)
    x0, x1 = 2, 117
    y0, y1 = 4, 94

    for s in range(S):
        zm = 0.88 + 0.14 * (s / float(S - 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                on_p = (x <= x0 + 3 or x >= x1 - 3 or y <= y0 + 3 or y >= y1 - 3)
                nh = nhash(x, y, s, 321)
                if s <= 1:
                    put_px(px, W, H, s, x, y, shade(conc if on_p else tar, zm, (nh % 11) - 5))
                elif s <= 6 and on_p:
                    put_px(px, W, H, s, x, y, shade(conc, zm * (1.06 if s == 6 else 0.96)))
        # Rooftop stair/elevator bulkhead
        if 1 <= s <= 14:
            fill_rect(px, W, H, s, 16, 18, 48, 46, shade((132, 130, 126, 255), zm))
        # Cylindrical stainless-steel water tank
        if 1 <= s <= 16:
            for y in range(20, 42):
                for x in range(78, 100):
                    if math.hypot(x - 89.0, y - 31.0) <= 9.5:
                        put_px(px, W, H, s, x, y, shade(tank, zm * (1.08 if s == 16 else 0.96)))
        # Rooftop solar water heater (classic Chinese urban rooftop silhouette!)
        if 2 <= s <= 11:
            for x in range(20, 44):
                sy = 64 + (s - 2)
                if sy <= 74:
                    put_px(px, W, H, s, x, sy, solar_panel if (x % 3 != 0) else (78, 84, 92, 255))
        if 10 <= s <= 13:
            fill_rect(px, W, H, s, 20, 62, 44, 65, shade((184, 182, 176, 255), zm))

    img.save(OUT_DIR / "bldg_yj_lobby_roof.png")
    print(f"Saved bldg_yj_lobby_roof.png: {img.size}")


def gen_lobby_glass_front():
    """56x4, 29 slices: True 1:1 height aluminum-framed translucent glass double-door storefront."""
    W, H, S = 56, 4, 29
    img = make_strip(W, H, S)
    px = img.load()

    frame = (84, 90, 98, 255)
    frame_dk = (48, 52, 58, 255)
    handle = (206, 210, 216, 255)
    glass = (124, 164, 180, 32)
    glint = (210, 232, 242, 66)
    smudge = (122, 34, 30, 146)

    for s in range(S):
        for y in range(1, 3):
            for x in range(W):
                is_outer = (x in (0, 1, W - 2, W - 1) or s in (0, 1, S - 2, S - 1))
                is_mullion = (x in (14, 27, 28, 41) or s == 22)
                if is_outer:
                    col = frame if y == 2 else frame_dk
                elif is_mullion:
                    col = frame_dk if x in (27, 28) else frame
                elif s in (11, 12, 13) and x in (25, 26, 29, 30):
                    col = handle
                else:
                    if y != 2:
                        continue
                    if (x + s) % 21 == 0:
                        col = glint
                    elif (x in (18, 19, 34, 35) and s in (15, 16)) or (x in (8, 9, 46, 47) and s in (13, 14)):
                        col = smudge
                    else:
                        col = glass
                put_px(px, W, H, s, x, y, col)

    img.save(OUT_DIR / "bldg_yj_lobby_glass_front.png")
    print(f"Saved bldg_yj_lobby_glass_front.png: {img.size}")


def gen_trapped_zombies_4f():
    """52x12, 24 slices (true 1:1 human height!) x 4 anim rows: 8 crowded zombies pounding behind glass."""
    W, H, S, ROWS = 52, 12, 24, 4
    img = make_strip(W, H, S, ROWS)
    px = img.load()

    zombies = [
        {"x": 5,  "y": 7, "shirt": (96, 112, 98, 255),  "pants": (54, 56, 64, 255), "skin": (152, 168, 134, 255), "phase": 0, "h": 23},
        {"x": 11, "y": 6, "shirt": (132, 76, 68, 255),  "pants": (58, 52, 52, 255), "skin": (146, 162, 128, 255), "phase": 1, "h": 24},
        {"x": 17, "y": 8, "shirt": (82, 96, 120, 255),  "pants": (48, 50, 58, 255), "skin": (158, 174, 138, 255), "phase": 2, "h": 22},
        {"x": 23, "y": 7, "shirt": (122, 116, 90, 255), "pants": (56, 54, 50, 255), "skin": (148, 164, 132, 255), "phase": 3, "h": 24},
        {"x": 29, "y": 8, "shirt": (78, 104, 88, 255),  "pants": (50, 56, 62, 255), "skin": (142, 158, 126, 255), "phase": 1, "h": 23},
        {"x": 35, "y": 6, "shirt": (118, 82, 92, 255),  "pants": (48, 48, 54, 255), "skin": (154, 170, 136, 255), "phase": 2, "h": 22},
        {"x": 41, "y": 8, "shirt": (94, 98, 84, 255),   "pants": (52, 52, 58, 255), "skin": (146, 164, 130, 255), "phase": 0, "h": 24},
        {"x": 47, "y": 7, "shirt": (108, 72, 64, 255),  "pants": (46, 48, 52, 255), "skin": (152, 166, 134, 255), "phase": 3, "h": 23},
    ]
    hair = (34, 30, 28, 255)

    for row in range(ROWS):
        for z in zombies:
            f = (row + z["phase"]) % ROWS
            dx = [-1, 0, 1, 0][f]
            dy = [0, 1, 1, 0][f]
            arm_push = [1, 2, 2, 0][f]
            zx = z["x"] + dx
            zy = min(H - 3, z["y"] + dy)
            zh = z["h"]
            for s in range(min(S, zh)):
                if s < 9:
                    put_px(px, W, H, s, zx - 1, zy, z["pants"], row)
                    put_px(px, W, H, s, zx + 1, zy, z["pants"], row)
                elif s < 17:
                    for ox in (-2, -1, 0, 1, 2):
                        for oy in (-1, 0, 1):
                            if abs(ox) == 2 and oy != 0:
                                continue
                            put_px(px, W, H, s, zx + ox, zy + oy, z["shirt"], row)
                    if 13 <= s <= 16:
                        for ay in range(1, 2 + arm_push):
                            put_px(px, W, H, s, zx - 2, min(H - 1, zy + ay), z["skin"] if ay == 1 + arm_push else z["shirt"], row)
                            put_px(px, W, H, s, zx + 2, min(H - 1, zy + ay), z["skin"] if ay == 1 + arm_push else z["shirt"], row)
                else:
                    hy = min(H - 2, zy + (1 if f in (1, 2) else 0))
                    c = hair if s >= zh - 2 else z["skin"]
                    for ox in (-1, 0, 1):
                        for oy in (-1, 0, 1):
                            put_px(px, W, H, s, zx + ox, hy + oy, c, row)

    img.save(OUT_DIR / "prop_trapped_zombies_4f.png")
    print(f"Saved prop_trapped_zombies_4f.png: {img.size}")


if __name__ == "__main__":
    gen_shop_1f()
    gen_shop_mid()
    gen_shop_roof()
    gen_villa_1f()
    gen_villa_mid()
    gen_villa_roof()
    gen_lobby_1f()
    gen_lobby_mid()
    gen_lobby_roof()
    gen_lobby_glass_front()
    gen_trapped_zombies_4f()
