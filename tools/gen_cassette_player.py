"""Original cassette-player sprites and procedural recordings."""
from array import array
from math import exp, pi, sin
from pathlib import Path
from random import Random
from sys import argv
from wave import open as wav_open
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets"
RATE = 22050
METAL = (135, 151, 149)
EDGE = (188, 197, 184)
DARK = (43, 55, 55)
BRASS = (171, 137, 84)
TAPE_COLORS = (
    ("tape_red", (127, 54, 48), (226, 176, 133)),
    ("tape_blue", (61, 83, 103), (195, 214, 200)),
)


def atlas(name, size, count, paint):
    sheet = Image.new("RGBA", (size[0] * count, size[1]))
    for i in range(count):
        layer = Image.new("RGBA", size)
        paint(ImageDraw.Draw(layer), i)
        sheet.paste(layer, (i * size[0], 0))
    sheet.save(ROOT / "sprites" / ("cassette_" + name + ".png"))
    return sheet


def deck_body(d, i):
    if i <= 1:
        d.rounded_rectangle((0, 1, 81, 59), radius=7, fill=DARK)
        return
    d.rounded_rectangle((0, 0, 81, 59), radius=7, outline=EDGE if i >= 9 else METAL, width=2)
    d.rounded_rectangle((2, 2, 79, 57), radius=5, outline=(101, 117, 117), width=3)
    if i < 5:
        d.rounded_rectangle((5, 6, 76, 53), radius=3, fill=(65, 79, 77))
        d.rounded_rectangle((11, 12, 70, 47), radius=3, fill=(26, 33, 35), outline=(91, 103, 96))
        for x in (26, 56):
            d.ellipse((x - 4, 25, x + 4, 33), fill=(145, 154, 142), outline=(55, 64, 65))
            d.line((x - 3, 29, x + 3, 29), fill=(185, 191, 173))
        for x in (15, 66):
            d.rectangle((x, 43, x + 3, 45), fill=BRASS)
    d.rectangle((5, 3, 76, 9), fill=(143 + i, 156 + i, 150 + i))
    d.rectangle((6, 49, 75, 55), fill=(116 + i, 131 + i, 126 + i))
    if i in (7, 8, 9):
        for x0, x1 in ((51, 59), (62, 72)):
            d.rounded_rectangle((x0, 4, x1, 10), radius=1, fill=(56 + i, 68 + i, 65 + i), outline=EDGE)
        for x in (9, 72):
            d.point((x, 52), fill=(54, 63, 62))
    if i == 9:
        d.rectangle((8, 50, 35, 50), fill=EDGE)
        for x in range(9, 20, 2):
            d.line((x, 5, x, 7), fill=DARK)


def deck_lid(d, i):
    silver = (145 + i * 11, 159 + i * 9, 155 + i * 8)
    d.rounded_rectangle((0, 0, 81, 59), radius=6, fill=silver, outline=(77, 96, 94))
    d.rounded_rectangle((11, 13, 70, 42), radius=5, fill=(0, 0, 0, 0), outline=(84, 104, 104), width=2)
    if i == 3:
        d.rounded_rectangle((13, 15, 68, 40), radius=3, fill=(70, 113, 124, 41))
        d.line((17, 16, 63, 16), fill=(207, 224, 217, 139))
        d.line((41, 17, 30, 38), fill=(170, 196, 195, 49), width=2)
        d.line((6, 5, 74, 5), fill=(201, 213, 201))
        for x in range(31, 51, 3):
            d.line((x, 8, x + 1, 9), fill=(79, 108, 105))
        d.rectangle((33, 55, 49, 57), fill=(107, 128, 123))
    for x in (6, 73):
        d.rectangle((x, 56, x + 4, 59), fill=(67, 82, 83))


def tape(label, ink):
    def paint(d, i):
        d.rounded_rectangle((1, 1, 58, 36), radius=3, fill=(63, 77, 74, 170), outline=(169, 189, 177, 224))
        if i < 5:
            d.rounded_rectangle((4, 5, 55, 30), radius=2, fill=(34, 43, 42, 220))
        if i == 5:
            d.rounded_rectangle((4, 4, 55, 28), radius=3, fill=label)
            d.rectangle((7, 6, 52, 8), fill=ink)
            d.rounded_rectangle((9, 12, 50, 24), radius=5, fill=(37, 41, 40))
            for x in (15, 45):
                d.ellipse((x - 5, 13, x + 5, 23), fill=(173, 183, 168), outline=(92, 116, 107))
                d.ellipse((x - 3, 15, x + 3, 21), fill=DARK)
            d.rectangle((22, 15, 38, 21), fill=(87, 64, 47))
            for x in range(24, 38, 3):
                d.line((x, 16, x, 20), fill=(129, 93, 62))
            d.polygon([(11, 34), (16, 29), (44, 29), (50, 34)], fill=(100, 117, 110), outline=(168, 182, 171))
            for x in (5, 54):
                for y in (5, 32):
                    d.point((x, y), fill=(209, 212, 191))
    return paint


def pickup(name, sheet, size, slices):
    source_count = sheet.width // size[0]
    thumb_size = (max(5, round(size[0] / 8)), max(4, round(size[1] / 8)))
    out = Image.new("RGBA", (thumb_size[0] * slices, thumb_size[1]))
    for z in range(slices):
        source = round(z * (source_count - 1) / max(1, slices - 1))
        layer = sheet.crop((source * size[0], 0, (source + 1) * size[0], size[1]))
        out.paste(layer.resize(thumb_size, Image.Resampling.NEAREST), (z * thumb_size[0], 0))
    out.save(ROOT / "sprites" / ("cassette_" + name + "_world.png"))


def player_pickup():
    # World-scale Walkman beside the 2x2x1 tape and 2x2x5 water bottle (1m ~= 12u).
    # 5x4 canvas per slice with 1px transparent padding -> 3x2 solid body, 2 slices.
    w, h, slices = 5, 4, 2
    out = Image.new("RGBA", (w * slices, h))
    # Slice 0: dark anodized lower body
    for y in (1, 2):
        for x in (1, 2, 3):
            out.putpixel((x, y), (*DARK, 255))
    out.putpixel((3, 2), (101, 117, 117, 255))
    # Slice 1: brushed silver top lid with dark tape window & brass control key
    sx = w
    out.putpixel((sx + 1, 1), (*EDGE, 255))
    out.putpixel((sx + 2, 1), (*METAL, 255))
    out.putpixel((sx + 3, 1), (*BRASS, 255))
    out.putpixel((sx + 1, 2), (*METAL, 255))
    out.putpixel((sx + 2, 2), (*DARK, 255))
    out.putpixel((sx + 3, 2), (*METAL, 255))
    out.save(ROOT / "sprites" / "cassette_player_world.png")


def tape_pickup(name, label, ink):
    # A flat cassette spans two world texels beside the five-slice water bottle.
    # Keep the canvas padded like water_bottle.png to retain the pickup pivot.
    image = Image.new("RGBA", (4, 4))
    image.putpixel((1, 1), (*label, 255))
    image.putpixel((2, 1), (*ink, 255))
    image.putpixel((1, 2), (54, 59, 59, 255))
    image.putpixel((2, 2), (85, 94, 96, 255))
    image.save(ROOT / "sprites" / ("cassette_" + name + "_world.png"))


def inventory_player(draw, layer):
    side = (69, 79, 79) if layer == 0 else METAL
    draw.rounded_rectangle((0, 0, 11, 8), radius=1, fill=side)
    if layer == 3:
        draw.line((1, 0, 10, 0), EDGE)
        draw.line((1, 1, 1, 7), EDGE)
        draw.rounded_rectangle((2, 3, 9, 6), radius=1, fill=DARK)
        draw.point(((4, 4), (7, 4)), fill=(177, 198, 188))
        draw.line((7, 1, 9, 1), fill=(81, 93, 93))


def inventory_tape(label, ink):
    def paint(draw, layer):
        draw.rounded_rectangle((0, 0, 9, 5), radius=1, fill=(75, 88, 86))
        if layer == 2:
            draw.rectangle((1, 1, 8, 4), fill=label)
            draw.line((1, 1, 8, 1), fill=ink)
            draw.line((2, 3, 7, 3), fill=DARK)
            draw.point(((2, 3), (7, 3)), fill=EDGE)
            draw.line((3, 5, 6, 5), fill=(155, 171, 162))
    return paint


def generate_inventory():
    # The existing water bottle has a 20-texel body at this same inventory scale.
    atlas("player_inventory", (12, 9), 4, inventory_player)
    for name, label, ink in TAPE_COLORS:
        atlas(name + "_inventory", (10, 6), 3, inventory_tape(label, ink))


def save_audio(name, values, channels=1):
    with wav_open(str(ROOT / "audio" / ("cassette_" + name + ".wav")), "wb") as out:
        out.setparams((channels, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes(values.tobytes())


def pcm(value):
    return int(max(-1.0, min(1.0, value)) * 30000)


def write_audio(name, duration, sample):
    rng = Random(182)
    save_audio(name, array("h", (pcm(sample(i / RATE, rng)) for i in range(int(duration * RATE)))))


def tape_start():
    """One second of filtered tape hiss, with a tiny motor chirp at startup."""
    rng = Random(182)
    previous = 0.0
    for i in range(RATE):
        t = i / RATE
        white = rng.uniform(-1.0, 1.0)
        previous += 0.19 * (white - previous)
        motor = sin(2 * pi * (95 * t + 330 * t * t)) * exp(-17 * t)
        yield pcm((0.022 * (white - previous) + 0.018 * motor)
                  * min(1.0, t * 65, (1.0 - t) * 16))


def melody(notes, beat):
    def sample(t):
        wow = t + 0.003 * sin(t * 11.4) + 0.0008 * sin(t * 59.0)
        value = 0.0
        for repeat, delay in ((1.0, 0), (0.20, 0.16), (0.09, 0.29)):
            phase = max(0, wow - delay) / beat
            index = int(phase)
            if index >= len(notes) or notes[index] < 0 or wow < delay:
                continue
            age = (phase - index) * beat
            f = 440 * 2 ** ((notes[index] - 69) / 12)
            envelope = min(1, age * 160) * exp(-age * 5.8)
            value += repeat * envelope * (sin(2*pi*f*age) + 0.27*sin(4*pi*f*age)) * 0.15
            value += 0.08 * repeat * exp(-age * 2.0) * sin(pi*f*age)
        return value * min(1.0, t * 12, max(0, (len(notes)*beat-t)*5))
    return sample


def red_recording():
    """弄堂晚班 — original twelve-bar electronic instrumental."""
    beat = 60 / 94
    duration = 48 * beat + 0.8
    left = array("f", [0.0]) * int(duration * RATE)
    right = array("f", left)

    def voice(onset, note, length, volume, pan, timbre):
        start = round(onset * beat * RATE)
        frames = round(length * beat * RATE)
        omega = 2 * pi * 440 * 2 ** ((note - 69) / 12)
        gain_l = volume * (0.5 - 0.5 * pan) ** 0.5
        gain_r = volume * (0.5 + 0.5 * pan) ** 0.5
        for i in range(min(frames, len(left) - start)):
            t = i / RATE
            phase = omega * t
            release = min(1.0, (frames - i) / (0.085 * RATE))
            if timbre == "pad":
                wave = 0.48 * sin(phase * 0.998) + 0.44 * sin(phase * 1.002) + 0.08 * sin(phase * 2)
                envelope = min(1.0, t * 3.8)
            elif timbre == "kick":
                wave = sin(phase + 7 * (1 - exp(-46 * t)))
                envelope = min(1.0, t * 250) * exp(-14 * t)
            else:
                wave = sin(phase) + 0.19 * sin(phase * 2.004) + 0.10 * sin(phase * 3.01)
                envelope = min(1.0, t * 110) * exp(-t * (5 if timbre == "pluck" else 2.1))
            value = wave * envelope * release
            left[start + i] += value * gain_l
            right[start + i] += value * gain_r

    bars = [
        (42, (54, 57, 61, 64)), (38, (54, 57, 61, 64)),
        (45, (56, 59, 61, 64)), (40, (52, 56, 59, 66)),
        (35, (54, 57, 61, 66)), (38, (54, 57, 61, 64)),
        (45, (56, 59, 61, 64)), (40, (52, 56, 59, 66)),
        (42, (54, 57, 61, 64)), (38, (54, 57, 61, 64)),
        (40, (52, 57, 59, 64)), (45, (56, 59, 61, 64)),
    ]
    phrases = {
        1: ((2.5, 73, 0.8), (3.5, 76, 0.5)),
        2: ((0, 78, 1.4), (1.75, 69, 0.7), (3.0, 71, 0.8)),
        3: ((0.5, 73, 0.7), (1.5, 76, 1.2), (3.25, 71, 0.7)),
        4: ((0, 69, 1.1), (1.5, 73, 0.6), (2.25, 78, 1.6)),
        5: ((0.5, 76, 0.8), (1.75, 81, 1.4), (3.5, 76, 0.5)),
        6: ((0, 73, 1.3), (1.75, 71, 0.8), (3.25, 76, 0.7)),
        7: ((0, 78, 1.2), (1.5, 71, 0.8), (3, 68, 0.85)),
        8: ((0.75, 69, 0.7), (2, 73, 1.7)),
        9: ((1.5, 76, 0.7), (2.5, 73, 1.2)),
        10: ((0.5, 71, 0.7), (1.75, 69, 1.6)),
        11: ((0, 68, 0.85), (1.5, 69, 2.5)),
    }
    for bar, (bass, chord) in enumerate(bars):
        start = 4 * bar
        for index, note in enumerate(chord):
            voice(start, note, 4.05, 0.027, (index - 1.5) * 0.37, "pad")
        voice(start, bass, 2.0, 0.105, 0.0, "bass")
        if bar < 11:
            voice(start + 2.5, bass + 12, 1.4, 0.061, 0.0, "bass")
        for index, offset in enumerate((0, 0.75, 1.5, 2.125, 2.75, 3.5)):
            if bar == 11 and index > 2:
                break
            note = chord[(0, 2, 1, 3, 2, 1)[index]] + (12 if index in (1, 3) else 0)
            voice(start + offset, note, 1.1, 0.060, (-0.45, 0.32)[index % 2], "pluck")
        if 3 <= bar <= 8:
            for offset in (0, 2.5):
                voice(start + offset, 31, 0.44, 0.080, 0, "kick")
        for offset, note, length in phrases.get(bar, ()):
            voice(start + offset, note, length, 0.130, 0.12, "lead")
            voice(start + offset + 0.48, note, length, 0.032, -0.63, "lead")
            voice(start + offset + 0.96, note, length, 0.012, 0.73, "lead")

    values = array("h")
    for sample in tape_start():
        values.extend((sample, sample))
    for i, (l_sample, r_sample) in enumerate(zip(left, right)):
        tail = min(1.0, (len(left) - i - 1) / (0.85 * RATE))
        values.extend((pcm(l_sample * tail), pcm(r_sample * tail)))
    save_audio("red", values, channels=2)


def generate_music():
    red_recording()
    blue = [57, 60, 64, 69, 67, 64, 62, -1, 55, 59, 62, 67, 64, 62, 59, -1] * 2
    blue_sample = melody(blue, 0.34)
    values = array("h", tape_start())
    values.extend(pcm(blue_sample(i / RATE)) for i in range(round(len(blue) * 0.34 * RATE)))
    save_audio("blue", values)


if __name__ == "__main__":
    if argv[1:] == ["--inventory-only"]:
        generate_inventory()
        raise SystemExit
    if argv[1:] == ["--music-only"]:
        generate_music()
        raise SystemExit
    body = atlas("body", (82, 60), 10, deck_body)
    lid = atlas("lid", (82, 60), 4, deck_lid)
    closed = body.copy()
    closed.alpha_composite(lid.crop((246, 0, 328, 60)), (738, 0))
    closed.save(ROOT / "sprites" / "cassette_player.png")
    player_pickup()
    for name, label, ink in TAPE_COLORS:
        atlas(name, (60, 38), 6, tape(label, ink))
        tape_pickup(name, label, ink)
    generate_inventory()
    generate_music()
    write_audio("click", 0.115, lambda t, r: (sin(2*pi*520*t)*0.55 + r.uniform(-0.6, 0.6))*exp(-54*t))
    write_audio("latch", 0.19, lambda t, r: sin(2*pi*194*t)*exp(-28*t)*0.40 + r.uniform(-0.4, 0.4)*exp(-36*abs(t-0.032)))
