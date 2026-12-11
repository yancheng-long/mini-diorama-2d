import math
import os
import random
from PIL import Image

ROOT = r"C:\Users\admin\.gemini\antigravity\scratch\mini-diorama-2d"
OUT = os.path.join(ROOT, "assets", "sprites", "ground_district.png")

W, H = 1440, 960
HALF_W, HALF_H = 720, 480
ROAD_HALF = 56
CURB_W = 4
SIDEWALK_OUT = 86


def c8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ (x * y * 1274126177)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def build_pavement():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    px = img.load()

    # Pre-bake subtle manhole centers along the 4 road arms
    manholes = [
        (0, -142), (0, 142), (-148, 0), (148, 0),
        (0, -320), (0, 320), (-320, 0), (320, 0),
    ]
    # Curbside storm drain grates
    drains = [
        (-53, -110), (52, -110), (-53, 110), (52, 110),
        (-110, -53), (-110, 52), (110, -53), (110, 52),
        (-53, -260), (52, -260), (-260, -53), (260, 52),
    ]

    for py in range(H):
        wy = py - HALF_H
        ay = abs(wy)
        for px_i in range(W):
            wx = px_i - HALF_W
            ax = abs(wx)

            in_road_x = (ax <= ROAD_HALF)
            in_road_y = (ay <= ROAD_HALF)
            in_road = in_road_x or in_road_y

            h_grain = hash2(px_i, py)
            h_coarse = hash2(px_i // 3, py // 3)
            grain = (h_grain - 0.5) * 10.0 + (h_coarse - 0.5) * 8.0

            if in_road:
                # 1. Weathered Shanghai/Yongjia Rd dark-slate asphalt
                r, g, b = 60.0 + grain, 63.0 + grain, 68.0 + grain

                # Subtle darker twin tire-wear tracks in each lane (offset ~26u from center)
                if in_road_x and not in_road_y:
                    t_dist = min(abs(ax - 20), abs(ax - 36))
                    if t_dist <= 5:
                        wear = (1.0 - t_dist / 5.0) * 6.5
                        r -= wear; g -= wear; b -= wear
                elif in_road_y and not in_road_x:
                    t_dist = min(abs(ay - 20), abs(ay - 36))
                    if t_dist <= 5:
                        wear = (1.0 - t_dist / 5.0) * 6.5
                        r -= wear; g -= wear; b -= wear

                # Gutter shadow right beside granite curb (2px dark strip)
                on_gutter = (in_road_x and not in_road_y and ax >= ROAD_HALF - 2) or (in_road_y and not in_road_x and ay >= ROAD_HALF - 2)
                if on_gutter:
                    r -= 14.0; g -= 14.0; b -= 12.0

                # Subtle fine tarmac crack lines
                crack_v = math.sin(wx * 0.045 + math.sin(wy * 0.03) * 2.2) + math.cos(wy * 0.052 + math.sin(wx * 0.025) * 1.8)
                if abs(crack_v) < 0.018 and h_coarse > 0.52:
                    r -= 12.0; g -= 12.0; b -= 11.0

                # Weathered dashed yellow center line (Yongjia Rd signature, stops before crosswalks!)
                paint_wear = h_grain * 0.25 + h_coarse * 0.75
                if in_road_x and not in_road_y and ay >= 86 and ax <= 1:
                    if ((wy + 480) % 34) < 18 and paint_wear > 0.22:
                        r, g, b = 178.0 + grain * 0.5, 144.0 + grain * 0.5, 56.0 + grain * 0.3
                elif in_road_y and not in_road_x and ax >= 86 and ay <= 1:
                    if ((wx + 480) % 34) < 18 and paint_wear > 0.22:
                        r, g, b = 178.0 + grain * 0.5, 144.0 + grain * 0.5, 56.0 + grain * 0.3

                # Worn white zebra crosswalks (58..76 from center) & stop line (81..82)
                if in_road_x and not in_road_y:
                    if 58 <= ay <= 76 and ax <= 48 and ((wx + 480) % 12) < 6 and paint_wear > 0.18:
                        r, g, b = 186.0 + grain * 0.5, 184.0 + grain * 0.5, 178.0 + grain * 0.5
                    elif 81 <= ay <= 82 and ax <= 52 and paint_wear > 0.24:
                        r, g, b = 174.0, 172.0, 166.0
                elif in_road_y and not in_road_x:
                    if 58 <= ax <= 76 and ay <= 48 and ((wy + 480) % 12) < 6 and paint_wear > 0.18:
                        r, g, b = 186.0 + grain * 0.5, 184.0 + grain * 0.5, 178.0 + grain * 0.5
                    elif 81 <= ax <= 82 and ay <= 52 and paint_wear > 0.24:
                        r, g, b = 174.0, 172.0, 166.0

                px[px_i, py] = (c8(r), c8(g), c8(b), 255)
            else:
                # 2. Granite Curb + Shanghai Stone-Tiled Sidewalks + Courtyard Concrete
                near_road_d = min(ax - ROAD_HALF if ay <= SIDEWALK_OUT else 999,
                                  ay - ROAD_HALF if ax <= SIDEWALK_OUT else 999)
                # Corner curb radius near intersection
                if ax > ROAD_HALF and ay > ROAD_HALF and ax <= SIDEWALK_OUT and ay <= SIDEWALK_OUT:
                    near_road_d = min(ax - ROAD_HALF, ay - ROAD_HALF)

                if near_road_d <= CURB_W:
                    # Bevelled granite curb blocks (joint every 14px)
                    joint = ((wx + wy) % 14 == 0)
                    top_hi = 10.0 if near_road_d == 1 else (0.0 if near_road_d < CURB_W else -8.0)
                    c_base = 140.0 + top_hi + grain * 0.6 - (18.0 if joint else 0.0)
                    px[px_i, py] = (c8(c_base), c8(c_base - 1.0), c8(c_base - 4.0), 255)
                elif ax <= SIDEWALK_OUT or ay <= SIDEWALK_OUT:
                    # Shanghai stone-tiled sidewalk slabs (12x12 staggered tiles with subtle per-tile tint & grime seams)
                    tx = (px_i + (6 if (py // 12) % 2 == 1 else 0)) // 12
                    ty = py // 12
                    tile_v = (hash2(tx + 91, ty + 37) - 0.5) * 14.0
                    is_seam = ((px_i + (6 if (py // 12) % 2 == 1 else 0)) % 12 == 0) or (py % 12 == 0)
                    r = 126.0 + tile_v + grain * 0.55
                    g = 124.0 + tile_v + grain * 0.55
                    b = 119.0 + tile_v + grain * 0.55
                    if is_seam:
                        r -= 16.0; g -= 15.0; b -= 14.0
                        # Occasional subtle moss/grime speckle in shady sidewalk joints
                        if h_coarse > 0.78:
                            g += 4.0; r -= 3.0; b -= 4.0
                    px[px_i, py] = (c8(r), c8(g), c8(b), 255)
                else:
                    # Weathered residential courtyard concrete slabs (24x24 expansion joints)
                    bx = px_i // 24
                    by = py // 24
                    slab_v = (hash2(bx + 17, by + 53) - 0.5) * 10.0
                    is_joint = (px_i % 24 == 0) or (py % 24 == 0)
                    r = 114.0 + slab_v + grain * 0.65
                    g = 113.0 + slab_v + grain * 0.65
                    b = 108.0 + slab_v + grain * 0.65
                    if is_joint:
                        r -= 12.0; g -= 12.0; b -= 11.0
                    px[px_i, py] = (c8(r), c8(g), c8(b), 255)

    # Stamp crisp circular cast-iron road manholes
    for mx, my in manholes:
        cx, cy = mx + HALF_W, my + HALF_H
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                d = math.hypot(dx, dy)
                if d <= 4.6:
                    ring = (d >= 3.5)
                    pat = ((dx + dy) % 2 == 0)
                    v = 44 if ring else (66 if pat else 54)
                    px[cx + dx, cy + dy] = (v, v + 1, v + 3, 255)

    # Stamp curbside iron storm drain grates
    for dx0, dy0 in drains:
        cx, cy = dx0 + HALF_W, dy0 + HALF_H
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                bar = (dx % 2 == 0) or (abs(dy) == 2)
                v = 56 if bar else 28
                px[cx + dx, cy + dy] = (v, v + 2, v + 4, 255)

    img.save(OUT, optimize=True)
    print(f"Crafted Yongjia Old Street 1:1 pavement prototype -> {OUT} ({W}x{H})")


if __name__ == "__main__":
    build_pavement()
