"""Generate 5 warm, tactile, pleasant vintage turntable SFX (.wav, 22050Hz 16-bit mono).

Pure stdlib (no external deps).
- turntable_play.wav         : crisp vintage brass switch click + warm woody resonance
- turntable_pause.wav        : slightly deeper muted release click
- turntable_lid_open.wav     : cushioned acrylic hinge lift + soft top detent
- turntable_vinyl_settle.wav : silky felt-platter drop thump + subtle warm needle tick
- turntable_eject.wav        : damped spring pop + crisp vinyl lift
"""

from array import array
from math import exp, pi, sin
from pathlib import Path
from random import Random
from wave import open as wav_open

AUDIO = Path(__file__).resolve().parents[1] / "assets" / "audio"
RATE = 22050


def write_wav(name: str, duration: float, fn) -> None:
    rng = Random(42)
    n = int(RATE * duration)
    buf = array("h")
    for i in range(n):
        t = i / RATE
        v = fn(t, rng)
        buf.append(int(max(-1.0, min(1.0, v)) * 28000))
    out = AUDIO / name
    with wav_open(str(out), "wb") as wf:
        wf.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wf.writeframes(buf.tobytes())
    print(f"WROTE {name:<28} {duration:.2f}s ({out.stat().st_size} bytes)")


def sfx_play(t: float, r: Random) -> float:
    # Crisp vintage toggle click + warm resonant wooden body tap + delicate sparkle
    click = r.uniform(-0.5, 0.5) * exp(-t * 220.0)
    snap = sin(2 * pi * 1180 * t) * exp(-t * 145.0) * 0.28
    wood = sin(2 * pi * (210 - 65 * t) * t) * exp(-t * 36.0) * 0.42
    chime = sin(2 * pi * 660 * t) * exp(-t * 26.0) * 0.14
    return (click * 0.65 + snap + wood + chime) * 0.85


def sfx_pause(t: float, r: Random) -> float:
    # Slightly softer, lower-pitched reassuring click
    click = r.uniform(-0.4, 0.4) * exp(-t * 200.0)
    wood = sin(2 * pi * (165 - 45 * t) * t) * exp(-t * 32.0) * 0.44
    tick = sin(2 * pi * 720 * t) * exp(-t * 130.0) * 0.20
    return (click * 0.55 + wood + tick) * 0.80


def sfx_lid_open(t: float, r: Random) -> float:
    # Cushioned hydraulic hinge glide + gentle soft stop at top
    whoosh = r.uniform(-0.22, 0.22) * sin(pi * min(1.0, t / 0.26)) * exp(-t * 4.5)
    hum = sin(2 * pi * (120 + 240 * t) * t) * exp(-t * 11.0) * 0.16
    detent = sin(2 * pi * 540 * max(0.0, t - 0.19)) * exp(-abs(t - 0.19) * 120.0) * 0.18 if t > 0.17 else 0.0
    return whoosh + hum + detent


def sfx_vinyl_settle(t: float, r: Random) -> float:
    # Silky felt-mat landing thump + gentle tiny needle-drop warmth
    thump = sin(2 * pi * (95 - 30 * t) * t) * exp(-t * 26.0) * 0.55
    brush = r.uniform(-0.18, 0.18) * exp(-t * 24.0)
    needle = (sin(2 * pi * 1420 * max(0.0, t - 0.11)) * exp(-abs(t - 0.11) * 190.0) * 0.12) if t > 0.09 else 0.0
    return (thump + brush + needle) * 0.85


def sfx_eject(t: float, r: Random) -> float:
    # Crisp damped pop + delicate upward spring shimmer
    pop = sin(2 * pi * (240 + 420 * t) * t) * exp(-t * 34.0) * 0.36
    click = r.uniform(-0.45, 0.45) * exp(-t * 190.0)
    shimmer = sin(2 * pi * 880 * max(0.0, t - 0.04)) * exp(-max(0.0, t - 0.04) * 32.0) * 0.12 if t > 0.04 else 0.0
    return (pop + click * 0.55 + shimmer) * 0.82


if __name__ == "__main__":
    write_wav("turntable_play.wav", 0.16, sfx_play)
    write_wav("turntable_pause.wav", 0.15, sfx_pause)
    write_wav("turntable_lid_open.wav", 0.28, sfx_lid_open)
    write_wav("turntable_vinyl_settle.wav", 0.24, sfx_vinyl_settle)
    write_wav("turntable_eject.wav", 0.18, sfx_eject)
