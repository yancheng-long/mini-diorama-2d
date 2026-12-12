"""Generate high-detail R8 brushed stainless revolver (CassetteDeck-class resolution),
fluted 6-chamber cylinder, 6-round black polymer clip, and rounded metallic .38 bullets.

References:
- Photo 1: Rear cylinder face (stainless steel, brass rims, silver primers, 6-point extractor star)
- Photo 2: CS:GO / R8 left swing-out cylinder attached directly to the yoke beside the open window
- Photo 3: Snub-nose brushed stainless R8, matte black stippled rubber grip, under-barrel ejector slot
- Photo 4: Black polymer 6-round clip holding 6 rounded brass/copper cartridges
- Photo 5: Loose .38 cartridge with rounded copper ogive nose & bright 3-tone metallic brass casing

Pure stdlib (no Pillow required).
"""

import math
from math import cos, pi, sin, sqrt
from pathlib import Path
import struct
import zlib

SPRITES = Path(__file__).resolve().parents[1] / "assets" / "sprites"

# Brushed stainless steel palette (rich metallic contrast, Photo 3)
ST_OUT = (46, 52, 60, 255)
ST_DARK = (80, 86, 94, 255)
ST_MID = (130, 138, 146, 255)
ST_BASE = (172, 178, 186, 255)
ST_LIGHT = (212, 218, 224, 255)
ST_SPEC = (242, 246, 250, 255)
VOID_DARK = (20, 22, 26, 255)

# Matte black stippled rubber grip (Photo 3)
GRIP_DEEP = (18, 19, 23, 255)
GRIP_DARK = (30, 32, 38, 255)
GRIP_MID = (44, 48, 55, 255)
GRIP_HI = (68, 72, 82, 255)

# Polymer clip (Photo 4)
CLIP_DARK = (18, 20, 24, 255)
CLIP_MID = (36, 40, 46, 255)
CLIP_EDGE = (66, 72, 82, 255)

# High-contrast metallic brass casing & rounded copper jacket (Photos 1, 4, 5)
BRASS_OUT = (98, 72, 24, 255)
BRASS_DK = (146, 112, 38, 255)
BRASS = (206, 172, 66, 255)
BRASS_LIGHT = (236, 208, 108, 255)
BRASS_SPEC = (254, 244, 182, 255)

COPPER_OUT = (86, 44, 26, 255)
COPPER_DK = (136, 74, 46, 255)
COPPER = (192, 116, 72, 255)
COPPER_LIGHT = (224, 152, 106, 255)
COPPER_SPEC = (250, 210, 172, 255)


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


def steel_band(s: int, slices: int, y: float, y0: float, y1: float) -> tuple[int, int, int, int]:
    """Smooth brushed stainless metallic band gradient."""
    if s == 0:
        return ST_OUT
    if s == slices - 1:
        t = (y - y0) / max(1.0, y1 - y0)
        if t < 0.16:
            return ST_SPEC
        if t < 0.38:
            return ST_LIGHT
        if t < 0.72:
            return ST_BASE
        return ST_MID
    t = (y - y0) / max(1.0, y1 - y0)
    if s >= slices - 3 and t < 0.30:
        return ST_LIGHT
    if t > 0.78:
        return ST_DARK
    return ST_BASE if s >= slices // 2 else ST_MID


def grip_tone(s: int, slices: int, x: int, y: int) -> tuple[int, int, int, int]:
    if s == 0:
        return GRIP_DEEP
    stip = ((x * 7 + y * 13 + s * 5) % 4) == 0
    if s == slices - 1:
        return GRIP_HI if stip else GRIP_MID
    return GRIP_MID if stip else GRIP_DARK


def build_revolver_world() -> None:
    def w_r8(s, put, rect):
        if s == 0:
            rect(1, 1, 2, 2, GRIP_DARK)
            rect(3, 1, 5, 1, ST_DARK)
        else:
            put(1, 2, GRIP_MID)
            put(2, 1, GRIP_MID)
            put(3, 1, ST_LIGHT)
            put(4, 1, ST_BASE)
            put(5, 1, ST_SPEC)
            put(3, 2, ST_MID)
    make_sheet("prop_revolver.png", 7, 4, 2, w_r8)


def build_revolver_inventory_hd() -> None:
    def hd_r8(s, put, rect):
        slices = 5
        for y in range(2, 6):
            rect(14, y, 24, y, steel_band(s, slices, y, 2, 5))
        if s in (1, 2, 3):
            rect(17, 5, 22, 5, VOID_DARK)
        if s == 4:
            rect(17, 5, 22, 5, ST_MID)
        put(23, 1, ST_DARK if s == 0 else ST_LIGHT)
        put(24, 2, ST_LIGHT if s >= 3 else ST_MID)
        rect(6, 2, 14, 3, steel_band(s, slices, 2, 2, 5))
        put(5, 2, ST_DARK if s == 0 else ST_LIGHT)
        put(4, 3, ST_MID if s < 3 else ST_LIGHT)
        c_y0, c_y1 = (2, 7) if s in (1, 2, 3) else (3, 6)
        for y in range(c_y0, c_y1 + 1):
            rect(9, y, 14, y, steel_band(s, slices, y, c_y0, c_y1))
        if s == 4:
            rect(10, 4, 13, 4, ST_DARK)
            rect(10, 5, 13, 5, ST_MID)
            rect(10, 3, 13, 3, ST_SPEC)
        rect(5, 3, 8, 8, steel_band(s, slices, 5, 3, 8))
        if s == 4:
            put(7, 4, ST_SPEC)
            put(8, 4, ST_DARK)
        rect(9, 7, 13, 10, steel_band(s, slices, 9, 7, 10))
        if s >= 1:
            rect(10, 8, 12, 9, (0, 0, 0, 0))
        if s in (2, 3, 4):
            put(11, 8, ST_SPEC if s == 4 else ST_LIGHT)
        for row_i in range(7):
            y = 6 + row_i
            gx0 = 4 - (row_i // 2)
            gx1 = 6 if row_i == 0 else gx0 + 3
            for x in range(max(1, gx0), min(8, gx1) + 1):
                put(x, y, grip_tone(s, slices, x, y))
        if s == 4:
            put(2, 10, ST_MID)
    make_sheet("ui_item_revolver_hd.png", 26, 15, 5, hd_r8)


def build_r8_showcase_frame() -> None:
    """CassetteDeck-class precision R8 brushed stainless frame (84x52, 12 slices).
    Matches Photo 3 silhouette, hollow cylinder window (x=31..53, y=9..29) for cohesive
    side-swinging cylinder assembly just like CS:GO / Photo 2!
    """
    fw, fh, slices = 84, 52, 12

    def paint(s, put, rect):
        # 1. Chunky brushed stainless snub barrel + full underlug (x=53..80, y=9..24)
        for y in range(9, 25):
            # Subtle muzzle chamfer
            x1 = 79 if (y in (9, 24) and (s == 0 or s == slices - 1)) else 80
            rect(53, y, x1, y, steel_band(s, slices, y, 9, 24))
        # Barrel top rail brushed highlight & serrations
        if s >= slices - 2:
            rect(54, 9, 77, 10, ST_SPEC)
            for rx in range(56, 75, 4):
                put(rx, 9, ST_MID)
        # Exposed under-barrel ejector rod cutout slot (Photo 3!)
        if s in (2, 3, 4, 5, 6, 7, 8, 9):
            rect(59, 17, 76, 21, VOID_DARK)
            # Round inner stainless ejector rod running down the slot
            if s in (4, 5, 6, 7):
                rect(55, 18, 74, 20, ST_LIGHT if s >= 6 else ST_BASE)
                rect(55, 18, 74, 18, ST_SPEC)
                rect(73, 18, 74, 20, ST_MID)
        # Front ramp sight (Photo 3, crisp sloped stainless)
        for ry in range(4, 9):
            sx0 = 73 + (8 - ry) // 2
            rect(sx0, ry, 79, ry, ST_OUT if s == 0 else (ST_SPEC if ry <= 5 and s >= 8 else ST_MID))
        if s >= 9:
            put(74, 5, (214, 72, 54, 255))  # tiny red fiber-optic dot (Photo 2!)

        # 2. Top strap bridge over open cylinder window (x=24..53, y=7..10)
        for y in range(7, 11):
            rect(24, y, 53, y, steel_band(s, slices, y, 7, 12))
        # Rear sight block
        if s >= 7:
            rect(24, 5, 30, 7, GRIP_DARK)
            put(26, 6, (92, 214, 122, 255))  # subtle green rear dot (Photo 2!)
            put(28, 6, (92, 214, 122, 255))

        # 3. Lower frame yoke floor below cylinder window (x=28..54, y=28..31)
        for y in range(28, 32):
            rect(28, y, 54, y, steel_band(s, slices, y, 28, 33))
        # Barrel breech stub visible inside front edge of window
        if s in (3, 4, 5, 6, 7, 8):
            rect(50, 12, 53, 25, ST_DARK)
            rect(51, 16, 53, 21, VOID_DARK)
            if s in (5, 6):
                put(52, 18, ST_LIGHT)

        # 4. Rear frame recoil shield (left side of cylinder window, x=21..31, y=9..31)
        for y in range(9, 32):
            rect(21, y, 31, y, steel_band(s, slices, y, 9, 31))
        # Hammer spur (low stainless)
        for y in range(5, 11):
            hx0 = 17 + (y - 5) // 2
            rect(hx0, y, hx0 + 4, y, ST_OUT if s == 0 else (ST_SPEC if y == 5 and s >= 8 else ST_LIGHT))
        # Serrated thumb cylinder-release latch (Photo 3!)
        if s >= 8:
            rect(23, 14, 29, 20, ST_LIGHT if s >= 10 else ST_BASE)
            rect(23, 14, 29, 14, ST_SPEC)
            for lx in range(24, 29, 2):
                rect(lx, 15, lx, 19, ST_DARK)

        # 5. Wide rounded stainless trigger guard + silver crescent trigger (Photo 3!)
        gcx, gcy = 39.5, 35.5
        for y in range(29, 43):
            for x in range(30, 50):
                dx = (x - gcx) / 9.5
                dy = (y - gcy) / 6.5
                d = sqrt(dx * dx + dy * dy)
                if 0.68 <= d <= 1.02:
                    put(x, y, steel_band(s, slices, y, 29, 42))
        # Bright crescent trigger blade centered inside the guard
        if s in (4, 5, 6, 7):
            for ty in range(31, 40):
                tx = 40 + int(sin((ty - 31) / 8.0 * pi) * 2.5)
                put(tx, ty, ST_SPEC if s == 7 else ST_LIGHT)
                put(tx + 1, ty, ST_BASE)

        # 6. Ergonomic matte black stippled rubber grip (Photo 3!)
        for row_i in range(28):
            y = 20 + row_i
            t = row_i / 27.0
            curve = sin(t * pi * 0.85) * 3.5
            gx0 = int(17 - t * 10 - curve * 0.5)
            gx1 = int(28 - t * 6 - curve * 0.2)
            if row_i < 2:
                gx0 = 18
                gx1 = 27
            # Subtle finger groove on front strap
            if 10 <= row_i <= 14:
                gx1 -= 1
            elif 19 <= row_i <= 23:
                gx1 -= 1
            for x in range(max(3, gx0), min(30, gx1) + 1):
                if s >= 1 and (x == max(3, gx0) or y == 20):
                    put(x, y, GRIP_HI)
                else:
                    put(x, y, grip_tone(s, slices, x, y))
        # Round silver grip medallion (Photo 3)
        if s >= 10:
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    if dx * dx + dy * dy <= 2:
                        put(11 + dx, 39 + dy, ST_SPEC if dx + dy <= 0 else ST_MID)

        # 7. Crisp edge contour on outermost stainless slices for crisp metallic readability
        if s == slices - 1:
            rect(54, 24, 78, 24, ST_DARK)
            rect(32, 31, 52, 31, ST_DARK)
            rect(55, 11, 78, 11, ST_SPEC)

    make_sheet("ui_r8_frame_hd.png", fw, fh, slices, paint)


def build_r8_showcase_cylinder() -> None:
    """High-res 6-chamber fluted stainless cylinder rear face (48x48, 10 slices).
    Matches Photo 1 & 2 with machined concentric brushing, 6 concave flutes,
    dark recessed chambers, and crisp 6-point extractor star + center pin.
    """
    size, slices = 48, 10
    cx = cy = (size - 1) * 0.5
    outer_r = 21.8
    flute_base = 22.4
    bore_orbit = 12.8
    bore_r = 4.95

    def paint(s, put, rect):
        for y in range(size):
            for x in range(size):
                dx = x - cx
                dy = y - cy
                d = sqrt(dx * dx + dy * dy)
                if d > outer_r:
                    continue
                theta = math.atan2(dy, dx) + pi * 0.5
                flute_depth = max(0.0, cos(6.0 * theta - pi)) * (2.5 if s < slices - 1 else 0.9)
                if d > flute_base - flute_depth:
                    continue

                # Central extractor pin & 6-point star (Photo 1!)
                if d < 5.1:
                    if s >= slices - 2:
                        star = 3.5 + 1.55 * max(0.0, cos(6.0 * theta))
                        if d <= 1.5:
                            put(x, y, ST_SPEC if s == slices - 1 else ST_MID)
                        elif d <= star:
                            put(x, y, ST_LIGHT if s == slices - 1 and (dx + dy) < 1.5 else ST_BASE)
                        else:
                            put(x, y, VOID_DARK)
                    else:
                        put(x, y, ST_MID if d < 1.8 else VOID_DARK)
                    continue

                # 6 precision chamber bores
                in_bore = False
                for i in range(6):
                    bang = -pi * 0.5 + i * (2.0 * pi / 6.0)
                    bx = cx + cos(bang) * bore_orbit
                    by = cy + sin(bang) * bore_orbit
                    bd = sqrt((x - bx) ** 2 + (y - by) ** 2)
                    if bd <= bore_r:
                        in_bore = True
                        if s == slices - 1 and bd > bore_r - 1.0:
                            put(x, y, ST_DARK)
                        else:
                            put(x, y, VOID_DARK)
                        break
                if in_bore:
                    continue

                # Brushed radial stainless metallic shading
                if s == 0:
                    put(x, y, ST_OUT)
                elif d > outer_r - 1.3:
                    put(x, y, ST_SPEC if dy < -2 else ST_DARK)
                elif s == slices - 1:
                    spec_band = abs((dx * 0.7 - dy * 0.7)) < 4.5
                    put(x, y, ST_SPEC if spec_band and dy < 4 else (ST_LIGHT if (dx + dy) < 5 else ST_BASE))
                else:
                    put(x, y, ST_LIGHT if s >= 7 and dy < 0 else (ST_BASE if s >= 4 else ST_MID))

    make_sheet("ui_r8_cylinder_hd.png", size, size, slices, paint)


def _draw_rounded_cartridge(put, rect, s: int, slices: int, x0: int, w: int, y_top: int, y_bot: int) -> None:
    """Shared metallic .38 cartridge painter (rounded copper ogive nose + 3-tone brass casing + rim)."""
    h = y_bot - y_top + 1
    nose_h = max(3, int(round(h * 0.36)))
    cx = x0 + (w - 1) * 0.5
    half_w = w * 0.5

    for y in range(y_top, y_bot + 1):
        dy = y - y_top
        if dy < nose_h:
            # Smooth rounded ogive dome profile (parabolic/circular, NEVER flat or pointy!)
            t = (dy + 0.6) / float(nose_h)
            cur_half = half_w * sqrt(max(0.10, min(1.0, 1.0 - (1.0 - t) ** 2.2)))
            rx0 = int(round(cx - cur_half + 0.5))
            rx1 = int(round(cx + cur_half - 0.5))
            for x in range(rx0, rx1 + 1):
                u = (x - cx) / max(0.5, cur_half)
                if s == 0:
                    put(x, y, COPPER_OUT)
                elif u < -0.35:
                    put(x, y, COPPER_SPEC if s >= slices - 2 and dy >= 1 else COPPER_LIGHT)
                elif u < 0.25:
                    put(x, y, COPPER_LIGHT if s >= slices - 1 else COPPER)
                else:
                    put(x, y, COPPER_DK)
        elif dy == h - 1:
            # Distinct rimmed extractor base (Photo 5!)
            for x in range(x0, x0 + w):
                u = (x - cx) / max(0.5, half_w)
                put(x, y, BRASS_OUT if s == 0 else (BRASS_SPEC if u < -0.2 else BRASS_DK))
        elif dy == h - 2:
            # Extractor groove just above rim
            for x in range(x0, x0 + w):
                put(x, y, BRASS_OUT if x in (x0, x0 + w - 1) else BRASS_DK)
        else:
            # Bright 3-tone cylindrical brass casing with vertical specular stripe!
            for x in range(x0, x0 + w):
                u = (x - cx) / max(0.5, half_w)
                if s == 0:
                    put(x, y, BRASS_OUT)
                elif u < -0.45:
                    put(x, y, BRASS_SPEC if s >= slices - 2 else BRASS_LIGHT)
                elif u < -0.05:
                    put(x, y, BRASS_LIGHT)
                elif u < 0.45:
                    put(x, y, BRASS)
                else:
                    put(x, y, BRASS_DK)


def build_ammo_clip_and_loose() -> None:
    # World clip (6x4, 4x2 body, 2 slices)
    def w_clip(s, put, rect):
        rect(1, 2, 4, 2, CLIP_DARK if s == 0 else CLIP_MID)
        if s == 0:
            rect(1, 1, 4, 1, BRASS_DK)
        else:
            put(1, 1, COPPER)
            put(2, 1, BRASS_LIGHT)
            put(3, 1, COPPER)
            put(4, 1, BRASS_LIGHT)
    make_sheet("prop_ammo_box.png", 6, 4, 2, w_clip)

    # HD Inventory 6-round black polymer clip (20x14, 18x12 body, 4 slices — matches Photo 4!)
    def hd_clip(s, put, rect):
        slices = 4
        # Matte black polymer retaining bar along bottom
        rect(1, 10, 18, 12, CLIP_DARK if s == 0 else CLIP_MID)
        if s == 3:
            rect(1, 10, 18, 10, CLIP_EDGE)
            for cx in range(2, 19, 3):
                put(cx, 11, CLIP_DARK)
        # 6 side-by-side rounded metallic .38 cartridges
        for i in range(6):
            _draw_rounded_cartridge(put, rect, s, slices, 1 + i * 3, 2, 1, 10)
    make_sheet("ui_item_ammo_box_hd.png", 20, 14, 4, hd_clip)

    # World loose ammo (4x4, 2x1 body, 1 slice)
    make_sheet("prop_ammo.png", 4, 4, 1, lambda s, put, rect: (
        put(1, 1, BRASS_SPEC), put(2, 1, COPPER_LIGHT),
    ))

    # HD Inventory loose ammo (8x16, 6x14 body, 6 slices — larger, rounded ogive tip, rich metal!)
    def hd_ammo(s, put, rect):
        slices = 6
        x0 = 2 if s in (0, slices - 1) else 1
        w = 4 if s in (0, slices - 1) else 6
        _draw_rounded_cartridge(put, rect, s, slices, x0, w, 1, 14)
    make_sheet("ui_item_ammo_hd.png", 8, 16, 6, hd_ammo)


if __name__ == "__main__":
    build_revolver_world()
    build_revolver_inventory_hd()
    build_r8_showcase_frame()
    build_r8_showcase_cylinder()
    build_ammo_clip_and_loose()
