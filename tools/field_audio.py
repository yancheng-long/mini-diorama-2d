"""Synthesize the original field recordings. Requires numpy, scipy and soundfile."""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt


OUT = Path(__file__).resolve().parents[1] / "assets/audio/field"
SR = 32000
TAU = 2.0 * np.pi
rng = np.random.default_rng(4127)


def clock(seconds):
    return np.arange(round(seconds * SR)) / SR


def band(t, lo, hi):
    x = sosfilt(butter(2, [lo, hi], fs=SR, btype="bandpass", output="sos"),
                rng.standard_normal(len(t)))
    return x / x.std()


def env(t, attack, decay):
    u = np.maximum(t, 0)
    return -np.expm1(-u / attack) * np.exp(-u / decay)


def write(name, x, level=-14, bed=False):
    if bed:
        # Crossfade *outside* the loop boundary. First and last samples
        # are adjacent in the source, down to the underlying noise.
        n = SR * 3
        a = np.linspace(0, np.pi / 2, n)[:, None]
        x[:n] = x[:n] * np.sin(a) + x[-n:] * np.cos(a)
        x = x[:-n]
        x *= .115 / x.std()
    else:
        x[:32] *= np.linspace(0, 1, 32).reshape((-1,) + (1,) * (x.ndim - 1))
        x[-800:] *= np.linspace(1, 0, 800).reshape((-1,) + (1,) * (x.ndim - 1))
        # Match attack levels over the loudest 40 ms, including stereo cues.
        energy = np.cumsum(np.r_[0, (x ** 2).reshape(len(x), -1).mean(axis=1)])
        n = SR // 25
        x *= 10 ** (level / 20) / np.sqrt(np.max(energy[n:] - energy[:-n]) / n)
    x = .90 * np.tanh(x / .90)
    assert np.isfinite(x).all()
    with sf.SoundFile(OUT / (name + (".ogg" if bed else ".wav")), "w", SR,
                      2 if x.ndim == 2 else 1) as stream:
        for i in range(0, len(x), 4096):
            stream.write(x[i:i + 4096])


def place(stereo, start, mono, pan):
    """Equal-power panning with a quiet delayed reflection on the far side."""
    j = round(start * SR)
    n = len(mono)
    stereo[j:j+n] += mono[:, None] * np.sqrt([1.0 - pan, 1.0 + pan])
    j += 1737
    stereo[j:j+n, int(pan < 0)] += mono * .16


def outside(t, dusk):
    # Soft air under a changing, wider canopy. Chirps are small groups with
    # pauses between them and a consistent direction for each answering call.
    gust = .62 + .21 * np.sin(.56 * t) + .15 * np.sin(1.06 * t + .7)
    body = band(t, 85, 318) * (.64 + .25 * gust)
    leaf = band(t, 650, 2050) * (.16 if dusk else .28)
    sides = []
    for i in range(2):
        sweep = np.maximum(.08, gust + .19 * np.sin(1.36 * t + i * 2.6))
        side = .47 * band(t, 128, 665) + .26 * band(t, 1000, 3300)
        sides.append(body + sweep * (side + leaf))
    x = np.stack(sides, axis=1)
    if dusk:
        u = clock(.19)
        for start in np.arange(.4, t[-1] - 1.9, 2.45):
            hz = rng.uniform(2880, 3450)
            pan = rng.uniform(-.75, .75)
            space = rng.uniform(.15, .26)
            for k in range(rng.integers(3, 7)):
                pulse = (.5 - .5 * np.cos(TAU * rng.uniform(21, 28) * u)) ** 2
                wave = np.sin(TAU * (hz * u + .16 * np.cos(62 * u)))
                wave *= pulse * np.sin(np.pi * u / .19) * rng.uniform(.32, .54)
                place(x, start + k * space, wave, pan)
    else:
        for start in [1.2, 8.17, 8.94, 17.3, 25.5, 33.2, 37.6]:
            hz = rng.uniform(1560, 2280)
            pan = rng.uniform(-.8, .8)
            for k in range(rng.integers(2, 4)):
                length = rng.uniform(.106, .185)
                u = clock(length)
                a = u / length
                f = hz * (1 + .14 * np.sin(a * 3.8) - a * rng.uniform(.12, .24))
                f += 22 * np.sin(u * 145)
                phase = TAU * np.cumsum(f) / SR
                call = np.sin(phase) + .084 * np.sin(phase * 2.003)
                call *= np.sin(np.pi * a) ** 1.8 * rng.uniform(.55, .91)
                place(x, start + .236 * k, call, pan)
                hz *= rng.uniform(.89, 1.08)
    return x


def rain(t, roof):
    # Muffled sheet water behind the roof, spatially distinct light impacts
    # on top. The short rain grains sample filtered noise with random offsets.
    motion = .9 + .07 * np.sin(t * .53) + .06 * np.sin(t * .87)
    body = band(t, 115 if roof else 215, 510 if roof else 1190)
    sides = []
    for _ in range(2):
        broad = .57 * band(t, 197, 905 if roof else 1830)
        veil = (.12 if roof else .31) * band(t, 840, 2040 if roof else 4590)
        sides.append((body * .68 + broad + veil) * motion)
    x = np.stack(sides, axis=1)
    u = clock(.14)
    grain = band(t, 290 if roof else 880, 1800 if roof else 4280)
    for start in rng.uniform(0, t[-1] - .22, round(t[-1] * (25 if roof else 66))):
        j = rng.integers(len(t) - len(u))
        hz = rng.uniform(260, 690) if roof else rng.uniform(720, 1960)
        tap = np.sin(TAU * hz * u) + .36 * np.sin(TAU * hz * 1.73 * u)
        drop = grain[j:j+len(u)] + (.86 if roof else .34) * tap
        drop *= env(u, .0019, rng.uniform(.008, .022))
        place(x, start, rng.uniform(.24, 1.09 if roof else .73) * drop, rng.uniform(-.85, .85))
    return x


def step(ground):
    t = clock(.40)
    x = band(t, 81, 215) * env(t, .003, .033)
    toe = rng.uniform(.036, .081)
    x += .45 * band(t, 125, 385) * env(t - toe, .004, .036)
    x += .28 * band(t, 525, 2400) * env(t - .012, .012, .044)
    if ground == "stone":
        # Loose grit following the initial footfall.
        grit = band(t, 860, 3470)
        for _ in range(15):
            d = rng.uniform(.005, .118)
            x += rng.uniform(.12, .43) * grit * env(t - d, .0012, .006)
    elif ground == "wood":
        f = rng.uniform(137, 174)
        x += 1.28 * np.sin(TAU * f * t) * env(t, .002, .059)
        x += .52 * np.sin(TAU * 2.48 * f * t) * env(t - toe, .002, .036)
    else:
        x += .47 * band(t, 685, 3910) * env(t - .016, .01, .046)
        for _ in range(17):
            u = t - rng.uniform(.019, .14)
            x += .34 * np.sin(TAU * (rng.uniform(435, 1270) * u + 2400 * u*u)) * env(u, .001, .012)
    return x


def effects():
    t = clock(.47)
    paper = band(t, 380, 2700) * (env(t, .04, .045) + .55 * env(t-.13, .014, .05))
    paper += .33 * band(t, 760, 3600) * env(t - .092, .004, .019)
    write("paper", paper, -16)
    box = band(t, 110, 490) * (env(t, .002, .037) + .45 * env(t-.095, .001, .03))
    box += .41 * np.sin(TAU * 203 * t) * env(t, .0015, .061)
    box += .26 * band(t, 710, 2320) * env(t - .078, .001, .018)
    write("box", box)
    t = clock(.81)
    for name, f in [("take", 440), ("coin", 784)]:
        x = .24 * band(t, 240, 1250) * env(t, .002, .021)
        for d, k, w in [(0, 1, 1), (.043, 1.5, .64), (0, 2.01, .17), (.043, 3.02, .08)]:
            x += w * np.sin(TAU * f * k * (t-d)) * env(t-d, .004, .085 if name == "take" else .12)
        write(name, x, -16.4 if name == "take" else -17.4)
    t = clock(6.25)
    body = band(t, 43, 134) * (env(t, .095, .69) + .53 * env(t-.71, .23, .78))
    roll = .26 * band(t, 153, 484) * env(t, .048, .51)
    sides = [body + roll + .47 * band(t, 62, 172) * env(t-.67-i*.14, .21, 1.03) for i in range(2)]
    write("rumble", np.stack(sides, axis=1), -13.5)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name, duration in [("rain", 26), ("roof", 22), ("air", 40), ("dusk", 34)]:
        t = clock(duration)
        sound = rain(t, name == "roof") if name in ("rain", "roof") else outside(t, name == "dusk")
        write(name, sound, bed=True)
    for surface in ("stone", "wood", "wet"):
        for i in range(3):
            write(surface + str(i), step(surface), -13.7)
    effects()
