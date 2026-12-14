"""Studio-grade 5-album 7-stem adaptive score renderer using real CC0 VSCO 2 CE orchestral/jazz/folk samples,
VSCO 2 Upright Piano, FreePats FSBS Direct Guitar, and VSCO 2 Percussion.

Albums (all 48 bars / 192 beats, 3-Act progression with bar-by-bar variation):
  - neon    : 《霓虹停电夜》   84 BPM, C Minor (90s Shanghai rain synth-noir + muted trumpet + solo violin)
  - alley   : 《旧弄堂的夏天》 82 BPM, A Minor / Pentatonic (harp + flute + upright piano + solo violin + war drums)
  - mist    : 《铁轨尽头的雾》 72 BPM, F# Phrygian Minor (Silent Hill fog + celesta + bowed cymbal + anvil + industrial)
  - ferry   : 《末班渡轮》     88 BPM, E Minor Jazz/Blues (muted trumpet + pizzicato bass + jazz piano + film noir)
  - requiem : 《焚城史诗》     80 BPM, G Minor Symphonic (full VSCO 2 strings + French horn + timpani + organ + rock)
"""
from functools import lru_cache
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly, oaconvolve

from fetch_piano import CACHE as PIANO_CACHE, KEYS as PIANO_KEYS
from ash_bank import RATE as SR, string as guitar_sample, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc

OUT = Path(__file__).resolve().parents[1] / "assets/audio/score"
BARS = 48
TOTAL_BEATS = BARS * 4
TAU = 2.0 * np.pi


def act_contour(bar: int) -> float:
    if bar < 16:
        return 0.64 + 0.22 * (bar / 15.0)
    if bar < 28:
        return 0.86 + 0.18 * ((bar - 16) / 11.0)
    if bar < 36:
        return 1.04 + 0.14 * np.sin(np.pi * (bar - 28) / 7.5)
    return 1.00 - 0.42 * ((bar - 36) / 11.0)


@lru_cache(None)
def _piano_raw(key: int) -> np.ndarray:
    x, sr = sf.read(PIANO_CACHE / f"{key}.wav", always_2d=True)
    mono = x.mean(axis=1).astype(np.float32)
    if sr != SR:
        mono = resample_poly(mono, SR, sr).astype(np.float32)
    nz = np.flatnonzero(np.abs(mono) > 0.008 * max(1e-5, float(np.max(np.abs(mono)))))
    if len(nz):
        mono = mono[max(0, int(nz[0]) - 60):]
    return (mono / max(1e-5, float(np.max(np.abs(mono))))).astype(np.float32)


def piano_note(midi: int, dur_sec: float, bright: float = 1.0) -> np.ndarray:
    nearest = min(PIANO_KEYS, key=lambda k: abs(k - midi))
    raw = _piano_raw(nearest)
    ratio = 2.0 ** ((midi - nearest) / 12.0)
    n = int((dur_sec + 1.05) * SR)
    x = np.interp(np.arange(n, dtype=np.float64) * ratio, np.arange(len(raw), dtype=np.float64), raw, right=0.0).astype(np.float32)
    if bright < 0.99:
        x = sosfilt(butter(2, 1200.0 + 4800.0 * bright, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    return (x * np.exp(-np.maximum(t - dur_sec, 0.0) * 3.2) * np.minimum(1.0, (t[-1] - t) / 0.14)).astype(np.float32)


def rhodes_note(midi: int, dur_sec: float, bell: float = 0.24) -> np.ndarray:
    """Warm vintage Rhodes / electric piano with gentle tremolo & tine shimmer."""
    n = int((dur_sec + 0.85) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    p = TAU * hz * t
    tine = bell * np.sin(7.0 * p) * np.exp(-t * 14.0)
    body = np.sin(p + 0.16 * np.sin(2.0 * p) * np.exp(-t * 4.5)) + 0.24 * np.sin(2.0 * p) * np.exp(-t * 2.2)
    trem = 0.88 + 0.12 * np.sin(TAU * 4.2 * t)
    env = (1.0 - np.exp(-t / 0.008)) * np.exp(-t * 0.72) * np.exp(-np.maximum(t - dur_sec, 0.0) * 4.2)
    return ((body + tine) * trem * env * np.minimum(1.0, (t[-1] - t) / 0.08) * 0.52).astype(np.float32)


def celesta_note(midi: int, dur_sec: float) -> np.ndarray:
    """Fragile Silent Hill music-box / celesta bell tone."""
    n = int((dur_sec + 0.95) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    p = TAU * hz * t
    x = (np.sin(p) + 0.34 * np.sin(2.756 * p) * np.exp(-t * 7.0) + 0.16 * np.sin(5.404 * p) * np.exp(-t * 14.0))
    env = (1.0 - np.exp(-t / 0.003)) * np.exp(-t * 1.9) * np.minimum(1.0, (t[-1] - t) / 0.08)
    return (x * env * 0.45).astype(np.float32)


def analog_pad(midi: int, dur_sec: float, cutoff_hz: float = 1100.0, wow: float = 0.004) -> np.ndarray:
    """Warm detuned analog synth / organ pad with subtle tape drift."""
    n = int((dur_sec + 0.7) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    drift = 1.0 + wow * np.sin(TAU * 0.42 * t + midi)
    ph = np.cumsum(TAU * hz * drift / SR)
    x = np.zeros(n, dtype=np.float32)
    for d, w in ((0.994, 0.35), (1.0, 0.40), (1.006, 0.35)):
        p = ph * d
        x += (w * (np.sin(p) + 0.46 * np.sin(2 * p) + 0.24 * np.sin(3 * p) + 0.14 * np.sin(4 * p))).astype(np.float32)
    x = sosfilt(butter(2, np.clip(cutoff_hz, 240.0, 4800.0), btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env = (1.0 - np.exp(-t / 0.38)) * np.exp(-np.maximum(t - dur_sec, 0.0) / 0.42) * np.minimum(1.0, (t[-1] - t) / 0.10)
    return (x * env * 0.38).astype(np.float32)


def synth_bass(midi: int, dur_sec: float, cutoff_hz: float = 680.0, grit: float = 0.35) -> np.ndarray:
    """Punchy Moog-style analog bass / sub-bass."""
    n = int((dur_sec + 0.18) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    p = TAU * hz * t
    x = (np.sin(p) + 0.58 * np.sin(2 * p) + 0.34 * np.sin(3 * p) + 0.22 * np.sin(4 * p)).astype(np.float32)
    x = np.tanh(x * (1.2 + grit * 2.0)).astype(np.float32)
    x = sosfilt(butter(2, np.clip(cutoff_hz, 160.0, 2600.0), btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env = (1.0 - np.exp(-t / 0.008)) * np.exp(-t * 2.1) * np.exp(-np.maximum(t - dur_sec, 0.0) * 12.0)
    return (x * env * np.minimum(1.0, (t[-1] - t) / 0.04) * 0.62).astype(np.float32)


def distorted_guitar(midi: int, dur_sec: float, take: int, palm_mute: bool = False, drive: float = 7.0, cents: float = 0.0) -> np.ndarray:
    n = int((dur_sec + (0.14 if palm_mute else 0.45)) * SR)
    raw = guitar_sample(midi, n, take, soft=False, cents=cents).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    hp = sosfilt(butter(2, 105.0, btype="highpass", fs=SR, output="sos"), raw)
    drv = np.tanh(hp * drive + 0.14) - np.tanh(0.14)
    cab = sosfilt(butter(3, 2100.0 if palm_mute else 3500.0, btype="lowpass", fs=SR, output="sos"), drv)
    env = np.exp(-t * (9.5 if palm_mute else 1.35)) * np.exp(-np.maximum(t - dur_sec, 0.0) * 14.0)
    return (cab * env * np.minimum(1.0, (t[-1] - t) / 0.04) * 0.42).astype(np.float32)


def clean_guitar(midi: int, dur_sec: float, take: int, rng: np.random.Generator, lp_hz: float = 3400.0) -> np.ndarray:
    n = int((dur_sec + 0.85) * SR)
    raw = guitar_sample(midi, n, take, soft=True, cents=float(rng.uniform(-4.0, 4.0))).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    x = sosfilt(butter(2, lp_hz, btype="lowpass", fs=SR, output="sos"), raw)
    env = np.exp(-t * 1.1) * np.exp(-np.maximum(t - dur_sec, 0.0) * 4.5) * np.minimum(1.0, (t[-1] - t) / 0.08)
    return (x * env * 0.56).astype(np.float32)


@lru_cache(None)
def _hall_ir(decay_s: float = 2.4) -> np.ndarray:
    rng = np.random.default_rng(int(decay_s * 1000) + 91)
    n = int(decay_s * SR)
    t = np.arange(n, dtype=np.float32) / SR
    ir = np.zeros((n, 2), dtype=np.float32)
    for ch in range(2):
        noise = rng.normal(size=n).astype(np.float32)
        env = np.exp(-t * (5.0 / decay_s)) * (1.0 - np.exp(-t / 0.025))
        wet = sosfilt(butter(2, 2800.0, btype="lowpass", fs=SR, output="sos"), noise * env)
        wet = sosfilt(butter(2, 90.0, btype="highpass", fs=SR, output="sos"), wet)
        ir[:, ch] = wet
    ir /= max(1e-5, float(np.sqrt(np.sum(ir ** 2))))
    return ir


def apply_reverb(y: np.ndarray, size: int, wet_mix: float, decay_s: float = 2.4) -> np.ndarray:
    if wet_mix <= 0.0:
        return y
    ir = _hall_ir(decay_s)
    out = y.copy()
    for ch in range(2):
        conv = oaconvolve(y[:, ch], ir[:, ch], mode="full").astype(np.float32)
        tail = conv[size:]
        wrapped = conv[:size].copy()
        wrapped[:len(tail)] += tail
        out[:, ch] = y[:, ch] * (1.0 - wet_mix * 0.34) + wrapped * wet_mix
    return out


# =============================================================================
# 5 DISTINCT ALBUM SPECIFICATIONS (Each with 48-bar 3-Act harmonic progression)
# =============================================================================
def build_chords(root_midi: int, mode: str) -> list[tuple[int, int, tuple[int, ...], int]]:
    """Generate a 48-bar 3-act chord sequence tailored to the key & mode."""
    # Scale degrees relative to tonic in semitones
    if mode == "phrygian":
        # F# Phrygian minor (dark b2 G natural)
        degs = [
            (0, (0, 3, 7, 10, 14)), (1, (1, 5, 8, 12, 15)), (-2, (-2, 2, 5, 10, 12)), (-4, (-4, 0, 3, 7, 10)),
            (5, (5, 8, 12, 15, 19)), (3, (3, 7, 10, 14, 17)), (7, (7, 10, 14, 17, 19)), (1, (1, 5, 8, 12, 14)),
        ]
    elif mode == "jazz":
        # E Minor jazz/blues (Em9, Am9, D13, Gmaj9, Cmaj9, F#m7b5, B7b9, Em11)
        degs = [
            (0, (0, 3, 7, 10, 14)), (5, (5, 8, 12, 15, 19)), (-2, (-2, 2, 5, 9, 12)), (3, (3, 7, 10, 14, 17)),
            (8, (8, 12, 15, 19, 22)), (2, (2, 5, 8, 12, 15)), (7, (7, 11, 14, 17, 20)), (0, (0, 5, 7, 10, 14)),
        ]
    elif mode == "pentatonic":
        # A Minor / Eastern pentatonic Aeolian
        degs = [
            (0, (0, 3, 7, 10, 14)), (-2, (-2, 2, 5, 10, 12)), (8, (8, 12, 15, 19, 22)), (5, (5, 8, 12, 15, 19)),
            (3, (3, 7, 10, 14, 17)), (7, (7, 10, 14, 17, 19)), (8, (8, 12, 15, 19, 20)), (7, (7, 11, 14, 17, 19)),
        ]
    else:
        # Cinematic Minor / Dorian (C Minor for Neon, G Minor for Requiem)
        degs = [
            (0, (0, 3, 7, 10, 14)), (-2, (-2, 2, 5, 10, 14)), (8, (8, 12, 15, 19, 22)), (7, (7, 10, 14, 17, 20)),
            (5, (5, 8, 12, 15, 19)), (3, (3, 7, 10, 14, 17)), (1, (1, 5, 8, 12, 15)), (7, (7, 11, 14, 17, 19)),
        ]
    # 48-bar 3-Act form (no mechanical 4-bar repeat!)
    pattern = [
        # Act I (0-15): Desolate exposition
        0, 1, 2, 3,  0, 5, 4, 7,  0, 2, 5, 4,  3, 4, 6, 7,
        # Act II (16-35): Rising surge & dramatic climax
        0, 2, 1, 0,  5, 1, 4, 7,  2, 1, 0, 5,  2, 4, 0, 7,  0, 2, 5, 0,
        # Act III (36-47): Catharsis & lingering coda
        2, 5, 4, 0,  6, 0, 4, 7,  2, 4, 3, 0,
    ]
    out = []
    for idx in pattern:
        rb, intervals = degs[idx]
        bass = root_midi + rb
        fifth = bass + 7
        mid = tuple(root_midi + 12 + iv for iv in intervals)
        top = mid[-1] + 5
        out.append((bass, fifth, mid, top))
    return out


ALBUM_CONFIGS = {
    "neon":    {"bpm": 84.0, "root": 36, "mode": "minor",      "seed": 8400, "title": "霓虹停电夜"},
    "alley":   {"bpm": 82.0, "root": 33, "mode": "pentatonic", "seed": 8200, "title": "旧弄堂的夏天"},
    "mist":    {"bpm": 72.0, "root": 30, "mode": "phrygian",   "seed": 7200, "title": "铁轨尽头的雾"},
    "ferry":   {"bpm": 88.0, "root": 40, "mode": "jazz",       "seed": 8800, "title": "末班渡轮"},
    "requiem": {"bpm": 80.0, "root": 31, "mode": "minor",      "seed": 8000, "title": "焚城史诗"},
}


def render_album_stem(album_id: str, layer: int) -> None:
    cfg = ALBUM_CONFIGS[album_id]
    bpm = cfg["bpm"]
    beat = 60.0 / bpm
    size = round(TOTAL_BEATS * beat * SR)
    rng = np.random.default_rng(cfg["seed"] + layer * 97)
    chords = build_chords(cfg["root"], cfg["mode"])
    y = np.zeros((size, 2), dtype=np.float32)
    takes = [0] * 12

    def take(i: int) -> int:
        takes[i] += 1
        return takes[i]

    def add(at_beat: float, sig: np.ndarray, gain: float, pan: float = 0.0) -> None:
        start = round(at_beat * beat * SR) % size
        g_l = gain * np.sqrt(max(0.0, 0.5 * (1.0 - pan)))
        g_r = gain * np.sqrt(max(0.0, 0.5 * (1.0 + pan)))
        n = min(len(sig), size - start)
        y[start:start + n, 0] += sig[:n] * g_l
        y[start:start + n, 1] += sig[:n] * g_r
        if n < len(sig):
            rem = len(sig) - n
            y[:rem, 0] += sig[n:] * g_l
            y[:rem, 1] += sig[n:] * g_r

    # Expressive 48-bar melodic contour degree offsets (distinct story per album!)
    mel_offsets = [
        # Act I: quiet questioning motif
        2, 1, 0, 2,  3, 2, 1, 0,  2, 4, 3, 1,  2, 1, 0, 3,
        # Act II: rising heroic/emotional surge -> climax (28..35)
        4, 3, 4, 5,  6, 5, 4, 3,  4, 6, 7, 5,  7, 6, 7, 5,  7, 6, 5, 4,
        # Act III: poignant descent & quiet resolution
        4, 3, 2, 1,  2, 1, 0, 2,  1, 0, 2, 0,
    ]

    # =========================================================================
    # STEM 0: BED — Album-specific harmonic foundation (Real Cello / Analog Pad / Organ / Bass)
    # =========================================================================
    if layer == 0:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            if album_id == "neon":
                add(b0, analog_pad(bass + 12, 4.0 * beat, 950.0 + 450.0 * (c - 0.6), 0.005), 0.42 * c, -0.18)
                add(b0 + 0.1, analog_pad(mid[2], 3.8 * beat, 1300.0, 0.004), 0.28 * c, 0.22)
                if bar >= 16:
                    add(b0, play_inst("cello_sus", bass + 12, 3.9 * beat, 0.25, 0.45, 3600.0), 0.34 * c, 0.0)
            elif album_id == "alley":
                add(b0, play_inst("cello_sus", bass + 12, 4.0 * beat, 0.28, 0.55, 3800.0), 0.44 * c, -0.15)
                if bar % 2 == 0 or bar >= 16:
                    add(b0 + 0.5, play_inst("harp", mid[bar % 3], 2.8 * beat, 0.008, 0.75, 6200.0), 0.26 * c, 0.26)
                if bar >= 24:
                    add(b0, play_inst("violin_ens", mid[3], 3.8 * beat, 0.35, 0.55, 4500.0), 0.22 * c, 0.18)
            elif album_id == "mist":
                add(b0, play_inst("cello_sus", bass + 12, 4.1 * beat, 0.40, 0.65, 2200.0), 0.42 * c, -0.10)
                add(b0, analog_pad(bass, 4.0 * beat, 420.0, 0.006), 0.28 * c, 0.0)
                if bar % 4 == 0:
                    add(b0 + 0.2, play_perc("bowcym", 0.78 + 0.06 * (bar % 3), 1.4), 0.22 * c, 0.35 if bar % 8 == 0 else -0.35)
            elif album_id == "ferry":
                # Subtle late-night upright jazz bass & warm room pad
                walk = [bass, fifth, bass + 3, fifth - 2] if bar % 2 == 0 else [bass, bass + 5, bass + 7, bass + 10]
                for step in range(4):
                    if bar >= 44 and step >= 2:
                        continue
                    add(b0 + step, play_inst("bass_pizz", walk[step], 0.9 * beat, 0.008, 0.28, 2800.0), 0.46 * c, -0.08)
                add(b0, analog_pad(mid[1], 3.9 * beat, 820.0, 0.003), 0.20 * c, 0.16)
            elif album_id == "requiem":
                # Solemn Interstellar pipe-organ + real Cello section!
                add(b0, analog_pad(bass, 4.05 * beat, 760.0 + 400.0 * (c - 0.6), 0.0015), 0.36 * c, 0.0)
                add(b0, play_inst("cello_sus", bass + 12, 4.0 * beat, 0.28, 0.55, 4200.0), 0.46 * c, -0.18)
                if bar >= 12:
                    add(b0 + 0.25, play_inst("horn_sus", mid[0], 3.6 * beat, 0.22, 0.45, 3200.0), 0.28 * c, 0.22)
        y = apply_reverb(y, size, 0.44, 2.7)

    # =========================================================================
    # STEM 1: DAILY — Distinct acoustic/featured lead per album
    # =========================================================================
    elif layer == 1:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            m_deg = mel_offsets[bar]
            lead_n = mid[m_deg % len(mid)] + (12 if m_deg >= 5 else 0)
            ans_n = mid[(m_deg + 2) % len(mid)] + (12 if bar >= 28 else 0)
            if album_id == "neon":
                # Blade Runner Blues: lonely Rhodes chords + weeping real muted trumpet!
                for k_i, off in enumerate((0.0, 1.5, 2.75) if bar % 2 == 0 else (0.0, 2.0, 3.25)):
                    add(b0 + off, rhodes_note(mid[(k_i + bar) % len(mid)], 1.6 * beat, 0.28), 0.34 * c, -0.24)
                if bar >= 8 and bar < 46 and (bar % 2 == 0 or 24 <= bar <= 35):
                    add(b0 + 0.5, play_inst("trumpet_mute", lead_n, 2.8 * beat, 0.14, 0.45, 4200.0), 0.38 * c, 0.24)
            elif album_id == "alley":
                # Nostalgic summer alley: clean folk guitar + real concert harp + expressive flute!
                offs = (0.0, 0.75, 1.5, 2.5, 3.25) if bar < 36 else (0.0, 1.5, 3.0)
                for idx_o, off in enumerate(offs):
                    nm = mid[(idx_o + bar) % len(mid)]
                    add(b0 + off, clean_guitar(nm, 1.2 * beat, take(0), rng, 3600.0), 0.34 * c, -0.26)
                if bar >= 12 and bar < 44:
                    add(b0 + 0.25, play_inst("flute", lead_n + (12 if lead_n < 67 else 0), 2.4 * beat, 0.12, 0.38, 6400.0),
                        0.36 * c, 0.22)
                if bar >= 24 and bar < 40:
                    add(b0 + 2.0, play_inst("harp", ans_n + 12, 1.8 * beat, 0.008, 0.65, 7200.0), 0.28 * c, -0.18)
            elif album_id == "mist":
                # Silent Hill 2: desolate clean electric guitar + fragile celesta + solo violin lament
                for off, nm in ((0.0, mid[0]), (1.5, mid[2]), (2.5, lead_n), (3.5, mid[1])):
                    if bar >= 44 and off > 1.5:
                        continue
                    add(b0 + off + float(rng.uniform(-0.02, 0.02)), clean_guitar(nm, 1.8 * beat, take(0), rng, 2600.0), 0.36 * c, -0.28)
                if bar >= 16 and bar < 42:
                    add(b0 + 0.5, play_inst("solo_violin", lead_n, 3.2 * beat, 0.24, 0.52, 4800.0), 0.34 * c, 0.25)
                if bar % 3 == 0:
                    add(b0 + 2.0, celesta_note(top + 12, 1.5 * beat), 0.22 * c, 0.32)
            elif album_id == "ferry":
                # Cowboy Bebop Space Lion: sultry real muted trumpet blues solo + nocturnal guitar comp
                if bar < 46:
                    add(b0 + (0.25 if bar % 2 == 0 else 0.75),
                        play_inst("trumpet_mute", lead_n, 2.2 * beat, 0.10, 0.36, 4600.0), 0.44 * c, 0.16)
                    if bar >= 16 and bar < 40:
                        add(b0 + 2.5, play_inst("trumpet_mute", ans_n, 1.3 * beat, 0.08, 0.30, 4800.0), 0.34 * c, 0.22)
                for st in (0.0, 1.5, 3.0):
                    add(b0 + st, clean_guitar(mid[(int(st) + bar) % len(mid)], 0.9 * beat, take(1), rng, 2900.0), 0.24 * c, -0.32)
            elif album_id == "requiem":
                # Interstellar: lone high piano echoes + weeping real solo violin!
                for k_i, off in enumerate((0.0, 1.0, 2.0, 3.0)):
                    if bar >= 44 and k_i >= 2:
                        continue
                    add(b0 + off, piano_note(mid[(k_i + bar) % len(mid)] + (12 if bar >= 24 else 0), 1.4 * beat, 0.85), 0.32 * c, -0.20)
                if bar >= 8 and bar < 44:
                    add(b0 + 0.2, play_inst("solo_violin", lead_n + (12 if 28 <= bar <= 35 else 0), 3.4 * beat, 0.20, 0.50, 5600.0),
                        0.40 * c, 0.22)
        y = apply_reverb(y, size, 0.42, 2.6)

    # =========================================================================
    # STEM 2: HOME — Intimate shelter refuge (Real Piano / Harp / Solo Violin / Rhodes / Celesta)
    # =========================================================================
    elif layer == 2:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            m_deg = mel_offsets[bar]
            m1 = mid[m_deg % len(mid)] + (12 if m_deg >= 4 else 0)
            m2 = mid[(m_deg + 1) % len(mid)] + (12 if bar >= 24 else 0)
            if album_id == "neon":
                # In the Mood for Love / City Pop slow ballad: lush Rhodes + solo violin!
                for idx_n, nm in enumerate(mid[:4]):
                    add(b0 + idx_n * 0.06, rhodes_note(nm, 3.6 * beat, 0.20), 0.22 * c, -0.22 + 0.14 * idx_n)
                add(b0 + 0.25, play_inst("solo_violin", m1, 2.6 * beat, 0.18, 0.45, 5200.0), 0.38 * c, 0.18)
                if bar >= 16 and bar < 44:
                    add(b0 + 2.5, rhodes_note(m2, 1.5 * beat, 0.28), 0.28 * c, -0.16)
            elif album_id == "alley":
                # Real Upright Piano + Real Concert Harp + Expressive Flute duet!
                add(b0, piano_note(bass + 12, 3.5 * beat, 0.82), 0.30 * c, -0.18)
                for k in range(6 if bar >= 16 else 3):
                    add(b0 + k * 0.5, play_inst("harp", mid[(k + bar) % len(mid)] + (12 if k >= 4 else 0),
                                                1.8 * beat, 0.006, 0.72, 6800.0), 0.24 * c, -0.28 + 0.10 * k)
                add(b0 + 0.04, piano_note(m1, 2.2 * beat, 0.90), 0.34 * c, 0.15)
                add(b0 + 2.0, piano_note(m2, 1.8 * beat, 0.85), 0.28 * c, 0.20)
                if 16 <= bar <= 39:
                    add(b0 + 0.5, play_inst("flute", m1 + (12 if m1 < 68 else 0), 2.8 * beat, 0.14, 0.42, 6200.0), 0.30 * c, 0.26)
            elif album_id == "mist":
                # Alone in the Town: fragile music-box celesta + warm Rhodes + soft harp
                for k, off in enumerate((0.0, 1.0, 2.0, 2.75, 3.5)):
                    if bar >= 44 and k >= 3:
                        continue
                    add(b0 + off, celesta_note(mid[(k + bar) % len(mid)] + 12, 1.4 * beat), 0.30 * c, 0.24 if k % 2 == 0 else -0.24)
                add(b0, rhodes_note(mid[0], 3.8 * beat, 0.14), 0.28 * c, -0.15)
                add(b0 + 0.08, rhodes_note(mid[2], 3.6 * beat, 0.14), 0.24 * c, 0.15)
                if 16 <= bar <= 36:
                    add(b0 + 0.5, play_inst("harp", m1 + 12, 2.4 * beat, 0.008, 0.70, 5800.0), 0.26 * c, 0.0)
            elif album_id == "ferry":
                # Bill Evans late-night jazz piano + gentle ride brush!
                for idx_n, nm in enumerate(mid[:4]):
                    add(b0 + idx_n * 0.03, piano_note(nm, 3.2 * beat, 0.78), 0.22 * c, -0.20 + 0.12 * idx_n)
                add(b0 + 0.5, piano_note(m1, 1.8 * beat, 0.88), 0.34 * c, 0.22)
                add(b0 + 2.33, piano_note(m2, 1.5 * beat, 0.84), 0.28 * c, 0.26)
                # Subtle jazz swing ride shimmer
                for r_at in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                    if bar < 44:
                        add(b0 + r_at, drum_hit(5, take(5), 1.65, 22.0), (0.14 if r_at in (0.0, 2.0) else 0.09) * c, 0.34)
            elif album_id == "requiem":
                # Intimate Max Richter chamber string quartet (Cello + Violin Ensemble + Piano)
                add(b0, play_inst("cello_sus", mid[0] - 12, 3.9 * beat, 0.22, 0.52, 4200.0), 0.38 * c, -0.26)
                add(b0 + 0.15, play_inst("violin_ens", m1, 3.6 * beat, 0.24, 0.52, 5400.0), 0.38 * c, 0.24)
                for k in range(4 if bar < 16 else 8):
                    if bar >= 44 and k >= 4:
                        continue
                    add(b0 + k * (1.0 if bar < 16 else 0.5), piano_note(mid[(k + bar) % len(mid)], 1.2 * beat, 0.82), 0.22 * c, 0.0)
        y = apply_reverb(y, size, 0.45, 2.8)

    # =========================================================================
    # STEM 3: ROAD — Driving cruise momentum (Bass + Rhythm + Soaring Strings/Brass/Synth)
    # =========================================================================
    elif layer == 3:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            m_deg = mel_offsets[bar]
            soar = mid[m_deg % len(mid)] + (12 if 24 <= bar <= 35 else 0)
            if album_id == "neon":
                # Nightcall: driving 8th-note Moog synthwave bass + gated snare + retro lead
                for e in range(8):
                    if bar >= 44 and e >= 4:
                        continue
                    bn = bass + (12 if e % 2 == 1 and bar >= 16 else 0)
                    add(b0 + e * 0.5, synth_bass(bn, 0.42 * beat, 820.0 + 400.0 * (c - 0.6), 0.32), 0.36 * c, 0.0)
                if 4 <= bar < 42:
                    add(b0 + 0.0, drum_hit(2, take(2), 1.38, 10.0), 0.42 * c, 0.0)
                    add(b0 + 2.0, drum_hit(2, take(2), 1.40, 10.0), 0.38 * c, 0.0)
                    if bar >= 12:
                        add(b0 + 1.0, drum_hit(1, take(3), 0.94, 4.5), 0.34 * c, 0.0)
                        add(b0 + 3.0, drum_hit(1, take(3), 0.96, 4.5), 0.36 * c, 0.0)
                if 16 <= bar < 42:
                    add(b0, play_inst("trumpet_mute", soar, 3.4 * beat, 0.14, 0.42, 4800.0), 0.34 * c, 0.20)
            elif album_id == "alley":
                # Folk-rock road: strummed clean guitar + walking bass + soaring solo violin & strings
                for e in range(8):
                    if bar >= 44 and e >= 4:
                        continue
                    add(b0 + e * 0.5, clean_guitar(mid[(e + bar) % len(mid)], 0.7 * beat, take(0), rng, 3800.0),
                        (0.30 if e in (0, 3, 6) else 0.20) * c, -0.28 if e % 2 == 0 else 0.28)
                for bb in (0.0, 1.5, 2.0, 3.5):
                    add(b0 + bb, synth_bass(bass, 0.55 * beat, 440.0, 0.12), 0.34 * c, 0.0)
                if 8 <= bar < 42:
                    add(b0 + 0.0, drum_hit(2, take(2), 1.42, 10.5), 0.36 * c, 0.0)
                    add(b0 + 2.0, drum_hit(2, take(2), 1.42, 10.5), 0.32 * c, 0.0)
                    if bar >= 16:
                        add(b0 + 1.0, drum_hit(3, take(3), 0.98, 7.0), 0.26 * c, -0.06)
                        add(b0 + 3.0, drum_hit(3, take(3), 1.00, 7.0), 0.28 * c, 0.06)
                if 12 <= bar < 44:
                    add(b0, play_inst("violin_ens", soar, 3.8 * beat, 0.24, 0.50, 5600.0), 0.36 * c, 0.18)
            elif album_id == "mist":
                # NIN Ghosts: minimalist cold pulse + brooding bass + solo violin sustained line
                for e in (0.0, 1.5, 2.0, 3.0):
                    add(b0 + e, synth_bass(bass, 0.65 * beat, 360.0, 0.28), 0.38 * c, 0.0)
                if 4 <= bar < 42:
                    add(b0 + 0.0, drum_hit(2, take(2), 1.32, 9.5), 0.38 * c, 0.0)
                    add(b0 + 2.5, drum_hit(2, take(2), 1.36, 10.0), 0.30 * c, 0.0)
                    if bar >= 16:
                        add(b0 + 1.0, drum_hit(3, take(3), 0.88, 8.5), 0.26 * c, -0.18)
                        add(b0 + 3.0, play_perc("brake", 1.15, 6.0), 0.20 * c, 0.28)
                if 12 <= bar < 44:
                    add(b0 + 0.2, play_inst("solo_violin", soar, 3.6 * beat, 0.26, 0.55, 4400.0), 0.36 * c, 0.15)
            elif album_id == "ferry":
                # Cowboy Bebop Road to the West: groovy walking upright bass + swing guitar + horn/flute!
                walk = [bass, bass + 3, bass + 5, bass + 7, bass + 10, bass + 7, bass + 5, bass + 2]
                for st in range(4):
                    add(b0 + st, play_inst("bass_pizz", walk[(st + bar) % 8], 0.85 * beat, 0.008, 0.26, 3000.0), 0.44 * c, -0.12)
                for g_at in (0.0, 1.67, 2.67):
                    add(b0 + g_at, clean_guitar(mid[(int(g_at) + bar) % len(mid)], 0.75 * beat, take(0), rng, 3400.0), 0.28 * c, 0.30)
                if bar < 42:
                    for r_at in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                        add(b0 + r_at, drum_hit(5, take(5), 1.58, 19.0), (0.18 if r_at in (0.0, 2.0) else 0.12) * c, 0.30)
                    add(b0 + 1.0, drum_hit(3, take(3), 1.04, 7.5), 0.24 * c, -0.10)
                    add(b0 + 3.0, drum_hit(3, take(3), 1.04, 7.5), 0.26 * c, 0.10)
                if 16 <= bar < 40:
                    add(b0 + 0.33, play_inst("flute" if bar % 2 == 0 else "trumpet_mute", soar, 2.4 * beat, 0.10, 0.34, 5200.0), 0.34 * c, -0.18)
            elif album_id == "requiem":
                # Hans Zimmer Time: relentless expanding orchestral ostinato!
                for e in range(8):
                    if bar >= 44 and e >= 4:
                        continue
                    add(b0 + e * 0.5, piano_note(mid[(e + bar) % len(mid)], 0.75 * beat, 0.88), (0.28 if e % 2 == 0 else 0.20) * c, -0.22)
                add(b0, play_inst("cello_sus", bass + 12, 3.9 * beat, 0.16, 0.45, 4800.0), 0.38 * c, -0.24)
                if bar >= 12:
                    add(b0, play_inst("horn_sus", mid[0], 3.7 * beat, 0.18, 0.45, 3600.0), 0.34 * c, 0.20)
                if bar >= 20:
                    add(b0, play_inst("violin_ens", soar + (12 if bar >= 28 else 0), 3.9 * beat, 0.20, 0.50, 6200.0), 0.38 * c, 0.26)
                if 16 <= bar < 42:
                    add(b0 + 0.0, play_perc("timp_mf", 0.95, 2.6), 0.38 * c, 0.0)
                    add(b0 + 2.0, drum_hit(2, take(2), 1.38, 10.0), 0.34 * c, 0.0)
        y = apply_reverb(y, size, 0.36, 2.3)

    # =========================================================================
    # STEM 4: TENSION — Real Tremolo Strings / Heartbeat / Industrial Metal / Brass Dread
    # =========================================================================
    elif layer == 4:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            hb = (0.0, 0.75, 2.0, 2.75) if 24 <= bar <= 35 else (0.0, 1.5, 2.5)
            for h_at in hb:
                add(b0 + h_at, synth_bass(bass, 0.42 * beat, 260.0, 0.50), 0.42 * c, 0.0)
            # Real VSCO 2 Cello & Violin Tremolo dissonance!
            add(b0, play_inst("cello_trem", bass + 12, 3.8 * beat, 0.16, 0.35, 3800.0), 0.38 * c, -0.24)
            if bar >= 8:
                add(b0 + 0.25, play_inst("violin_trem", mid[2] + (1 if bar % 2 == 0 else 0), 3.5 * beat, 0.22, 0.38, 5200.0),
                    0.30 * c, 0.28)
            if album_id == "mist":
                if bar % 2 == 0:
                    add(b0 + 0.5, play_perc("anvil", 0.92 + 0.08 * (bar % 3), 2.2), 0.26 * c, -0.38)
                if bar >= 16:
                    add(b0 + 2.25, play_perc("brake", 0.85, 3.0), 0.24 * c, 0.38)
            elif album_id == "ferry":
                for st in (0.0, 1.5, 3.0):
                    add(b0 + st, play_inst("bass_pizz", bass + (1 if st == 1.5 else 0), 0.65 * beat, 0.008, 0.22, 2600.0), 0.38 * c, -0.15)
                if bar >= 16 and bar % 2 == 0:
                    add(b0, play_inst("horn_sus", bass + 12, 2.6 * beat, 0.14, 0.35, 2800.0), 0.34 * c, 0.20)
            elif album_id in ("requiem", "alley"):
                if bar >= 12:
                    add(b0 + 0.0, play_perc("timp_mf", 0.88, 2.4), 0.36 * c, -0.14)
                    add(b0 + 1.5, play_perc("timp_mf", 0.92, 2.8), 0.30 * c, 0.14)
                if bar >= 20:
                    add(b0, play_inst("horn_sus", mid[0], 3.4 * beat, 0.18, 0.38, 3200.0), 0.32 * c, 0.0)
            elif album_id == "neon":
                # Stranger Things 16th cold synth pulse
                for s16 in range(8):
                    add(b0 + s16 * 0.5, synth_bass(bass + (12 if s16 % 3 == 0 else 0), 0.25 * beat, 950.0, 0.42), 0.28 * c, -0.20 if s16 % 2 == 0 else 0.20)
        y = apply_reverb(y, size, 0.34, 2.5)

    # =========================================================================
    # STEM 5: FURY — Full Tragic-Heroic Combat Climax + Half-Time Act III Breakdown
    # =========================================================================
    elif layer == 5:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            half_time = bar >= 36
            m_deg = mel_offsets[bar]
            anthem = mid[m_deg % len(mid)] + (12 if bar >= 24 else 0)

            # 1. Heavy dual-tracked distorted guitars / darksynth bass
            if not half_time:
                open_b = {0.0, 2.0} if bar < 16 else {0.0, 1.5, 2.5}
                if 28 <= bar <= 35:
                    open_b = {0.0, 1.0, 2.0, 3.0}
                for e in range(8):
                    ch = e * 0.5
                    pm = ch not in open_b
                    dl = 0.36 if pm else 0.90
                    add(b0 + ch, distorted_guitar(bass + 12, dl * beat, take(6), pm, 7.4, -5.0), 0.34 * c, -0.58)
                    add(b0 + ch + 0.008, distorted_guitar(fifth + 12, dl * beat, take(7), pm, 7.4, 6.0), 0.32 * c, 0.58)
                    if album_id == "neon":
                        add(b0 + ch, synth_bass(bass + (12 if e % 2 == 1 else 0), 0.35 * beat, 1450.0, 0.55), 0.28 * c, 0.0)
            else:
                add(b0, distorted_guitar(bass + 12, 3.6 * beat, take(6), False, 7.0, -5.0), 0.36 * c, -0.56)
                add(b0 + 0.01, distorted_guitar(fifth + 12, 3.6 * beat, take(7), False, 7.0, 6.0), 0.34 * c, 0.56)

            # 2. Heavy Kit + Real Timpani / Industrial Anvil
            if not half_time:
                kicks = (0.0, 1.5, 2.0) if bar < 24 else (0.0, 0.5, 1.5, 2.0, 2.5, 3.25)
                for ka in kicks:
                    add(b0 + ka, drum_hit(2, take(2), 1.36, 10.5), 0.50 * c, 0.0)
                add(b0 + 1.0, drum_hit(1, take(3), 0.96, 4.6), 0.44 * c, -0.06)
                add(b0 + 3.0, drum_hit(1, take(3), 1.00, 4.5), 0.46 * c, 0.06)
                if bar % 4 == 0 or bar in (16, 28, 32):
                    add(b0, drum_hit(4, take(4), 0.98, 2.1), 0.36 * c, 0.28)
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(5), 1.48, 14.0), (0.19 if h % 2 == 0 else 0.12) * c, -0.26)
                if album_id == "mist" and bar % 2 == 1:
                    add(b0 + 2.0, play_perc("anvil", 1.05, 4.0), 0.26 * c, 0.36)
            else:
                add(b0 + 0.0, drum_hit(2, take(2), 1.30, 9.0), 0.48 * c, 0.0)
                add(b0 + 0.0, play_perc("timp_f", 0.92, 2.2), 0.40 * c, -0.15)
                if bar < 46:
                    add(b0 + 2.0, drum_hit(1, take(3), 0.92, 4.0), 0.46 * c, 0.0)
                    add(b0 + 2.0, drum_hit(4, take(4), 0.94, 2.2), 0.32 * c, 0.22)

            # 3. Real Studio Heroic Lead Layer (Brass / Violin Ensemble / Muted Trumpet)
            if bar >= 12:
                if album_id == "ferry":
                    add(b0 + 0.25, play_inst("trumpet_mute", anthem, 2.4 * beat, 0.06, 0.32, 5400.0), 0.38 * c, 0.20)
                    add(b0, play_inst("horn_sus", mid[0], 3.2 * beat, 0.12, 0.36, 3800.0), 0.32 * c, -0.20)
                else:
                    add(b0, play_inst("violin_ens", anthem, 3.7 * beat, 0.14, 0.42, 6200.0), 0.36 * c, 0.20)
                    add(b0, play_inst("horn_sus", mid[2], 3.5 * beat, 0.14, 0.38, 3600.0), 0.34 * c, -0.20)
        y = apply_reverb(y, size, 0.24, 1.9)

    # =========================================================================
    # STEM 6: FILL — 1-Beat Studio Timpani + Snare-to-Tom Pickup on EVERY beat
    # =========================================================================
    elif layer == 6:
        for beat_idx in range(TOTAL_BEATS):
            add(beat_idx + 0.00, play_perc("timp_f", 0.95, 3.8), 0.46, -0.14)
            add(beat_idx + 0.00, drum_hit(0, take(8), 1.02, 7.0), 0.42, -0.22)
            add(beat_idx + 0.25, drum_hit(0, take(8), 0.96, 7.0), 0.46, -0.05)
            add(beat_idx + 0.50, drum_hit(3, take(9), 0.92, 6.5), 0.52, 0.12)
            add(beat_idx + 0.75, drum_hit(3, take(9), 0.80, 6.0), 0.58, 0.28)
            if album_id == "mist":
                add(beat_idx + 0.75, play_perc("anvil", 1.15, 5.5), 0.30, 0.25)
        y = apply_reverb(y, size, 0.20, 1.5)

    # Master loudness calibration + safe soft-clip ceiling
    y = sosfilt(butter(2, 30.0, btype="highpass", fs=SR, output="sos"), y, axis=0).astype(np.float32)
    cur_rms = max(1e-6, float(np.sqrt(np.mean(y ** 2))))
    target_rms_db = [-23.0, -23.5, -22.5, -21.0, -21.5, -18.5, -19.5][layer]
    y *= (10.0 ** (target_rms_db / 20.0)) / cur_rms
    ceiling = [0.48, 0.46, 0.48, 0.52, 0.50, 0.64, 0.62][layer]
    y = (ceiling * np.tanh(y / ceiling)).astype(np.float32)

    names = ["bed", "daily", "home", "road", "tension", "fury", "fill"]
    out_path = OUT / f"{album_id}_{names[layer]}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.35) as out:
        for i in range(0, size, 4096):
            out.write(y[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(y ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(y)))))
    print(f"Wrote {out_path.name:20s} len={len(y)/SR:.3f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(ALBUM_CONFIGS.keys())
    for aid in targets:
        print(f"=== Rendering {aid} ({ALBUM_CONFIGS[aid]['title']}, {ALBUM_CONFIGS[aid]['bpm']} BPM) ===", flush=True)
        for lyr in range(7):
            render_album_stem(aid, lyr)
    print("ALL TARGET ALBUMS RENDERED SUCCESSFULLY.", flush=True)
