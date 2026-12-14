"""Rebuild the game-ready mix from the shipped originals. Requires numpy, scipy, soundfile.
Usage: python tools/remaster_audio.py. Only assets/audio/mix is written.
"""
from pathlib import Path
import math

import numpy as np
from scipy import signal as dsp
import soundfile as sf

SRC = Path(__file__).resolve().parents[1] / "assets/audio"
DEST = SRC / "mix"
RATE = 32000
TAU = 2 * np.pi
rng = np.random.default_rng(9014)


def clock(duration):
    return np.arange(round(RATE * duration)) / RATE


def filt(x, edges, kind="bandpass", order=2, rate=RATE):
    sos = dsp.butter(order, edges, btype=kind, fs=rate, output="sos")
    return dsp.sosfilt(sos, x, axis=0)


def low(x, hz):
    return filt(x, hz, "lowpass")


def norm(x):
    return x / max(1e-7, np.std(x))


def noise(t, a, b):
    return norm(filt(rng.standard_normal(len(t)), [a, b]))


def env(t, rise, decay):
    x = np.maximum(0.0, t)
    return -np.expm1(-x / rise) * np.exp(-x / decay)


def ramp(t, duration):
    return np.sin(np.clip(t / duration, 0, 1) * np.pi / 2) ** 2


def tone(t, hz, decay, attack=0.001, sweep=0.0):
    return np.sin(TAU * hz * (t + sweep * 0.012 * (1 - np.exp(-np.maximum(t, 0) / 0.012)))) * env(t, attack, decay)


def source(name, t=None, speed=1.0):
    x, sr = sf.read(SRC / (name + ".wav"), always_2d=True)
    x = x.mean(axis=1)
    div = math.gcd(sr, RATE)
    x = dsp.resample_poly(x, RATE // div, sr // div)
    # Suppress the arbitrary start/end phase found in the legacy one-shots.
    u = np.arange(len(x)) / RATE
    x *= ramp(u, .0015) * ramp(u[::-1], .012)
    x = norm(x)
    if t is not None:
        x = np.interp(t * speed, u, x, left=0, right=0)
    return x


def shift(x, seconds):
    n = int(round(seconds * RATE))
    return np.pad(x, (n, 0))[:len(x)]


def write(name, x, level=-14.5, space=.1):
    # A short, filtered early reflection, always quieter than the source.
    x = filt(x, 39, "highpass")
    tail = low(x, 2400)
    x = x + space * (shift(tail, .0183) + shift(tail, .0361) * .58 - shift(tail, .058) * .30)
    t = np.arange(len(x)) / RATE
    x *= ramp(t, .0008) * ramp(t[::-1], .026)
    # Level-match the loudest 40 ms instead of normalizing including the tail.
    ms = RATE // 25
    power = np.cumsum(np.r_[0.0, x * x])
    rms = np.sqrt(np.max(power[ms:] - power[:-ms]) / ms)
    x *= 10 ** (level / 20) / max(1e-6, rms)
    x = .755 * np.tanh(x / .755)
    assert np.isfinite(x).all() and abs(x).max() < .76
    sf.write(DEST / (name + ".wav"), x, RATE, subtype="PCM_16")


def clack(t, hz, strength=1.0):
    timber = .72 * tone(t, hz, .018, .0009, .19) + .30 * tone(t, hz * 1.76, .013)
    timber += noise(t, hz * .61, hz * 2.05) * env(t, .0007, .022) * .46
    surface = .61 * noise(t, 850, 4100) * env(t, .0008, .007)
    return strength * (timber + surface)


def cloth_and_hardware():
    for closing in (False, True):
        name = "zipper_close" if closing else "zipper_open"
        t = clock(.51)
        u = np.clip((t - .042) / .31, 0, 1)
        travel = np.sin(u * np.pi) ** .67
        phase = TAU * np.cumsum(65 + 46 * travel + (34 if closing else -32) * u) / RATE
        teeth = (.5 + .5 * np.cos(phase)) ** 4
        stroke = .34 * noise(t, 270, 1150) + .18 * noise(t, 1100, 4900)
        x = travel * (.32 + teeth * 1.92) * (stroke + .30 * low(source(name, t - .03), 3100))
        x += clack(t, 485, .23) + clack(t - .34, 264 if closing else 346, .46)
        x += .23 * noise(t, 125, 600) * env(t - .28, .02, .07)
        write(name, x, -15.0, .045)
    t = clock(.34)
    x = low(source("lock_click", t, .84), 3800) * .09
    x += clack(t, 790, .55) + clack(t - .022, 396, .32) + tone(t, 1680, .031) * .11
    write("lock_click", x, -16)
    t = clock(.49)
    x = .06 * low(source("lock_unlock", t, .92), 2900)
    x += clack(t, 475, .65) + clack(t - .066, 265, .94)
    x += tone(t - .079, 880, .047) * .11 + tone(t - .112, 1320, .045) * .059
    write("lock_unlock", x, -14.5)
    t = clock(.185)
    write("switch", .06 * low(source("cassette_click", t), 2900) +
          clack(t, 420, .62) + clack(t - .024, 760, .38), -16.0, .035)
    t = clock(.37)
    x = .085 * low(source("pickup", t, .89), 2300) + tone(t, 329.63, .062, .004, .14)
    x += .43 * tone(t - .035, 494, .083, .006)
    x += .12 * noise(t, 370, 1800) * env(t, .003, .03)
    write("pickup", x, -16.5)
    t = clock(.38)
    x = .34 * noise(t, 120, 660) + .10 * noise(t, 900, 2550)
    x *= env(t, .031, .111) * (.7 + .3 * np.sin(TAU * 24 * t))
    write("scrape", x, -17.0)


def wood_and_glass():
    t = clock(.66)
    x = clack(t, 288) + clack(t - .046, 175, .83)
    x += .053 * low(source("door_open", t - .025, .84), 1650)
    strain = np.cumsum(257 - 93 * t + 12 * np.sin(t * 32) + 6 * np.sin(t * 98)) * TAU / RATE
    x += (.18 * np.sin(strain) + .095 * np.sin(2 * strain) + .28 * noise(t, 185, 870)) * env(t - .066, .045, .135)
    x += .27 * noise(t, 115, 380) * env(t - .115, .035, .116)
    x += clack(t-.273, 122, .28)
    write("door_open", x, -13, .18)
    t = clock(.59)
    bang = source("door_bang", t, .92)
    panel = tone(t, 116, .087, .003, .55) + .58 * tone(t, 207, .051)
    panel += .35 * noise(t, 119, 470) * env(t, .002, .058)
    write("door_bang", panel + .23 * low(bang, 1450) + clack(t - .032, 417, .43), -11.3, .24)
    write("door_close", .10 * low(bang, 830) + panel * .56 + clack(t - .043, 370, .86) +
          clack(t - .077, 651, .24), -13, .14)
    t = clock(.85)
    x = .23 * low(source("door_break", t, .89), 3450)
    x += clack(t, 152) + clack(t - .082, 190, .7)
    for _ in range(15):
        d = rng.uniform(.054, .59)
        x += clack(t - d, rng.uniform(243, 1120), rng.uniform(.2, .66) * np.exp(-d * 4.2))
    x += .39 * noise(t, 160, 1450) * env(t - .06, .023, .14)
    write("door_break", x, -11.8, .20)
    t = clock(.91)
    x = .12 * low(source("glass_shatter", t, .83), 4950)
    x += .67 * noise(t, 560, 3800) * env(t, .002, .042) + clack(t, 300, .68)
    for _ in range(28):
        start = rng.uniform(.013, .52)
        freq = rng.uniform(780, 3560)
        gain = rng.uniform(.075, .26) * np.exp(-start * 2.8)
        x += gain * tone(t - start, freq, rng.uniform(.045, .105))
        x += gain * .33 * tone(t - start - .071, freq * .96, .052)
    write("glass_shatter", low(x, 5200), -13.9, .16)

def creature():
    # A breathy, irregular low vocal formant beneath the original alarm.
    t = clock(1.12)
    breath = noise(t, 210, 2400)
    f0 = 75 + 38 * np.sin(5.9 * t) - 22 * t + 3 * np.sin(103 * t)
    phase = TAU * np.cumsum(f0 + 11 * noise(t, 8, 68)) / RATE
    # A ragged air stream with two resonant bands and an irregular subharmonic.
    pulses = (.5 + .5 * np.sin(phase)) ** 3 * (1.0 + .42 * np.sin(phase * .501))
    glottis = pulses * (.62 + .38 * breath)
    throat = norm(filt(glottis, [215, 510])) + .45 * norm(filt(glottis, [940, 1530]))
    x = env(t, .024, .27) * (throat * .40 + .28 * breath)
    x += .098 * low(source("zombie_shriek", t, .74), 1700)
    x *= .68 + .30 * np.cos(t * 19.5 - 1.2)
    x += .15 * noise(t, 170, 820) * env(t-.285, .041, .19)
    write("zombie_shriek", x, -14.1, .22)


def action():
    # Match legacy game cues without changing their event timing.
    for name in ["magnum", "sks", "shotty", "reload", "rifle-reload", "shotgun-reload"]:
        transient = "reload" not in name
        x = np.pad(source(name), (0, int(RATE * (.22 if transient else .08))))
        body = low(x, 900)
        smooth = low(x, 3900 if transient else 3400)
        x = x * .24 + smooth * .64 + body * (.47 if transient else .26)
        x = filt(x, 7200, "lowpass", 3)
        # Gentle peak reduction for wide differences between recordings.
        x = np.tanh(x * (.27 if transient else .19))
        write(name, x, -10.3 if transient else -14.7, .24 if transient else .09)


def players():
    # Different enclosure and latch frequencies, with a softer second detent.
    for name, hz, lag in [
        ("turntable_eject", 287, .074), ("turntable_play", 370, .031),
        ("turntable_pause", 266, .024), ("turntable_lid_open", 194, .162),
        ("turntable_vinyl_settle", 173, .052), ("cassette_click", 502, .019),
        ("cassette_latch", 352, .054),
    ]:
        t = clock(.43)
        original = low(source(name, t), 3050)
        x = .085 * original + clack(t, hz, .47) + clack(t - lag, hz * 1.61, .34)
        if name.startswith("cassette"):
            x += noise(t, 1280, 4500) * env(t-.003, .001, .012) * .42
        elif name == "turntable_eject":
            x += noise(t, 370, 1960) * env(t - .028, .025, .065) * .27
        elif name in ("turntable_play", "turntable_pause"):
            x += clack(t-.008, hz * .59, .35)
        if name == "turntable_lid_open":
            x += noise(t, 175, 760) * env(t, .025, .082) * .29
        if name == "turntable_vinyl_settle":
            x += noise(t, 290, 1300) * env(t - .018, .021, .065) * .27
        write(name, x, -16.1, .055)


def interactions():
    t = clock(.62)
    x = .13 * noise(t, 290, 1380) * env(t, .034, .19)
    for d, f in [(.015, 370), (.097, 223), (.24, 312), (.31, 543)]:
        u = t - d
        x += .34 * tone(u, f, .043, .005, -.56)
        x += noise(t, 180, 620) * env(u, .014, .052) * .24
    write("water", x, -16.3)
    t = clock(.42)
    rush = noise(t, 120, 680) * .74 + noise(t, 850, 3200) * .21
    x = rush * np.exp(-((t - .118) / .056) ** 2)
    x += .21 * tone(t - .049, 122, .08, .016, .52)
    write("rush", x, -14.4, .15)


def tapes():
    # Retain the original music and exact duration. Soften the common noisy
    # one-second leader, suppress tape hiss, and match level across both sides.
    for name in ["cassette_red", "cassette_blue"]:
        x, sr = sf.read(SRC / (name + ".wav"), always_2d=True)
        t = np.arange(len(x)) / sr
        x = filt(x, [40, 5200], rate=sr)
        x = .52 * x + .48 * filt(x, 3050, "lowpass", rate=sr)
        x *= (.26 + .74 * ramp(t - .88, .16))[:, None]
        x *= (ramp(t, .042) * ramp(t[::-1], .06))[:, None]
        x *= min(.058 / x.std(), .69 / abs(x).max())
        sf.write(DEST / (name + ".wav"), x, sr, subtype="PCM_16")


if __name__ == "__main__":
    DEST.mkdir(exist_ok=True)
    cloth_and_hardware()
    wood_and_glass()
    creature()
    action()
    players()
    interactions()
    tapes()
    for src in SRC.glob("*.wav"):
        new = DEST / src.name
        assert new.exists(), src
        x, rate = sf.read(new)
        assert np.isfinite(x).all() and abs(x).max() < .76
        print(src.stem, round(len(x) / rate, 3), round(20 * np.log10(abs(x).max()), 1))
