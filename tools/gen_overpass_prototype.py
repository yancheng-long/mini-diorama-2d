import math
import os
from PIL import Image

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


def hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ (x * y * 1274126177)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def gen_overpass_pier_hd():
    # Ref: 1990s Shanghai Yan'an Rd raw-concrete Y-pier (30x30, 45 slices = 38.25 Z, clears 32 Z RV comfortably!)
    sw, sh_h, slices = 30, 30, 45
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 14.5, 14.5
    for s in range(slices):
        ox = s * sw
        sf = s / (slices - 1)
        zk = 0.72 + sf * 0.34
        if s <= 4:
            for y in range(4, 26):
                for x in range(4, 26):
                    if abs(x - cx) + abs(y - cy) <= 14.5:
                        grime = 0.84 if s <= 1 else 0.96
                        n = 0.94 + 0.10 * hash2(x, y + s * 7)
                        px[ox + x, y] = sh((112, 114, 118), zk * grime * n)
        elif s <= 33:
            seam = 0.86 if (s % 7 == 0) else 1.0
            for y in range(sh_h):
                for x in range(sw):
                    if math.hypot(x - cx, y - cy) <= 7.2:
                        n = 0.94 + 0.10 * hash2(x, y + s * 5)
                        px[ox + x, y] = sh((132, 134, 138), zk * seam * n)
        elif s <= 42:
            flare = int((s - 33) * 0.95)
            y0 = max(1, 8 - flare)
            y1 = min(29, 22 + flare)
            for y in range(y0, y1):
                for x in range(7, 23):
                    edge = 1.06 if (y == y0 or y == y1 - 1) else 1.0
                    n = 0.95 + 0.08 * hash2(x, y + s * 3)
                    px[ox + x, y] = sh((138, 140, 144), zk * edge * n)
        else:
            for by in [4, 21]:
                fill(px, ox, 9, by, 21, by + 5, sh((58, 62, 68), zk))
    img.save(os.path.join(SPRITES, "env_overpass_pier_hd.png"))


def gen_overpass_deck_hd():
    # Full 2-lane width matching existing street (112u asphalt + 3u barriers each side = 118u total!), 96x118, 13 slices!
    # - s=0..4: Prestressed concrete box girder underside with cantilever wings
    # - s=5..6: Granular weathered asphalt (112u wide -> easily fits 2 RVs/cars passing!) + double yellow center + dashed white lanes
    # - s=7..9: Curved concrete New Jersey crash barriers
    # - s=10..12: Pale sage-green corrugated metallic sound barriers + steel H-posts every 16px!
    sw, sh_h, slices = 96, 118, 13
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    cy_mid = sh_h * 0.5  # 59.0
    for s in range(slices):
        ox = s * sw
        zk = 0.76 + (s / (slices - 1)) * 0.30
        if s <= 4:
            inset = max(3, 18 - s * 4)
            for y in range(inset, sh_h - inset):
                for x in range(sw):
                    seam = 0.88 if (x == 0 or x == sw - 1) else 1.0
                    n = 0.95 + 0.08 * hash2(x, y + s * 11)
                    px[ox + x, y] = sh((118, 120, 124), zk * seam * n)
        elif s <= 6:
            for y in range(1, sh_h - 1):
                for x in range(sw):
                    n = (hash2(x, y) - 0.5) * 10.0
                    if x == 0 or x == sw - 1:
                        px[ox + x, y] = sh((84, 88, 94), zk)
                        continue
                    if y < 5 or y >= sh_h - 5:
                        px[ox + x, y] = sh((146, 148, 152), zk)
                    elif abs(y - (cy_mid - 1.5)) <= 0.6 or abs(y - (cy_mid + 1.5)) <= 0.6:
                        px[ox + x, y] = sh((184, 150, 56), zk)
                    elif (y == 31 or y == 86) and (x % 22 < 11):
                        px[ox + x, y] = sh((192, 194, 196), zk)
                    else:
                        ay = abs(y - cy_mid)
                        wear = 5.5 if (abs(ay - 20) <= 3 or abs(ay - 36) <= 3) else 0.0
                        px[ox + x, y] = (c8(60 + n - wear), c8(63 + n - wear), c8(68 + n - wear), 255)
        elif s <= 9:
            thick = 4 if s == 7 else 3
            for x in range(sw):
                joint = 0.88 if (x % 24 == 0) else 1.0
                for y in list(range(1, 1 + thick)) + list(range(sh_h - 1 - thick, sh_h - 1)):
                    hi = 1.08 if s == 9 else 1.0
                    px[ox + x, y] = sh((154, 156, 160), zk * joint * hi)
        else:
            for x in range(sw):
                is_post = (x % 16 == 0)
                col = (94, 102, 106) if is_post else ((142, 166, 152) if (x % 2 == 0) else (128, 152, 138))
                for y in [1, 2, sh_h - 3, sh_h - 2]:
                    px[ox + x, y] = sh(col, zk)
    img.save(os.path.join(SPRITES, "env_overpass_deck_hd.png"))


def gen_overpass_ramp_part(filename: str, tier_idx: int):
    # Ultra-gentle half-slope 4.9-degree sloped concrete viaduct ramp (5 segments x 96u = 480u run for 43.2 Z rise!)
    # Full 2-lane width: 96x118, 10 slices per segment (~8.5 Z rise per segment -> 42.5 Z seamless flush join!)
    sw, sh_h, slices = 96, 118, 10
    img = Image.new("RGBA", (sw * slices, sh_h), (0, 0, 0, 0))
    px = img.load()
    cy_mid = sh_h * 0.5
    for s in range(slices):
        ox = s * sw
        sf = s / (slices - 1)
        zk = 0.72 + tier_idx * 0.05 + sf * 0.14
        x_surf = int(round(sf * (sw - 10)))
        for x in range(x_surf, sw):
            on_road_top = (x < x_surf + 14)
            for y in range(1, sh_h - 1):
                is_wall = (y < 4 or y >= sh_h - 4)
                if is_wall:
                    joint = 0.88 if (x % 24 == 0) else 1.0
                    px[ox + x, y] = sh((152, 154, 158), zk * joint)
                elif on_road_top:
                    n = (hash2(x, y) - 0.5) * 9.0
                    if abs(y - (cy_mid - 1.5)) <= 0.6 or abs(y - (cy_mid + 1.5)) <= 0.6:
                        px[ox + x, y] = sh((184, 150, 56), zk)
                    elif (y == 31 or y == 86) and (x % 22 < 11):
                        px[ox + x, y] = sh((192, 194, 196), zk)
                    else:
                        px[ox + x, y] = (c8(62 + n), c8(65 + n), c8(70 + n), 255)
                else:
                    if y < 7 or y >= sh_h - 7 or x >= sw - 2:
                        px[ox + x, y] = sh((120, 122, 126), zk * 0.94)
        # Raised concrete side crash parapet leading smoothly ahead of the gentle slope
        wall_x0 = max(0, x_surf - 24)
        for x in range(wall_x0, x_surf):
            joint = 0.88 if (x % 24 == 0) else 1.0
            for y in [1, 2, 3, sh_h - 4, sh_h - 3, sh_h - 2]:
                px[ox + x, y] = sh((154, 156, 160), zk * joint)
    img.save(os.path.join(SPRITES, filename))


if __name__ == "__main__":
    gen_overpass_pier_hd()
    gen_overpass_deck_hd()
    gen_overpass_ramp_part("env_overpass_ramp_low.png", 0)
    gen_overpass_ramp_part("env_overpass_ramp_mid.png", 2)
    gen_overpass_ramp_part("env_overpass_ramp_high.png", 4)
    print("Generated wide 118u 2-lane overpass deck, piers & 5-part ultra-gentle 4.9-deg ramps!")
