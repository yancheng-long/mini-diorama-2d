import math
import os
import random
import struct
import wave
from PIL import Image

ROOT = r"C:\Users\admin\.gemini\antigravity\scratch\mini-diorama-2d"
SPRITES = os.path.join(ROOT, "assets", "sprites")
AUDIO = os.path.join(ROOT, "assets", "audio")


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade(rgb, k: float):
    return (clamp_u8(rgb[0] * k), clamp_u8(rgb[1] * k), clamp_u8(rgb[2] * k), 255)


def gen_prop_lockpick():
    # 1:1 world-scale miniature lockpick (6x4, 3 slices)
    sw, sh, slices = 6, 4, 3
    img = Image.new("RGBA", (sw * slices, sh), (0, 0, 0, 0))
    px = img.load()
    for s in range(slices):
        ox = s * sw
        k = 0.85 + s * 0.12
        # Steel handle (x=0..2, y=1..2) + slender hook tip (x=3..5, y=1)
        for x in range(0, 3):
            for y in range(1, 3):
                px[ox + x, y] = shade((118, 126, 134), k)
        if s == 1:
            for x in range(3, 6):
                px[ox + x, 1] = shade((184, 194, 204), 1.05)
            px[ox + 5, 2] = shade((196, 206, 214), 1.08)
    img.save(os.path.join(SPRITES, "prop_lockpick.png"))


def gen_ui_lockpick_hd():
    # 3x HD side-view steel lockpick (30x12, 8 slices): knurled dark-steel handle + tapered shank + curved hook tip
    sw, sh, slices = 30, 12, 8
    img = Image.new("RGBA", (sw * slices, sh), (0, 0, 0, 0))
    px = img.load()
    for s in range(slices):
        ox = s * sw
        # Vertical profile: thickest in middle slices (2..5)
        k_z = 0.78 + (s / (slices - 1)) * 0.34
        # Handle: x=2..12, rounded cylindrical grip
        if 1 <= s <= 6:
            y0 = 3 if (s == 1 or s == 6) else 2
            y1 = 8 if (s == 1 or s == 6) else 9
            for x in range(2, 13):
                for y in range(y0, y1 + 1):
                    knurl = 0.86 if ((x + y) % 2 == 0 and 3 <= x <= 11) else 1.02
                    edge_k = 1.12 if y == y0 else (0.76 if y == y1 else 1.0)
                    base = (72, 78, 86) if x < 12 else (142, 148, 156)  # brass/steel collar at x=12
                    if x == 12:
                        base = (182, 152, 88)
                    px[ox + x, y] = shade(base, k_z * knurl * edge_k)
        # Tapered steel shaft + hook tip: thin flat blade in middle slices (3..4)
        if 3 <= s <= 4:
            for x in range(13, 27):
                thick = 2 if x < 19 else 1
                for dy in range(thick):
                    y = 5 + dy
                    metal = (196, 206, 216) if (s == 4 and dy == 0) else (150, 160, 172)
                    px[ox + x, y] = shade(metal, 0.94 + (x - 13) * 0.012)
            # Signature curved hook tip (x=25..28, y=2..5)
            hook_pts = [(25, 4), (26, 3), (27, 2), (28, 3), (28, 4), (27, 5)]
            for hx, hy in hook_pts:
                px[ox + hx, hy] = shade((212, 222, 232), 1.0 if s == 4 else 0.84)
    img.save(os.path.join(SPRITES, "ui_item_lockpick_hd.png"))


def gen_ui_lock_keyhole_hd():
    # Directly modeled after Ref Image 1:
    # Circular gunmetal steel bezel + white/silver ring + warm brushed brass cylinder + upper pin dimple + crescent C-slot!
    sw, sh, slices = 52, 52, 14
    cx, cy = 25.5, 25.5
    img = Image.new("RGBA", (sw * slices, sh), (0, 0, 0, 0))
    px = img.load()
    for s in range(slices):
        ox = s * sw
        sf = s / (slices - 1)
        # Beveled outer cylinder radius tapers slightly toward front face (s=13)
        outer_r = 24.2 - max(0.0, (sf - 0.65) * 4.5)
        for y in range(sh):
            for x in range(sw):
                dx = x - cx
                dy = y - cy
                r = math.hypot(dx, dy)
                if r > outer_r:
                    continue
                ang = math.atan2(dy, dx)
                # Brushed directional metallic sheen
                sheen = 0.92 + 0.14 * math.cos(ang + 0.85) + 0.06 * math.sin(ang * 3.0)
                z_lit = 0.72 + sf * 0.34

                # Recessed crescent/C-shaped keyhole slot at center-lower (carved through top 10 slices!)
                in_slot = False
                if s >= 4:
                    # Curved crescent slot matching Ref 1
                    sdx = x - 25.5
                    sdy = y - 27.5
                    sr = math.hypot(sdx, sdy * 1.15)
                    if 2.2 <= sr <= 5.2 and sdy >= -0.6 and abs(sdx) <= 5.4:
                        in_slot = True
                    # Small center tooth notch pointing down into the crescent
                    if abs(sdx) <= 1.2 and 0.0 <= sdy <= 3.2:
                        in_slot = True
                    # Upper pin dimple at (25.5, 13.5)
                    if s >= 9 and math.hypot(x - 25.5, y - 13.5) <= 2.3:
                        in_slot = True

                if in_slot:
                    depth_k = 0.18 + (s - 4) * 0.02
                    px[ox + x, y] = (clamp_u8(24 * depth_k), clamp_u8(20 * depth_k), clamp_u8(18 * depth_k), 255)
                    continue

                if s < 9:
                    # Deep dark gunmetal cylinder housing body
                    col = (44, 48, 54) if r > 19.0 else (150, 126, 70)
                    px[ox + x, y] = shade(col, z_lit * sheen)
                else:
                    # Front face layers (slices 9..13)
                    if r > 19.6:
                        # Dark gunmetal outer bezel
                        bevel = 1.14 if (r < 21.2 and s >= 12) else 0.94
                        px[ox + x, y] = shade((46, 50, 56), z_lit * sheen * bevel)
                    elif r > 17.5:
                        # Crisp white/silver collar ring (Ref 1 signature!)
                        px[ox + x, y] = shade((218, 222, 228), z_lit * (0.94 + 0.08 * math.cos(ang + 0.8)))
                    else:
                        # Warm brushed brass cylinder face + inner rotating plug seam at r=9.2
                        brass = (214, 180, 102)
                        if abs(r - 9.2) < 0.75 and s >= 12:
                            brass = (132, 104, 52)
                        elif r < 9.2:
                            # Slightly brighter brushed radial inner core
                            brass = (224, 192, 114)
                        px[ox + x, y] = shade(brass, z_lit * sheen)
    img.save(os.path.join(SPRITES, "ui_lock_keyhole_hd.png"))


def gen_ui_lock_body_hd():
    # Directly modeled after Ref Image 2 & 3:
    # Classic 80s Chinese anti-theft surface rim-lock (74x48, 14 slices):
    # Weathered hammered copper-bronze housing, dark steel mounting plate, protruding center cylinder & upper-right thumb-turn!
    sw, sh, slices = 74, 48, 14
    img = Image.new("RGBA", (sw * slices, sh), (0, 0, 0, 0))
    px = img.load()
    for s in range(slices):
        ox = s * sw
        sf = s / (slices - 1)
        z_lit = 0.70 + sf * 0.36
        # Back steel mounting flange (slices 0..2, slightly extends left x=2..12)
        if s <= 2:
            for y in range(6, 42):
                for x in range(3, 14):
                    if math.hypot(x - 7, y - 12) < 1.8 or math.hypot(x - 7, y - 36) < 1.8:
                        continue
                    px[ox + x, y] = shade((58, 62, 68), z_lit)

        # Main rectangular rounded lock body (x=10..69, y=5..42, slices 0..9)
        if s <= 9:
            pad = 1 if s == 9 else 0
            x0, x1 = 10 + pad, 69 - pad
            y0, y1 = 5 + pad, 42 - pad
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    # Rounded corners
                    if (x < x0 + 3 and y < y0 + 3) or (x > x1 - 3 and y < y0 + 3) or (x < x0 + 3 and y > y1 - 3) or (x > x1 - 3 and y > y1 - 3):
                        continue
                    # Screw holes near top/bottom edge on top face
                    if s >= 7 and ((abs(x - 24) <= 2 and (abs(y - 8) <= 1 or abs(y - 39) <= 1)) or (abs(x - 62) <= 2 and (abs(y - 8) <= 1 or abs(y - 39) <= 1))):
                        px[ox + x, y] = (24, 20, 18, 255)
                        continue
                    # Recessed bolt exit bay on left wall (x=10..13)
                    if x <= 13 and 10 <= y <= 37 and 2 <= s <= 7:
                        px[ox + x, y] = (28, 26, 26, 255)
                        continue
                    # Weathered copper-bronze hammered dimple pattern (Ref 2!)
                    is_rim = (x <= x0 + 2 or x >= x1 - 2 or y <= y0 + 2 or y >= y1 - 2)
                    if is_rim:
                        col = (146, 86, 62) if y <= y0 + 2 else (118, 68, 48)
                    else:
                        # Subtle hammered hexagonal dimple texture on front face
                        hx = (x + (2 if (y // 4) % 2 == 0 else 0)) % 4
                        hy = y % 4
                        dimple = 0.78 if (hx == 0 or hy == 0) else (1.12 if (hx == 1 and hy == 1) else 0.96)
                        col = (148, 88, 64)
                        if s == 9:
                            col = (clamp_u8(col[0] * dimple), clamp_u8(col[1] * dimple), clamp_u8(col[2] * dimple))
                    # Brushed top edge highlight
                    if s == 9 and y <= y0 + 3:
                        col = (186, 122, 92)
                    px[ox + x, y] = shade(col, z_lit)

        # Center protruding cylindrical lock boss (cx=40, cy=25, slices 8..13)
        if s >= 8:
            bcx, bcy = 40.0, 25.0
            for y in range(13, 37):
                for x in range(28, 52):
                    r = math.hypot(x - bcx, y - bcy)
                    if r > 10.5:
                        continue
                    ang = math.atan2(y - bcy, x - bcx)
                    shn = 0.92 + 0.14 * math.cos(ang + 0.8)
                    if s >= 12 and r < 4.2:
                        # Brass square core
                        if abs(x - bcx) <= 1.5 and abs(y - bcy) <= 1.5:
                            px[ox + x, y] = (22, 18, 14, 255)
                        else:
                            px[ox + x, y] = shade((204, 168, 86), z_lit * shn)
                    elif r > 8.6 and s <= 10:
                        px[ox + x, y] = shade((206, 210, 216), z_lit)
                    else:
                        px[ox + x, y] = shade((112, 114, 118), z_lit * shn)

        # Upper-right knurled brass/bronze thumb-turn knob (cx=59, cy=14, slices 9..13)
        if s >= 9:
            kcx, kcy = 59.0, 14.0
            for y in range(7, 22):
                for x in range(52, 67):
                    r = math.hypot(x - kcx, y - kcy)
                    ang = math.atan2(y - kcy, x - kcx)
                    flute = 0.8 * math.cos(ang * 6.0)
                    if r > 5.8 + flute:
                        continue
                    px[ox + x, y] = shade((168, 142, 96), z_lit * (0.94 + 0.12 * math.cos(ang + 0.7)))

        # Bottom-right brushed steel slide-latch bar (x=51..66, y=31..37, slices 9..11)
        if 9 <= s <= 11:
            for y in range(32, 37):
                for x in range(52, 66):
                    px[ox + x, y] = shade((184, 190, 198), z_lit * (1.08 if y == 32 else 0.92))

    img.save(os.path.join(SPRITES, "ui_lock_body_hd.png"))


def gen_ui_lock_bolts_hd():
    # Two gleaming brushed-steel cylindrical deadbolts (26x32, 12 slices) matching Ref 2 & 3!
    # Rendered protruding from the left side of ui_lock_body_hd and mathematically retracted inward!
    sw, sh, slices = 26, 32, 12
    img = Image.new("RGBA", (sw * slices, sh), (0, 0, 0, 0))
    px = img.load()
    bolt_ys = [8.5, 22.5]
    bolt_r = 4.6
    for s in range(slices):
        ox = s * sw
        # Cylindrical Z cross-section centered at slice 5.5
        dz = (s - 5.5) * 0.92
        for by in bolt_ys:
            for y in range(sh):
                dy = y - by
                dist_axis = math.hypot(dy, dz)
                if dist_axis > bolt_r:
                    continue
                # True cylindrical lighting along vertical/depth normal
                ny = dy / bolt_r
                nz = dz / bolt_r
                lit = 0.56 + max(0.0, nz * 0.55 - ny * 0.35)
                spec = 0.28 * pow(max(0.0, nz * 0.75 - ny * 0.55), 5.0)
                for x in range(1, 25):
                    # Slight bevel at left bolt tip (x=1..2)
                    if x == 1 and dist_axis > bolt_r - 1.1:
                        continue
                    tip_k = 1.12 if x <= 2 else (0.88 if x >= 22 else 1.0)
                    col = (
                        clamp_u8((172 * lit + 245 * spec) * tip_k),
                        clamp_u8((176 * lit + 245 * spec) * tip_k),
                        clamp_u8((180 * lit + 240 * spec) * tip_k),
                        255,
                    )
                    px[ox + x, y] = col
    img.save(os.path.join(SPRITES, "ui_lock_bolts_hd.png"))


def gen_lock_sfx():
    sr = 22050
    # 1. lock_click.wav: crisp metallic pin-tumbler click (~0.08s)
    n1 = int(sr * 0.08)
    buf1 = []
    random.seed(7)
    for i in range(n1):
        t = i / sr
        ping = (math.sin(2.0 * math.pi * 2450.0 * t) * 0.55 + math.sin(2.0 * math.pi * 3920.0 * t) * 0.35) * math.exp(-t * 95.0)
        tick = random.uniform(-1.0, 1.0) * math.exp(-t * 180.0) * 0.45
        s = max(-0.98, min(0.98, (ping + tick) * 0.92))
        buf1.append(int(s * 32767))
    with wave.open(os.path.join(AUDIO, "lock_click.wav"), "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes(struct.pack("<" + "h" * len(buf1), *buf1))

    # 2. lock_unlock.wav: crisp 2-stage mechanical "咔哒-喀嚓!" deadbolt snap-back (~0.32s)
    n2 = int(sr * 0.32)
    buf2 = []
    random.seed(19)
    for i in range(n2):
        t = i / sr
        # Stage 1 (t=0.0): crisp brass cylinder snap
        s1 = (math.sin(2.0 * math.pi * 1880.0 * t) * 0.45 + math.sin(2.0 * math.pi * 3150.0 * t) * 0.30) * math.exp(-t * 55.0)
        # Stage 2 (t=0.075s): heavy metallic deadbolts slamming home!
        s2 = 0.0
        if t >= 0.075:
            dt = t - 0.075
            s2 = (
                math.sin(2.0 * math.pi * (420.0 + 180.0 * math.exp(-dt * 40.0)) * dt) * 0.55
                + math.sin(2.0 * math.pi * 1420.0 * dt) * 0.35
                + random.uniform(-1.0, 1.0) * math.exp(-dt * 90.0) * 0.35
            ) * math.exp(-dt * 24.0)
        s = max(-0.98, min(0.98, (s1 + s2) * 1.08))
        buf2.append(int(s * 32767))
    with wave.open(os.path.join(AUDIO, "lock_unlock.wav"), "w") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
        w.writeframes(struct.pack("<" + "h" * len(buf2), *buf2))


if __name__ == "__main__":
    gen_prop_lockpick()
    gen_ui_lockpick_hd()
    gen_ui_lock_keyhole_hd()
    gen_ui_lock_body_hd()
    gen_ui_lock_bolts_hd()
    gen_lock_sfx()
    print("Generated all 5 lockpick/lock 3x sprite stacks + 2 SFX!")
