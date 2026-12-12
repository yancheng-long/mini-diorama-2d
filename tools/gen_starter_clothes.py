"""Generate realistic soft-fabric dual-scale sprite stacks for the 4 starter clothing items.
Proportional to player (12x12x24) in world view & water bottle in 3x HD backpack view.
Pure stdlib PNG writer.
"""
import math
import os
import struct
import zlib

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(__file__)), "assets", "sprites")
os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(round(v))))


def mix(c1, c2, t):
    return tuple(clamp(c1[i] + (c2[i] - c1[i]) * t) for i in range(4))


def new_buf(w, h):
    return [[(0, 0, 0, 0) for _ in range(w)] for _ in range(h)]


def put(buf, x, y, col):
    if col[3] <= 0:
        return
    h, w = len(buf), len(buf[0])
    ix, iy = int(x), int(y)
    if 0 <= ix < w and 0 <= iy < h:
        buf[iy][ix] = col


def fill_rrect(buf, x0, y0, x1, y1, r, col):
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            dx = max(x0 + r - x, 0, x - (x1 - r))
            dy = max(y0 + r - y, 0, y - (y1 - r))
            if dx * dx + dy * dy <= r * r + 0.25:
                put(buf, x, y, col)


def fill_ellipse(buf, cx, cy, rx, ry, col):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if ((x - cx) / max(rx, 0.1)) ** 2 + ((y - cy) / max(ry, 0.1)) ** 2 <= 1.0:
                put(buf, x, y, col)


def apply_soft_fabric_shading(buf, layer_t):
    """Gentle directional fold shading with soft rounded edges (no harsh metallic rims!)."""
    h, w = len(buf), len(buf[0])
    out = [row[:] for row in buf]
    base_k = 0.78 + 0.26 * layer_t
    for y in range(h):
        for x in range(w):
            c = buf[y][x]
            if c[3] == 0:
                continue
            r, g, b, a = c
            # Subtle woven cotton/twill micro-grain (very gentle, never noisy!)
            weave = 1.0 + (0.035 if ((x + y) % 2 == 0) else -0.025)
            k = base_k * weave
            if y == 0 or buf[y - 1][x][3] == 0:
                k *= 1.06
            elif y == h - 1 or buf[y + 1][x][3] == 0:
                k *= 0.86
            out[y][x] = (clamp(r * k), clamp(g * k), clamp(b * k), a)
    return out


def write_strip(filename, slices):
    n = len(slices)
    h = len(slices[0])
    w = len(slices[0][0])
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for s in slices:
            for x in range(w):
                raw.extend(s[y][x])

    def chunk(tag, data):
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w * n, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(os.path.join(OUT_DIR, filename), "wb") as f:
        f.write(png)
    print(f"wrote {filename}: {w*n}x{h} ({n} slices of {w}x{h})")


# 1. CAP_BLACK (黑色鸭舌帽)
def draw_cap(w, h, n):
    c_dark = (30, 32, 36, 255)
    c_mid = (46, 50, 56, 255)
    c_hi = (76, 82, 92, 255)
    seam = (26, 28, 32, 255)
    btn = (92, 96, 104, 255)
    slices = []
    for i in range(n):
        t = i / max(1, n - 1)
        b = new_buf(w, h)
        cx, cy = w * 0.5, h * 0.44
        # Curved front visor brim (lower layers only!)
        if t <= 0.42:
            fill_ellipse(b, cx, h * 0.68, w * 0.34, h * 0.22, c_dark if i == 0 else c_mid)
            if i == int(n * 0.35):
                fill_ellipse(b, cx, h * 0.72, w * 0.26, h * 0.14, c_hi)
        # Domed cotton twill crown shrinking softly upward
        crown_k = math.sqrt(max(0.08, 1.0 - (t * 0.92) ** 2))
        rx = w * 0.36 * crown_k
        ry = h * 0.34 * crown_k
        col = c_dark if i == 0 else (c_hi if i == n - 1 else c_mid)
        fill_ellipse(b, cx, cy, max(1.2, rx), max(1.2, ry), col)
        # Subtle 6-panel stitched seam ribs on upper crown
        if i >= n // 2 and w >= 20:
            for ang in (0.0, math.pi / 3, 2 * math.pi / 3, math.pi, 4 * math.pi / 3, 5 * math.pi / 3):
                for s in range(1, int(max(rx, ry))):
                    px = cx + math.cos(ang) * s * 0.9
                    py = cy + math.sin(ang) * s * 0.9
                    put(b, px, py, seam)
        # Top covered button
        if i >= n - 2:
            fill_ellipse(b, cx, cy, max(1.0, w * 0.06), max(1.0, h * 0.06), btn)
        slices.append(apply_soft_fabric_shading(b, t))
    return slices


# 2. SHIRT_RED (暗红格子衬衫 — softly folded flannel matching player's red outfit!)
def draw_shirt(w, h, n):
    red_d = (86, 26, 28, 255)
    red_m = (138, 42, 42, 255)
    red_hi = (176, 64, 58, 255)
    plaid_d = (48, 22, 24, 255)
    plaid_c = (196, 174, 152, 255)
    btn = (224, 214, 194, 255)
    slices = []
    for i in range(n):
        t = i / max(1, n - 1)
        b = new_buf(w, h)
        mx = int(w * 0.14)
        my = int(h * 0.12)
        x0, x1 = mx, w - 1 - mx
        y0, y1 = my, h - 1 - my
        # Softly rounded folded torso body with slight cushion swell in middle layers
        swell = math.sin(t * math.pi) * (w * 0.03)
        r = max(2, int(min(w, h) * 0.14))
        fill_rrect(b, x0 - swell, y0, x1 + swell, y1, r, red_d if i == 0 else red_m)
        # Subtle folded sleeves tucked gently behind/beside body
        if i <= int(n * 0.65):
            sl_w = max(2, int(w * 0.14))
            fill_rrect(b, max(0, x0 - sl_w), y0 + int(h * 0.14), x0 + 2, y1 - int(h * 0.16), r, red_d)
            fill_rrect(b, x1 - 2, y0 + int(h * 0.14), min(w - 1, x1 + sl_w), y1 - int(h * 0.16), r, red_d)
        # Woven flannel plaid grid on top surface!
        if i >= int(n * 0.45):
            step = max(4, int(w * 0.16))
            for y in range(int(y0), int(y1) + 1):
                for x in range(int(x0), int(x1) + 1):
                    if b[y][x][3] == 0:
                        continue
                    gx = (x - x0) % step
                    gy = (y - y0) % step
                    if gx == 0 or gy == 0:
                        b[y][x] = plaid_d
                    elif (gx == step // 2 or gy == step // 2) and i >= n - 2:
                        b[y][x] = mix(red_m, plaid_c, 0.36)
                    elif i == n - 1:
                        b[y][x] = mix(b[y][x], red_hi, 0.25)
        # Open folded shirt collar + tiny pearl buttons on top layer
        if i >= n - 2 and w >= 24:
            cx = (x0 + x1) * 0.5
            fill_ellipse(b, cx, y0 + h * 0.14, w * 0.15, h * 0.10, red_d)
            fill_ellipse(b, cx, y0 + h * 0.13, w * 0.08, h * 0.06, (38, 22, 22, 255))
            # Center placket & buttons
            for by in range(int(y0 + h * 0.26), int(y1 - h * 0.10), max(4, int(h * 0.22))):
                put(b, cx, by, btn)
        slices.append(apply_soft_fabric_shading(b, t))
    return slices


# 3. PANTS_DENIM (深蓝磨损牛仔裤 — softly folded indigo jeans!)
def draw_pants(w, h, n):
    den_d = (36, 52, 74, 255)
    den_m = (54, 78, 108, 255)
    den_hi = (98, 124, 154, 255)
    stitch = (186, 146, 86, 255)
    btn = (196, 162, 92, 255)
    slices = []
    for i in range(n):
        t = i / max(1, n - 1)
        b = new_buf(w, h)
        mx = int(w * 0.16)
        my = int(h * 0.12)
        x0, x1 = mx, w - 1 - mx
        y0, y1 = my, h - 1 - my
        swell = math.sin(t * math.pi) * (w * 0.025)
        r = max(2, int(min(w, h) * 0.12))
        col = den_d if i == 0 else den_m
        fill_rrect(b, x0 - swell, y0, x1 + swell, y1, r, col)
        # Soft folded waist edge + faded thigh wash
        if i >= n - 2:
            cx = (x0 + x1) * 0.5
            # Gentle stone-wash highlight across center
            fill_ellipse(b, cx, y0 + (y1 - y0) * 0.56, (x1 - x0) * 0.34, (y1 - y0) * 0.22, mix(den_m, den_hi, 0.52))
            # Center fold crease separating the two folded legs
            for y in range(int(y0 + 3), int(y1 - 2)):
                put(b, cx, y, den_d)
            # Waistband + brass button + tan stitching
            for x in range(int(x0 + 2), int(x1 - 1)):
                put(b, x, y0 + 2, stitch if x % 3 == 0 else den_d)
                put(b, x, y1 - 2, stitch if x % 3 == 0 else den_d)
            put(b, cx, y0 + 4, btn)
        slices.append(apply_soft_fabric_shading(b, t))
    return slices


# 4. SHOES_SNEAKER (软底运动跑鞋 — clean pair of vintage slate/cream canvas sneakers!)
def draw_sneakers(w, h, n):
    sole_d = (146, 140, 128, 255)
    sole_m = (224, 218, 204, 255)
    up_d = (56, 62, 72, 255)
    up_m = (88, 96, 110, 255)
    up_hi = (132, 142, 158, 255)
    lace = (236, 232, 224, 255)
    slices = []
    for i in range(n):
        t = i / max(1, n - 1)
        b = new_buf(w, h)
        # Draw left & right sneaker slightly offset for natural lived-in charm!
        for sx_f, sy_f in [(0.31, 0.48), (0.69, 0.54)]:
            cx = w * sx_f
            cy = h * sy_f
            rx = w * 0.145
            ry = h * 0.34
            if t <= 0.30:
                # Off-white rubber sole
                fill_ellipse(b, cx, cy, rx, ry, sole_d if i == 0 else sole_m)
            else:
                # Canvas upper body tapering slightly upward
                uk = 1.0 - (t - 0.30) * 0.22
                fill_ellipse(b, cx, cy + ry * 0.04, rx * uk, ry * 0.90 * uk, up_d if t < 0.45 else up_m)
                # Cream rounded rubber toe cap
                fill_ellipse(b, cx, cy + ry * 0.56, rx * 0.84 * uk, ry * 0.24 * uk, sole_m)
                # Dark ankle collar opening
                if i >= n - 2:
                    fill_ellipse(b, cx, cy - ry * 0.44, rx * 0.58, ry * 0.28, (28, 30, 36, 255))
                    # Crisp criss-cross white laces
                    for ly in (-0.05, 0.12, 0.28):
                        for lx in range(int(cx - rx * 0.42), int(cx + rx * 0.42) + 1):
                            put(b, lx, cy + ry * ly, lace)
                    put(b, cx - rx * 0.2, cy + ry * 0.45, up_hi)
        slices.append(apply_soft_fabric_shading(b, t))
    return slices


def main():
    specs = [
        ("cap_black",     (10, 10, 4), (28, 26, 10), draw_cap),
        ("shirt_red",     (14, 12, 4), (40, 34, 10), draw_shirt),
        ("pants_denim",   (12, 12, 3), (36, 34, 9),  draw_pants),
        ("shoes_sneaker", (10, 10, 3), (30, 24, 9),  draw_sneakers),
    ]
    for item_id, world_d, hd_d, fn in specs:
        write_strip(f"prop_{item_id}.png", fn(*world_d))
        write_strip(f"ui_item_{item_id}_hd.png", fn(*hd_d))


if __name__ == "__main__":
    main()
