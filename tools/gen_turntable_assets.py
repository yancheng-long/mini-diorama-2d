"""Clean, high-craft vintage walnut Turntable + 12-inch LP Vinyl Records (v3).

Key art fixes over v2:
- Removes ALL Moire modulo noise from vinyl records (uses smooth silk specular arcs & 3 clean grooves).
- Cleaner, warmer walnut wood grain (subtle long horizontal planks, zero noisy speckles).
- Removes the harsh white-tape diagonal stripe from the inspect cover (subtle smoked bevel sheen).
- Keeps backpack-filling scale (42x34x10 turntable, 30x30x3 LP vinyl) & world 1:1 (8x7x3).

Pure stdlib (no Pillow required).
"""

import math
from math import cos, pi, sin, sqrt
from pathlib import Path
import struct
import zlib

SPRITES = Path(__file__).resolve().parents[1] / "assets" / "sprites"

# Hue-shifted warm walnut wood ramp (cool espresso AO -> rich mid walnut -> warm oak bevel)
WOOD_FOOT = (16, 15, 19, 255)
WOOD_AO = (34, 24, 21, 255)
WOOD_DK = (62, 41, 30, 255)
WOOD_MID = (94, 62, 42, 255)
WOOD_GRAIN = (78, 50, 34, 255)
WOOD_LIGHT = (128, 86, 56, 255)
WOOD_HI = (164, 118, 78, 255)

# Brushed aluminum & stainless steel
ALU_DK = (64, 72, 82, 255)
ALU_MID = (132, 140, 150, 255)
ALU_LIGHT = (190, 198, 206, 255)
ALU_SPEC = (232, 236, 240, 255)

# Matte black speaker grille & smooth obsidian vinyl
BLK_DEEP = (14, 16, 20, 255)
BLK_SOFT = (24, 27, 33, 255)
BLK_GROOVE = (34, 38, 46, 255)
VINYL_ARC1 = (48, 52, 62, 255)
VINYL_ARC2 = (78, 84, 96, 255)
VINYL_SPEC = (118, 124, 138, 255)

# Clean dark smoked acrylic (for inspect stack only; showcase uses smooth 3D polygons!)
SMOKE_WALL = (18, 19, 22, 168)
SMOKE_TOP = (22, 22, 26, 124)
SMOKE_EDGE = (62, 60, 58, 224)
SMOKE_HI = (162, 166, 174, 92)

BRASS_DK = (122, 94, 44, 255)
BRASS = (196, 160, 88, 255)
LED_AMBER = (244, 168, 68, 255)

LABEL_WARM = (198, 106, 82, 255)
LABEL_WARM_DK = (144, 70, 54, 255)
LABEL_WARM_HI = (232, 156, 128, 255)
LABEL_CREAM = (220, 206, 178, 255)
LABEL_CREAM_DK = (166, 150, 120, 255)
LABEL_CREAM_HI = (242, 234, 214, 255)


def write_png_rgba(path: Path, w: int, h: int, pixels: dict[tuple[int, int], tuple[int, int, int, int]]) -> None:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    clear = (0, 0, 0, 0)
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            raw.extend(pixels.get((x, y), clear))
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def make_sheet(name: str, fw: int, fh: int, slices: int, paint_fn) -> None:
    px: dict[tuple[int, int], tuple[int, int, int, int]] = {}
    for s in range(slices):
        ox = s * fw

        def put(x: int, y: int, c: tuple[int, int, int, int]) -> None:
            if 0 <= x < fw and 0 <= y < fh:
                px[(ox + x, y)] = c

        def rect(x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    put(x, y, c)

        paint_fn(s, put, rect)
    write_png_rgba(SPRITES / name, fw * slices, fh, px)
    print(f"WROTE {name:<30} {fw*slices:>4}x{fh:<2} slices={slices} frame={fw}x{fh}")


def clean_wood(x: int, y: int, s: int, slices: int, is_bevel: bool = False) -> tuple[int, int, int, int]:
    """Calm, organic horizontal walnut planks (no high-frequency speckle noise)."""
    plank = ((y + int(sin(x * 0.08) * 1.2)) % 11 == 0)
    if s <= 1:
        return WOOD_AO
    if s == slices - 1:
        if is_bevel:
            return WOOD_HI
        return WOOD_MID if plank else WOOD_LIGHT
    if s >= slices - 3:
        return WOOD_GRAIN if plank else WOOD_MID
    return WOOD_AO if plank else WOOD_DK


def smooth_vinyl_pixel(dx: float, dy: float, outer_r: float, lbl_r: float, lbl, lbl_dk, lbl_hi):
    d = sqrt(dx * dx + dy * dy)
    if d > outer_r or d < 1.5:
        return None
    if d <= lbl_r:
        if d > lbl_r - 1.1:
            return lbl_dk
        if abs(dy + lbl_r * 0.34) < 1.0 and abs(dx) < lbl_r * 0.54:
            return BLK_DEEP
        if abs(dy - lbl_r * 0.38) < 0.8 and abs(dx) < lbl_r * 0.36:
            return lbl_dk
        return lbl_hi if dy < -1.0 else lbl
    # Smooth dual silk specular cones (ZERO modulo Moire noise!)
    ang = math.atan2(dy, dx)
    sheen = cos(2.0 * (ang + 0.78))
    # Only 3 subtle clean concentric bands
    is_band = abs(d - outer_r * 0.88) < 0.55 or abs(d - outer_r * 0.68) < 0.55 or abs(d - outer_r * 0.50) < 0.55
    if d > outer_r - 0.9:
        return BLK_SOFT
    if sheen > 0.90:
        return VINYL_SPEC
    if sheen > 0.74:
        return VINYL_ARC2
    if sheen > 0.52:
        return VINYL_ARC1
    if is_band:
        return BLK_GROOVE
    return BLK_DEEP


def build_world_sprites() -> None:
    def w_tt(s, put, rect):
        if s == 0:
            rect(1, 1, 6, 5, WOOD_AO)
            rect(2, 5, 5, 5, BLK_DEEP)
        elif s == 1:
            rect(1, 1, 6, 5, WOOD_MID)
            rect(2, 5, 5, 5, BLK_DEEP)
        else:
            rect(1, 1, 6, 5, WOOD_LIGHT)
            rect(1, 1, 6, 1, WOOD_HI)
            rect(2, 2, 4, 4, BLK_DEEP)
            put(3, 3, ALU_SPEC)
            put(5, 3, ALU_LIGHT)
            put(5, 4, ALU_SPEC)
    make_sheet("prop_turntable.png", 8, 7, 3, w_tt)

    for key, lbl in (("warm", LABEL_WARM), ("cream", LABEL_CREAM)):
        def w_v(s, put, rect, _lbl=lbl):
            for y in range(1, 4):
                for x in range(1, 4):
                    put(x, y, BLK_SOFT if (x + y) == 3 else BLK_DEEP)
            put(2, 2, _lbl)
        make_sheet(f"prop_vinyl_{key}.png", 5, 5, 1, w_v)


def build_inventory_sprites() -> None:
    fw, fh, slices = 42, 34, 10

    def inv_tt(s, put, rect):
        if s == 0:
            for fx, fy in ((4, 4), (34, 4), (4, 26), (34, 26)):
                rect(fx, fy, fx + 3, fy + 3, WOOD_FOOT)
            return
        if s <= 6:
            for y in range(1, 32):
                for x in range(1, 40):
                    put(x, y, clean_wood(x, y, s, 8, False))
            if 2 <= s <= 5:
                rect(5, 30, 36, 31, BLK_DEEP)
                if s == 3:
                    rect(18, 31, 22, 31, BRASS)
        if s == 7:
            for y in range(1, 32):
                for x in range(1, 40):
                    put(x, y, clean_wood(x, y, 7, 8, y == 1 or x == 1))
            pcx, pcy = 16.5, 16.5
            for y in range(4, 29):
                for x in range(4, 29):
                    d = sqrt((x - pcx) ** 2 + (y - pcy) ** 2)
                    if d <= 12.2:
                        if d > 10.6:
                            put(x, y, ALU_SPEC if (x - pcx) + (y - pcy) < 0 else ALU_DK)
                        elif d < 1.1:
                            put(x, y, ALU_SPEC)
                        else:
                            put(x, y, BLK_SOFT if abs(d - 7.5) < 0.7 else BLK_DEEP)
            rect(32, 17, 37, 29, ALU_MID)
            rect(32, 17, 37, 17, ALU_SPEC)
            rect(34, 19, 35, 20, ALU_SPEC)
            rect(34, 24, 35, 25, ALU_SPEC)
            put(34, 28, LED_AMBER)
            rect(32, 5, 36, 9, BLK_DEEP)
            for t in range(11):
                put(33 - t // 2, 8 + t, VINYL_ARC2 if t == 10 else BLK_SOFT)
        if s in (8, 9):
            for y in range(1, 32):
                for x in range(1, 40):
                    rim = (x in (1, 40) or y in (1, 32))
                    if rim:
                        put(x, y, SMOKE_EDGE)
                    elif s == 9:
                        put(x, y, SMOKE_TOP)
    make_sheet("turntable_inventory.png", fw, fh, slices, inv_tt)

    for key, lbl, lbl_dk, lbl_hi in (
        ("warm", LABEL_WARM, LABEL_WARM_DK, LABEL_WARM_HI),
        ("cream", LABEL_CREAM, LABEL_CREAM_DK, LABEL_CREAM_HI),
    ):
        sz = 30
        c = (sz - 1) * 0.5

        def inv_v(s, put, rect, _l=lbl, _d=lbl_dk, _h=lbl_hi):
            for y in range(sz):
                for x in range(sz):
                    if s < 2:
                        d = sqrt((x - c) ** 2 + (y - c) ** 2)
                        if 1.0 <= d <= 13.6:
                            put(x, y, BLK_DEEP if d > 12.0 else BLK_SOFT)
                    else:
                        col = smooth_vinyl_pixel(x - c, y - c, 13.6, 5.0, _l, _d, _h)
                        if col:
                            put(x, y, col)
        make_sheet(f"vinyl_{key}_inventory.png", sz, sz, 3, inv_v)


def build_showcase_assets() -> None:
    """Clean, warm walnut hi-fi cabinet (104x84x16) + silky Moire-free 12\" LP vinyls (68x68x5)."""
    fw, fh, body_slices = 104, 84, 16

    def body(s, put, rect):
        if s == 0:
            for fx, fy in ((8, 8), (86, 8), (8, 68), (86, 68)):
                rect(fx, fy, fx + 9, fy + 7, WOOD_FOOT)
            return
        if s <= 12:
            for y in range(2, fh - 2):
                for x in range(2, fw - 2):
                    is_rim = (x in (2, fw - 3) or y in (2, fh - 3))
                    put(x, y, WOOD_AO if is_rim and s <= 2 else clean_wood(x, y, s, 13, y == 2 or x == 2))
            if 3 <= s <= 10:
                rect(10, fh - 5, fw - 11, fh - 3, BLK_DEEP)
                if 5 <= s <= 7:
                    rect(46, fh - 3, 57, fh - 3, BRASS if s == 6 else BRASS_DK)
            if s >= 9:
                for hx in (18, 74):
                    rect(hx, 2, hx + 11, 5, BLK_DEEP)
                    rect(hx + 1, 2, hx + 10, 3, VINYL_ARC1)
            return
        # Top walnut deck bevel + clean stepped aluminum platter + stainless control strip
        for y in range(2, fh - 2):
            for x in range(2, fw - 2):
                put(x, y, clean_wood(x, y, 15, 16, y in (2, 3) or x in (2, 3)))
        rect(4, 4, fw - 5, 4, WOOD_AO)
        for hx in (18, 74):
            rect(hx, 2, hx + 11, 5, BLK_DEEP)
            rect(hx + 2, 3, hx + 9, 3, VINYL_ARC1)

        pcx, pcy = 41.0, 41.5
        max_r = 30.8 if s == 13 else (29.8 if s == 14 else 29.0)
        for y in range(9, 74):
            for x in range(9, 74):
                d = sqrt((x - pcx) ** 2 + (y - pcy) ** 2)
                if d <= max_r:
                    if d > max_r - 3.4:
                        hi = (x - pcx) * 0.4 + (y - pcy) * 0.65 < 0
                        put(x, y, ALU_SPEC if hi and d < max_r - 1.0 else (ALU_LIGHT if hi else ALU_DK))
                    elif d > 2.2:
                        put(x, y, BLK_SOFT if abs(d - 16.0) < 0.6 else BLK_DEEP)
                    else:
                        put(x, y, ALU_SPEC if d <= 1.2 else ALU_DK)

        # Brushed stainless control strip on right (CLEAN, unobstructed — no fake grey buttons!)
        rect(80, 42, 95, 72, ALU_MID)
        rect(80, 42, 95, 42, ALU_SPEC)
        rect(80, 72, 95, 72, ALU_DK)
        rect(80, 42, 80, 72, ALU_LIGHT)
        for ky in (50, 62):
            kr = 4.8 if s == 13 else (4.2 if s == 14 else 3.6)
            for dy in range(-5, 6):
                for dx in range(-5, 6):
                    d = sqrt(dx * dx + dy * dy)
                    if d <= kr:
                        put(87 + dx, ky + dy, ALU_SPEC if dx + dy < -1 else (ALU_LIGHT if d < kr - 1.0 else ALU_DK))
            if s == 15:
                put(87, ky - 2, BLK_DEEP)
        if s >= 14:
            rect(86, 68, 88, 69, LED_AMBER)

        # Tonearm gimbal base
        for dy in range(-7, 8):
            for dx in range(-7, 8):
                d = sqrt(dx * dx + dy * dy)
                if d <= (7.2 if s == 13 else 5.8):
                    put(87 + dx, 20 + dy, VINYL_ARC1 if dx + dy < -2 else BLK_DEEP)
        if s == 15:
            put(87, 20, ALU_LIGHT)

    make_sheet("turntable_body.png", fw, fh, body_slices, body)

    # Silky Moire-free 12" LP showcase discs (68x68, 5 slices)
    for key, lbl, lbl_dk, lbl_hi in (
        ("warm", LABEL_WARM, LABEL_WARM_DK, LABEL_WARM_HI),
        ("cream", LABEL_CREAM, LABEL_CREAM_DK, LABEL_CREAM_HI),
    ):
        size = 68
        c = (size - 1) * 0.5

        def vinyl(s, put, rect, _l=lbl, _d=lbl_dk, _h=lbl_hi):
            for y in range(size):
                for x in range(size):
                    if s < 4:
                        d = sqrt((x - c) ** 2 + (y - c) ** 2)
                        if 1.6 <= d <= 31.8:
                            put(x, y, BLK_DEEP if d > 29.5 else BLK_SOFT)
                    else:
                        col = smooth_vinyl_pixel(x - c, y - c, 31.8, 11.4, _l, _d, _h)
                        if col:
                            put(x, y, col)
        make_sheet(f"vinyl_{key}.png", size, size, 5, vinyl)


def build_inspect_assets() -> None:
    fw, fh, slices = 84, 68, 28

    def insp_tt(s, put, rect):
        if s == 0:
            for fx, fy in ((6, 6), (70, 6), (6, 54), (70, 54)):
                rect(fx, fy, fx + 7, fy + 6, WOOD_FOOT)
            return
        if s <= 15:
            for y in range(3, fh - 3):
                for x in range(3, fw - 3):
                    put(x, y, clean_wood(x, y, s, 16, y == 3 or x == 3))
            if 3 <= s <= 12:
                rect(8, fh - 5, fw - 9, fh - 3, BLK_DEEP)
                if 6 <= s <= 9:
                    rect(37, fh - 3, 46, fh - 3, BRASS)
            if s == 15:
                pcx, pcy = 33.0, 33.5
                for y in range(8, 59):
                    for x in range(8, 59):
                        d = sqrt((x - pcx) ** 2 + (y - pcy) ** 2)
                        if d <= 24.0:
                            put(x, y, ALU_LIGHT if d > 21.0 else (BLK_SOFT if abs(d - 14.0) < 0.7 else BLK_DEEP))
                rect(64, 34, 76, 58, ALU_MID)
                rect(68, 39, 72, 43, ALU_SPEC)
                rect(68, 49, 72, 53, ALU_SPEC)
                put(69, 55, LED_AMBER)
        else:
            is_top = (s == slices - 1)
            for y in range(3, fh - 3):
                for x in range(3, fw - 3):
                    outer = (x in (3, fw - 4) or y in (3, fh - 4))
                    wall = (x <= 4 or x >= fw - 5 or y <= 4 or y >= fh - 5)
                    if is_top:
                        if outer:
                            put(x, y, SMOKE_EDGE)
                        elif wall:
                            put(x, y, SMOKE_HI)
                        else:
                            put(x, y, SMOKE_TOP)
                    elif outer:
                        put(x, y, SMOKE_EDGE)
                    elif wall:
                        put(x, y, SMOKE_WALL)
    make_sheet("ui_inspect_turntable.png", fw, fh, slices, insp_tt)

    for key in ("warm", "cream"):
        (SPRITES / f"ui_inspect_vinyl_{key}.png").write_bytes((SPRITES / f"vinyl_{key}.png").read_bytes())
        print(f"COPIED ui_inspect_vinyl_{key}.png (68x68x5)")


if __name__ == "__main__":
    build_world_sprites()
    build_inventory_sprites()
    build_showcase_assets()
    build_inspect_assets()
