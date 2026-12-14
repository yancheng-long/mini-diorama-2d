"""Render the 7-stem adaptive score 'Ember Elegy' (余烬挽歌) — Desolate & Tragic-Heroic.
76 BPM, 4/4, 48 bars (192 beats, ~151.58s), D Minor / D Dorian, 3-Act progression with bar-by-bar variation.
Uses local CC0 VSCO 2 Upright Piano, FreePats FSBS Direct Guitar, VSCO 2 Percussion + lush bowed strings/brass.
"""
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly, oaconvolve

from fetch_piano import CACHE as PIANO_CACHE, KEYS as PIANO_KEYS
from ash_bank import RATE as SR, string as guitar_sample, hit as drum_hit

OUT = Path(__file__).resolve().parents[1] / "assets/audio/score"
BPM = 76.0
BEAT = 60.0 / BPM
BARS = 48
TOTAL_BEATS = BARS * 4  # 192 beats
SIZE = round(TOTAL_BEATS * BEAT * SR)
TAU = 2.0 * np.pi

# 48-bar 3-Act Harmonic Architecture in D Minor / D Dorian
# Format: (root_bass, low_fifth, chord_tones_mid, color_top)
CHORD_DEFS = {
    "Dm9":     (38, 45, (50, 53, 57, 60, 64), 69),
    "Dm/C":    (36, 45, (50, 53, 57, 62, 64), 69),
    "Bbmaj7":  (34, 41, (46, 50, 53, 57, 62), 69),
    "A7sus4":  (33, 40, (45, 50, 52, 55, 62), 67),
    "A7b9":    (33, 40, (45, 49, 52, 55, 58), 64),
    "Dm":      (38, 45, (50, 53, 57, 62, 65), 69),
    "Fmaj7/C": (36, 45, (48, 53, 57, 60, 64), 69),
    "Gm9":     (31, 38, (43, 46, 50, 53, 57), 62),
    "C6":      (36, 43, (48, 52, 55, 57, 60), 64),
    "Bb#11":   (34, 41, (46, 50, 53, 57, 64), 69),
    "Gm7":     (31, 38, (43, 46, 50, 53, 58), 62),
    "Dm/F":    (41, 45, (50, 53, 57, 62, 65), 69),
    "Ebmaj7":  (39, 46, (51, 55, 58, 62, 67), 70),
    "Cadd9":   (36, 43, (48, 52, 55, 60, 62), 67),
    "Fmaj7":   (41, 48, (53, 57, 60, 64, 69), 72),
    "C/E":     (40, 48, (52, 55, 60, 62, 67), 72),
    "A":       (33, 40, (45, 49, 52, 57, 61), 64),
    "F/A":     (33, 41, (45, 48, 53, 57, 60), 65),
    "Dm/A":    (33, 45, (50, 53, 57, 62, 65), 69),
    "Dsus2":   (38, 45, (50, 52, 57, 62, 64), 69),
}

# 48 bars: Act I (0-15 Desolate), Act II (16-35 Tragic Surge & Climax), Act III (36-47 Catharsis & Coda)
PROGRESSION = [
    # Act I: Desolate Exposition (Bars 0..15)
    "Dm9", "Dm/C", "Bbmaj7", "A7sus4",
    "Dm", "Fmaj7/C", "Gm9", "A7b9",
    "Dm9", "C6", "Bb#11", "Gm7",
    "Dm/F", "Gm9", "Ebmaj7", "A7sus4",
    # Act II: Rising Surge (Bars 16..27) & Tragic-Heroic Climax (Bars 28..35)
    "Dm", "Bbmaj7", "Cadd9", "Dm9",
    "Fmaj7", "C/E", "Gm9", "A7sus4",
    "Bbmaj7", "Cadd9", "Dm9", "F/A",
    "Bbmaj7", "Gm9", "Dm/A", "A7sus4",
    "Dm", "Bbmaj7", "C6", "Dm9",
    # Act III: Catharsis & Lingering Coda (Bars 36..47)
    "Bbmaj7", "F/A", "Gm9", "Dm/F",
    "Ebmaj7", "Dm/F", "Gm7", "A7sus4",
    "Bbmaj7", "Gm9", "A7sus4", "Dsus2",
]
assert len(PROGRESSION) == BARS


def act_contour(bar: int) -> float:
    """Smooth 3-act emotional intensity curve across all 48 bars."""
    if bar < 16:
        return 0.62 + 0.24 * (bar / 15.0)
    if bar < 28:
        return 0.86 + 0.18 * ((bar - 16) / 11.0)
    if bar < 36:
        # Climax peak around bars 30-34
        return 1.04 + 0.14 * np.sin(np.pi * (bar - 28) / 7.5)
    # Act III: gradual tragic release into quiet coda
    return 1.02 - 0.44 * ((bar - 36) / 11.0)


@lru_cache(None)
def _piano_sample(key: int) -> np.ndarray:
    p = PIANO_CACHE / f"{key}.wav"
    x, sr = sf.read(p, always_2d=True)
    mono = x.mean(axis=1).astype(np.float32)
    if sr != SR:
        mono = resample_poly(mono, SR, sr).astype(np.float32)
    # Trim leading silence
    nz = np.flatnonzero(np.abs(mono) > 0.008 * np.max(np.abs(mono)))
    if len(nz):
        mono = mono[max(0, int(nz[0]) - 60):]
    peak = max(1e-5, float(np.max(np.abs(mono))))
    return mono / peak


def piano_note(midi: int, dur_sec: float) -> np.ndarray:
    nearest = min(PIANO_KEYS, key=lambda k: abs(k - midi))
    raw = _piano_sample(nearest)
    ratio = 2.0 ** ((midi - nearest) / 12.0)
    n = int((dur_sec + 1.15) * SR)
    idx = np.arange(n, dtype=np.float64) * ratio
    x = np.interp(idx, np.arange(len(raw), dtype=np.float64), raw, right=0.0).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    rel = np.exp(-np.maximum(t - dur_sec, 0.0) * 3.4)
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.18)
    return x * rel * fade_end


def bowed_string(midi: int, dur_sec: float, bright: float = 0.55, vib_rate: float = 4.9,
                 attack: float = 0.24, release: float = 0.45, detune: float = 0.0035) -> np.ndarray:
    """Lush bowed cello/viola/violin synthesis with rosin harmonics and expressive vibrato."""
    n = int((dur_sec + release + 0.15) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    vib_env = np.clip((t - 0.18) / 0.45, 0.0, 1.0)
    vib = 1.0 + 0.0055 * vib_env * np.sin(TAU * vib_rate * t)
    phase = np.cumsum(TAU * hz * vib / SR)
    # 3 detuned bowed voices with rich odd/even saw-like harmonics
    x = np.zeros(n, dtype=np.float32)
    for d, w in ((1.0 - detune, 0.36), (1.0, 0.42), (1.0 + detune * 1.15, 0.34)):
        p = phase * d
        v = (
            1.00 * np.sin(p)
            + 0.52 * np.sin(2.0 * p)
            + 0.34 * np.sin(3.0 * p)
            + 0.20 * np.sin(4.0 * p)
            + 0.13 * np.sin(5.0 * p)
            + 0.08 * np.sin(6.0 * p)
        )
        x += (v * w).astype(np.float32)
    cutoff = np.clip(hz * (2.6 + 4.8 * bright), 320.0, 5800.0)
    x = sosfilt(butter(2, cutoff, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env_a = 1.0 - np.exp(-t / max(0.02, attack))
    env_r = np.exp(-np.maximum(t - dur_sec, 0.0) / max(0.05, release))
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.12)
    return (x * env_a * env_r * fade_end * 0.42).astype(np.float32)


def brass_horn(midi: int, dur_sec: float, swell: float = 0.7) -> np.ndarray:
    """Solemn low French horn / brass pad for tragic climax."""
    n = int((dur_sec + 0.55) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    p = TAU * hz * t
    x = (
        1.00 * np.sin(p)
        + 0.68 * np.sin(2.0 * p)
        + 0.44 * np.sin(3.0 * p)
        + 0.26 * np.sin(4.0 * p)
        + 0.14 * np.sin(5.0 * p)
    ).astype(np.float32)
    cutoff = np.clip(hz * (3.2 + 2.8 * swell), 280.0, 2600.0)
    x = sosfilt(butter(2, cutoff, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env_a = 1.0 - np.exp(-t / 0.18)
    env_r = np.exp(-np.maximum(t - dur_sec, 0.0) / 0.34)
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.10)
    return (x * env_a * env_r * fade_end * 0.36).astype(np.float32)


def sub_pulse(midi: int, dur_sec: float, grit: float = 0.22) -> np.ndarray:
    """Deep cinematic sub-bass throb."""
    n = int((dur_sec + 0.25) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    p = TAU * hz * t
    x = (np.sin(p) + 0.38 * np.sin(2.0 * p) + grit * np.sin(3.0 * p)).astype(np.float32)
    x = np.tanh(x * (1.1 + grit)).astype(np.float32)
    x = sosfilt(butter(2, 260.0, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env = (1.0 - np.exp(-t / 0.015)) * np.exp(-t * 1.65) * np.exp(-np.maximum(t - dur_sec, 0.0) * 8.0)
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.05)
    return (x * env * fade_end * 0.65).astype(np.float32)


def distorted_guitar(midi: int, dur_sec: float, take: int, palm_mute: bool = False,
                     drive: float = 6.5, cents: float = 0.0) -> np.ndarray:
    """Heavy distorted electric guitar power-chord tone using FreePats FSBS Direct samples."""
    n = int((dur_sec + (0.14 if palm_mute else 0.45)) * SR)
    raw = guitar_sample(midi, n, take, soft=False, cents=cents).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    # Pre-emphasis + asymmetric tube overdrive + guitar cabinet lowpass
    hp = sosfilt(butter(2, 110.0, btype="highpass", fs=SR, output="sos"), raw)
    driven = np.tanh((hp * drive) + 0.12) - np.tanh(0.12)
    cab = sosfilt(butter(3, 2100.0 if palm_mute else 3400.0, btype="lowpass", fs=SR, output="sos"), driven)
    decay = np.exp(-t * (9.5 if palm_mute else 1.4)) * np.exp(-np.maximum(t - dur_sec, 0.0) * 14.0)
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.04)
    return (cab * decay * fade_end * 0.42).astype(np.float32)


def acoustic_pluck(midi: int, dur_sec: float, take: int, rng: np.random.Generator) -> np.ndarray:
    """Woody desolate plucked guitar/mandolin timbre inspired by Gustavo Santaolalla."""
    n = int((dur_sec + 0.85) * SR)
    raw = guitar_sample(midi, n, take, soft=True, cents=float(rng.uniform(-4.0, 4.0))).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    warm = sosfilt(butter(2, 3100.0, btype="lowpass", fs=SR, output="sos"), raw)
    env = np.exp(-t * 1.15) * np.exp(-np.maximum(t - dur_sec, 0.0) * 4.5) * np.minimum(1.0, (t[-1] - t) / 0.08)
    return (warm * env * 0.56).astype(np.float32)


def timpani_hit(midi: int, rng: np.random.Generator) -> np.ndarray:
    """Orchestral timpani boom for tragic-heroic punctuation and fill."""
    n = int(1.1 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    pitch_drop = hz * (1.0 + 0.14 * np.exp(-t * 28.0))
    p = np.cumsum(TAU * pitch_drop / SR)
    body = np.sin(p) + 0.42 * np.sin(1.50 * p) * np.exp(-t * 4.5) + 0.18 * np.sin(2.02 * p) * np.exp(-t * 7.5)
    mallet = sosfilt(butter(2, 420.0, btype="lowpass", fs=SR, output="sos"), rng.normal(size=n)) * np.exp(-t * 45.0) * 0.35
    env = (1.0 - np.exp(-t / 0.008)) * np.exp(-t * 2.9) * np.minimum(1.0, (t[-1] - t) / 0.10)
    return ((body * 0.62 + mallet) * env).astype(np.float32)


@lru_cache(None)
def _reverb_ir(decay_s: float = 2.4) -> np.ndarray:
    """Warm stereo hall impulse response for cinematic depth."""
    rng = np.random.default_rng(7601)
    n = int(decay_s * SR)
    t = np.arange(n, dtype=np.float32) / SR
    ir = np.zeros((n, 2), dtype=np.float32)
    for ch in range(2):
        noise = rng.normal(size=n).astype(np.float32)
        env = np.exp(-t * (5.2 / decay_s)) * (1.0 - np.exp(-t / 0.025))
        wet = sosfilt(butter(2, 2600.0, btype="lowpass", fs=SR, output="sos"), noise * env)
        wet = sosfilt(butter(2, 95.0, btype="highpass", fs=SR, output="sos"), wet)
        ir[:, ch] = wet
    ir /= max(1e-5, float(np.sqrt(np.sum(ir ** 2))))
    return ir


def add_reverb(y: np.ndarray, wet_mix: float, decay_s: float = 2.4) -> np.ndarray:
    """Circular convolution reverb so loop tail wraps seamlessly into beat 0."""
    if wet_mix <= 0.0:
        return y
    ir = _reverb_ir(decay_s)
    out = y.copy()
    for ch in range(2):
        conv = oaconvolve(y[:, ch], ir[:, ch], mode="full").astype(np.float32)
        tail = conv[SIZE:]
        wrapped = conv[:SIZE].copy()
        wrapped[:len(tail)] += tail
        out[:, ch] = y[:, ch] * (1.0 - wet_mix * 0.35) + wrapped * wet_mix
    return out


def render_stem(layer: int) -> None:
    rng = np.random.default_rng(7600 + layer * 137)
    y = np.zeros((SIZE, 2), dtype=np.float32)
    takes = [0] * 12

    def take(i: int) -> int:
        takes[i] += 1
        return takes[i]

    def add(at_beat: float, sig: np.ndarray, gain: float, pan: float = 0.0) -> None:
        start = round(at_beat * BEAT * SR) % SIZE
        g_l = gain * np.sqrt(max(0.0, 0.5 * (1.0 - pan)))
        g_r = gain * np.sqrt(max(0.0, 0.5 * (1.0 + pan)))
        if sig.ndim == 1:
            n = min(len(sig), SIZE - start)
            y[start:start + n, 0] += sig[:n] * g_l
            y[start:start + n, 1] += sig[:n] * g_r
            if n < len(sig):
                rem = len(sig) - n
                y[:rem, 0] += sig[n:] * g_l
                y[:rem, 1] += sig[n:] * g_r
        else:
            n = min(len(sig), SIZE - start)
            y[start:start + n] += sig[:n] * np.array([g_l, g_r], dtype=np.float32)
            if n < len(sig):
                rem = len(sig) - n
                y[:rem] += sig[n:] * np.array([g_l, g_r], dtype=np.float32)

    # =========================================================================
    # STEM 0: BED — Desolate Cello Pedal + Ghostly Harmonics + Sub-Harmony
    # =========================================================================
    if layer == 0:
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            # Deep cello root sustained across the bar
            add(b0, bowed_string(root, 4.05 * BEAT, bright=0.22 + 0.25 * (c - 0.6), attack=0.35, release=0.65), 0.34 * c, -0.14)
            # Subtle fifth / third drone swells in Act II & III
            if bar >= 8:
                tone = fifth if (bar % 2 == 0) else mid[1]
                add(b0 + (0.5 if bar % 3 == 0 else 0.0),
                    bowed_string(tone, 3.6 * BEAT, bright=0.30, attack=0.42, release=0.70), 0.22 * c, 0.18)
            # High ghostly harmonic pedal on every odd/climax bar
            if bar in range(4, 16, 3) or bar in range(16, 36, 2) or bar >= 42:
                harm = top + (12 if 28 <= bar <= 35 else 0)
                add(b0 + 0.25, bowed_string(harm, 3.4 * BEAT, bright=0.45, vib_rate=5.3, attack=0.55, release=0.9),
                    0.11 * c, 0.28 if bar % 2 == 0 else -0.28)
            # Soft sub-root warmth on act transitions & climax
            if bar % 4 == 0 or (24 <= bar <= 35):
                add(b0, sub_pulse(root, 3.8 * BEAT, grit=0.06), 0.16 * c, 0.0)
        y = add_reverb(y, 0.42, 2.8)

    # =========================================================================
    # STEM 1: DAILY — 《灰烬旷野》 (Ref: The Last of Us — Santaolalla)
    # =========================================================================
    elif layer == 1:
        # Expressive bar-by-bar plucked theme + solo cello counter-melody in Act II
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            # Unique rhythmic figure per bar so no two consecutive bars repeat mechanically
            if bar < 16:
                # Act I: Lonely desolate single-string motif with wide breathing space
                patterns = [
                    [(0.0, mid[2], 1.6), (1.5, mid[1], 1.1), (2.5, mid[0], 1.4)],
                    [(0.0, mid[3], 1.8), (2.0, mid[2], 0.9), (3.0, mid[1], 1.1)],
                    [(0.0, top, 2.0), (2.5, mid[3], 1.2), (3.5, mid[2], 0.8)],
                    [(0.0, mid[2], 1.2), (1.0, mid[1], 1.2), (2.5, mid[0], 1.7)],
                ]
                pat = patterns[(bar + (bar // 4)) % 4]
                for off, note_m, ln in pat:
                    hum = float(rng.uniform(-0.02, 0.02))
                    add(b0 + off + hum, acoustic_pluck(note_m, ln * BEAT, take(0), rng), 0.36 * c, -0.22)
                # Occasional mournful low bass pluck
                if bar % 2 == 0:
                    add(b0 + 0.02, acoustic_pluck(root + 12, 2.4 * BEAT, take(1), rng), 0.26 * c, 0.12)
            elif bar < 36:
                # Act II: Dual-guitar counterpoint + grieving solo cello entering at Bar 16!
                step_notes = [mid[0], mid[2], mid[3], top, mid[4], mid[2], mid[1], mid[0]]
                shift = (bar * 3) % len(step_notes)
                offs = [0.0, 0.75, 1.5, 2.0, 2.75, 3.5] if bar % 2 == 0 else [0.0, 0.5, 1.5, 2.5, 3.0, 3.5]
                for idx_o, off in enumerate(offs):
                    nm = step_notes[(shift + idx_o) % len(step_notes)]
                    if 28 <= bar <= 35 and idx_o in (0, 3):
                        nm += 12  # Soaring high register at climax
                    add(b0 + off + float(rng.uniform(-0.015, 0.015)),
                        acoustic_pluck(nm, 1.35 * BEAT, take(0), rng), 0.34 * c, -0.28)
                # Second guitar answering harmony on right channel
                ans_off = 1.0 if bar % 3 == 0 else 2.25
                add(b0 + ans_off, acoustic_pluck(top + (12 if bar >= 28 else 0), 2.1 * BEAT, take(1), rng), 0.27 * c, 0.32)
                # Grieving solo cello line across Act II
                cello_m = mid[2] if bar % 4 in (0, 2) else (mid[3] if bar % 4 == 1 else mid[1])
                if bar >= 28:
                    cello_m += 12
                add(b0 + 0.1, bowed_string(cello_m - 12, 3.7 * BEAT, bright=0.58 if bar >= 28 else 0.42,
                                           vib_rate=5.1, attack=0.22, release=0.50), 0.30 * c, 0.14)
            else:
                # Act III: Thinning back to fragile lone guitar + fading cello sigh
                if bar < 44:
                    add(b0, acoustic_pluck(mid[3] if bar % 2 == 0 else mid[2], 2.2 * BEAT, take(0), rng), 0.32 * c, -0.18)
                    add(b0 + 2.0, acoustic_pluck(mid[1], 1.8 * BEAT, take(0), rng), 0.26 * c, 0.18)
                    add(b0 + 0.25, bowed_string(root + 12, 3.2 * BEAT, bright=0.28, attack=0.38, release=0.75), 0.20 * c, 0.08)
                else:
                    # Final 4 bars Coda: sparse ringing farewell notes
                    coda_n = [top, mid[3], mid[2], mid[0] + 12][bar - 44]
                    add(b0 + (0.0 if bar < 47 else 0.5), acoustic_pluck(coda_n, 3.6 * BEAT, take(0), rng), 0.30 * c, 0.0)
        y = add_reverb(y, 0.38, 2.5)

    # =========================================================================
    # STEM 2: HOME — 《熄灯前的守望》 (Ref: This War of Mine + Sakamoto)
    # =========================================================================
    elif layer == 2:
        # Expressive real VSCO 2 Upright Piano — delicate refuge warmth with bittersweet gravity
        melody_arc = [
            # Act I (0-15): Fragile singing right-hand melody
            (69, 65), (67, 64), (65, 62), (64, 62),
            (69, 72), (67, 64), (65, 62), (64, 61),
            (69, 70), (67, 64), (65, 69), (62, 65),
            (69, 65), (67, 62), (70, 67), (64, 67),
            # Act II (16-35): Swelling bittersweet hope & octave climax
            (74, 69), (72, 69), (74, 72), (76, 74),
            (77, 72), (76, 72), (74, 70), (72, 69),
            (74, 77), (76, 74), (77, 81), (76, 72),
            (81, 77), (79, 74), (77, 74), (76, 72),
            (81, 77), (77, 74), (79, 76), (74, 69),
            # Act III (36-47): Tender release & soft Dsus2 resolution
            (74, 70), (72, 69), (70, 67), (69, 65),
            (70, 67), (69, 65), (67, 62), (64, 62),
            (65, 62), (62, 58), (64, 62), (62, 64),
        ]
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            m1, m2 = melody_arc[bar]
            # Left hand: Act I sparse fifths -> Act II flowing varied arpeggios -> Act III gentle open chords
            if bar < 16:
                add(b0, piano_note(root + 12, 3.4 * BEAT), 0.28 * c, -0.18)
                if bar % 2 == 1:
                    add(b0 + 1.5, piano_note(fifth + 12, 2.2 * BEAT), 0.22 * c, -0.10)
                add(b0 + 2.5, piano_note(mid[1], 1.4 * BEAT), 0.19 * c, -0.05)
            elif bar < 36:
                arp = [root + 12, fifth + 12, mid[0], mid[1], mid[2], mid[1], mid[3], mid[2]]
                stride = 0.5
                for k in range(8):
                    if bar < 24 and k in (3, 7):
                        continue
                    note_idx = (k + (bar % 3)) % len(arp)
                    vel = (0.26 if k == 0 else 0.18) * c * float(rng.uniform(0.90, 1.08))
                    add(b0 + k * stride + float(rng.uniform(-0.015, 0.015)),
                        piano_note(arp[note_idx], 1.4 * BEAT), vel, -0.22 + 0.04 * k)
            else:
                add(b0, piano_note(root + 12, 3.8 * BEAT), 0.24 * c, -0.14)
                if bar < 45:
                    add(b0 + 1.0, piano_note(mid[0], 2.8 * BEAT), 0.18 * c, -0.06)
                    add(b0 + 2.0, piano_note(mid[2], 2.0 * BEAT), 0.16 * c, 0.05)

            # Right hand singing melody (octave-doubled during climax bars 28..35!)
            t2 = 2.0 if bar % 3 != 2 else 2.5
            add(b0 + 0.02, piano_note(m1, (t2 - 0.1) * BEAT), 0.34 * c, 0.16)
            add(b0 + t2, piano_note(m2, (4.0 - t2) * BEAT), 0.29 * c, 0.22)
            if 28 <= bar <= 35:
                add(b0 + 0.03, piano_note(m1 - 12, (t2 - 0.1) * BEAT), 0.24 * c, 0.08)
                add(b0 + 1.0, piano_note(mid[3], 1.2 * BEAT), 0.20 * c, 0.14)
            elif bar % 4 == 2 and bar < 44:
                # Passing ornament grace note
                add(b0 + 3.5, piano_note(m2 + 2, 0.6 * BEAT), 0.20 * c, 0.25)
        y = add_reverb(y, 0.44, 2.7)

    # =========================================================================
    # STEM 3: ROAD — 《无尽焦土》 (Ref: 28 Days Later + On the Nature of Daylight)
    # =========================================================================
    elif layer == 3:
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            # Hypnotic clean electric guitar eighth-note road ostinato (varies pattern per bar)
            ost_notes = [mid[0], mid[2], mid[3], mid[2]] if bar % 2 == 0 else [mid[0], mid[1], mid[3], top]
            for e in range(8):
                if bar >= 44 and e >= 4:
                    continue
                nm = ost_notes[(e + (bar // 2)) % 4]
                if 28 <= bar <= 35 and e in (0, 4):
                    nm += 12
                acc = 1.15 if e in (0, 3, 6) else 0.78
                g_sig = guitar_sample(nm, int(0.65 * BEAT * SR), take(2), soft=True, cents=float(rng.uniform(-3, 3))).astype(np.float32)
                g_sig = sosfilt(butter(2, 3600.0, btype="lowpass", fs=SR, output="sos"), g_sig)
                t_g = np.arange(len(g_sig), dtype=np.float32) / SR
                g_sig *= np.exp(-t_g * 3.8)
                add(b0 + e * 0.5, g_sig, 0.24 * acc * c, -0.32 if e % 2 == 0 else 0.30)

            # Driving bass pulse
            bass_beats = [0.0, 1.5, 2.0, 3.5] if bar < 16 else [0.0, 0.5, 1.5, 2.0, 2.5, 3.5]
            if bar >= 42:
                bass_beats = [0.0, 2.0]
            for bb in bass_beats:
                add(b0 + bb, sub_pulse(root, 0.55 * BEAT, grit=0.18), 0.30 * c, 0.0)

            # Marching rim/kick pulse (enters softly in Act I bar 4, builds through Act II, strips in Act III)
            if 4 <= bar < 42:
                add(b0 + 0.0, drum_hit(2, take(3), 1.42, 10.0), 0.36 * c, 0.0)
                if bar >= 12:
                    add(b0 + 2.0, drum_hit(2, take(3), 1.46, 11.0), 0.32 * c, 0.0)
                if bar >= 16 and bar < 40:
                    # Marching snare backbeat
                    add(b0 + 1.0, drum_hit(3, take(4), 0.96, 7.5), 0.22 * c, -0.08)
                    add(b0 + 3.0, drum_hit(3, take(4), 1.00, 7.0), 0.26 * c, 0.08)
                if bar >= 24 and bar < 38:
                    # Subtle driving hi-hat / ride pulse
                    for h in range(8):
                        add(b0 + h * 0.5, drum_hit(5, take(5), 1.55, 24.0), (0.14 if h % 2 == 0 else 0.09) * c, 0.28)

            # Broad tragic string ensemble soaring over the highway (Act II & early Act III)
            if 12 <= bar < 44:
                s_note = top + (12 if 26 <= bar <= 35 else 0)
                s_bright = 0.72 if 28 <= bar <= 35 else 0.48
                add(b0, bowed_string(s_note, 3.95 * BEAT, bright=s_bright, vib_rate=5.4, attack=0.28, release=0.55),
                    0.34 * c, 0.20)
                if bar >= 20:
                    add(b0 + 0.5, bowed_string(mid[2] + (12 if bar >= 28 else 0), 3.4 * BEAT, bright=0.50,
                                               attack=0.32, release=0.55), 0.24 * c, -0.22)
        y = add_reverb(y, 0.36, 2.3)

    # =========================================================================
    # STEM 4: TENSION — 《暗影逼近》 (Ref: Sicario — The Beast + Time)
    # =========================================================================
    elif layer == 4:
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            # Oppressive cinematic heartbeat sub-pulse (doubles in climax bars 28..35!)
            hb = [0.0, 0.75, 2.0, 2.75] if 24 <= bar <= 35 else [0.0, 1.5, 2.5]
            if bar >= 42:
                hb = [0.0, 2.0]
            for h_at in hb:
                add(b0 + h_at, sub_pulse(root - 12 if root >= 36 else root, 0.42 * BEAT, grit=0.45), 0.42 * c, 0.0)

            # 3+3+2 menacing low bowed cello/bass ostinato (Act II onwards)
            if 8 <= bar < 44:
                for off, dur_b in ((0.0, 0.65), (1.5, 0.65), (3.0, 0.85)):
                    add(b0 + off, bowed_string(root, dur_b * BEAT, bright=0.62, attack=0.04, release=0.18),
                        0.32 * c, -0.18 if off == 0.0 else 0.18)

            # Unsettling minor-2nd / tritone bowed tension cluster (slowly tightening)
            clash_hi = mid[2] + 1  # Semitone rub!
            if bar % 2 == 0 or (24 <= bar <= 35):
                add(b0 + 0.25, bowed_string(mid[2], 3.5 * BEAT, bright=0.70, vib_rate=6.8, attack=0.30, release=0.45),
                    0.22 * c, -0.35)
                add(b0 + 0.50, bowed_string(clash_hi, 3.2 * BEAT, bright=0.75, vib_rate=7.4, attack=0.38, release=0.45),
                    0.20 * c, 0.35)

            # Low menacing brass horn swells in Act II climax
            if 20 <= bar <= 39 and bar % 2 == 0:
                add(b0, brass_horn(root + 12, 3.8 * BEAT, swell=0.85 if bar >= 28 else 0.55), 0.28 * c, 0.0)

            # Sparse metallic percussion ticks
            if bar >= 16 and bar < 42:
                for tk in (0.5, 2.25, 3.5):
                    add(b0 + tk, drum_hit(5, take(6), 1.9 + 0.1 * (bar % 3), 28.0), 0.14 * c,
                        -0.42 if tk < 2.0 else 0.42)
        y = add_reverb(y, 0.34, 2.6)

    # =========================================================================
    # STEM 5: FURY — 《背水一战》 (Ref: 28 Days Later Climax + Epic Tragic Rock)
    # =========================================================================
    elif layer == 5:
        for bar, cname in enumerate(PROGRESSION):
            b0 = bar * 4.0
            root, fifth, mid, top = CHORD_DEFS[cname]
            c = act_contour(bar)
            half_time = bar >= 36  # Act III dramatic half-time breakdown!

            # 1. Dual-tracked distorted electric guitar power chords (L + R)
            if not half_time:
                chugs = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]
                open_beats = {0.0, 2.0} if bar < 16 else {0.0, 1.5, 2.5}
                if 28 <= bar <= 35:
                    open_beats = {0.0, 1.0, 2.0, 3.0}
                for ch in chugs:
                    pm = ch not in open_beats
                    d_len = 0.36 if pm else 0.92
                    add(b0 + ch, distorted_guitar(root + 12, d_len * BEAT, take(7), pm, 7.2, -5.0), 0.34 * c, -0.58)
                    add(b0 + ch + 0.008, distorted_guitar(fifth + 12, d_len * BEAT, take(8), pm, 7.2, 6.0), 0.32 * c, 0.58)
            else:
                # Act III Half-Time massive ringing tragic power chords
                add(b0, distorted_guitar(root + 12, 3.6 * BEAT, take(7), False, 6.8, -5.0), 0.36 * c, -0.55)
                add(b0 + 0.01, distorted_guitar(fifth + 12, 3.6 * BEAT, take(8), False, 6.8, 6.0), 0.34 * c, 0.55)
                if bar < 44:
                    add(b0 + 2.0, distorted_guitar(root + 24, 1.8 * BEAT, take(7), False, 6.0, 3.0), 0.24 * c, 0.0)

            # 2. Heavy Drum Kit + Orchestral Timpani
            if not half_time:
                kicks = [0.0, 1.5, 2.0] if bar < 24 else [0.0, 0.5, 1.5, 2.0, 2.5, 3.25]
                for k_at in kicks:
                    add(b0 + k_at, drum_hit(2, take(3), 1.38, 10.5), 0.52 * c, 0.0)
                # Snare on 2 & 4
                add(b0 + 1.0, drum_hit(1, take(4), 0.96, 4.8), 0.44 * c, -0.06)
                add(b0 + 3.0, drum_hit(1, take(4), 1.00, 4.6), 0.46 * c, 0.06)
                # Crash on phrase downbeats, driving cymbals otherwise
                if bar % 4 == 0 or bar in (16, 28, 32):
                    add(b0, drum_hit(4, take(5), 0.98, 2.1), 0.36 * c, 0.28)
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(5), 1.48, 14.0), (0.20 if h % 2 == 0 else 0.13) * c, -0.26)
                # End-of-phrase mini drum fill on beat 3.5..3.75
                if bar % 4 == 3:
                    add(b0 + 3.5, drum_hit(0, take(4), 1.05, 6.0), 0.36 * c, -0.18)
                    add(b0 + 3.75, drum_hit(3, take(4), 0.85, 6.5), 0.38 * c, 0.22)
            else:
                # Half-time massive stomp: Kick on 1, Huge Snare + Timpani on 3!
                add(b0 + 0.0, drum_hit(2, take(3), 1.32, 9.0), 0.50 * c, 0.0)
                add(b0 + 0.0, timpani_hit(root, rng), 0.38 * c, -0.15)
                if bar < 46:
                    add(b0 + 2.0, drum_hit(1, take(4), 0.92, 4.0), 0.48 * c, 0.0)
                    add(b0 + 2.0, drum_hit(4, take(5), 0.94, 2.2), 0.32 * c, 0.22)
                if bar == 47:
                    add(b0 + 0.0, drum_hit(4, take(5), 0.90, 1.6), 0.40 * c, 0.0)

            # 3. Soaring Tragic-Heroic Anthem Strings + Brass (Act II & III!)
            if bar >= 16:
                hero_note = top + (12 if 24 <= bar <= 39 else 0)
                add(b0, bowed_string(hero_note, 3.8 * BEAT, bright=0.82, vib_rate=5.6, attack=0.14, release=0.45),
                    0.34 * c, 0.18)
                add(b0, brass_horn(mid[2] + (12 if 28 <= bar <= 35 else 0), 3.6 * BEAT, swell=0.92),
                    0.32 * c, -0.18)
        y = add_reverb(y, 0.24, 1.9)

    # =========================================================================
    # STEM 6: FILL — 1-Beat Orchestral Timpani + Snare-to-Tom Pickup on EVERY beat
    # =========================================================================
    elif layer == 6:
        for beat_idx in range(TOTAL_BEATS):
            cname = PROGRESSION[(beat_idx // 4) % BARS]
            root = CHORD_DEFS[cname][0]
            # Crisp 1-beat triplet/16th snare + tom + timpani roll leading into downbeat
            add(beat_idx + 0.00, timpani_hit(root, rng), 0.45, -0.12)
            add(beat_idx + 0.00, drum_hit(0, take(9), 1.02, 7.0), 0.42, -0.22)
            add(beat_idx + 0.25, drum_hit(0, take(9), 0.96, 7.0), 0.46, -0.05)
            add(beat_idx + 0.50, drum_hit(3, take(10), 0.92, 6.5), 0.52, 0.12)
            add(beat_idx + 0.75, drum_hit(3, take(10), 0.80, 6.0), 0.58, 0.28)
            add(beat_idx + 0.75, timpani_hit(root + 7, rng), 0.42, 0.15)
        y = add_reverb(y, 0.20, 1.5)

    # Calibrate comfortable RMS per stem matching red/blue cassette loudness + soft-clip safety ceiling
    y = sosfilt(butter(2, 30.0, btype="highpass", fs=SR, output="sos"), y, axis=0).astype(np.float32)
    cur_rms = max(1e-6, float(np.sqrt(np.mean(y ** 2))))
    target_rms_db = [-23.0, -24.0, -22.5, -21.0, -21.5, -18.5, -19.5][layer]
    y *= (10.0 ** (target_rms_db / 20.0)) / cur_rms
    ceiling = [0.48, 0.44, 0.48, 0.52, 0.50, 0.64, 0.62][layer]
    y = (ceiling * np.tanh(y / ceiling)).astype(np.float32)

    names = ["bed", "daily", "home", "road", "tension", "fury", "fill"]
    out_path = OUT / f"elegy_{names[layer]}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.35) as out:
        for i in range(0, SIZE, 4096):
            out.write(y[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(y ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(y)))))
    print(f"Wrote {out_path.name:18s} len={len(y)/SR:.3f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for k in PIANO_KEYS:
        _piano_sample(k)
    _reverb_ir(2.4)
    for track in range(7):
        render_stem(track)
    print("DONE elegy 7-stem render (76 BPM, 48 bars / 192 beats).", flush=True)
