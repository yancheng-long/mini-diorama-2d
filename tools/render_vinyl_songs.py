"""Compose & render 7 full standalone Pop Vinyl Records (64-bar complete Pop song form:
Intro -> Verse 1 -> Pre-Chorus -> Chorus 1 -> Verse 2 -> Bridge/Solo -> Final Chorus -> Outro)
with catchy singable melodies, distinctive arrangements, real CC0 VSCO 2 CE samples, and warm vinyl patina.

Records:
  1. soda   : 《橘子汽水与海风》   112 BPM  80s City Pop / Funk (Ref: Plastic Love / Ride on Time / 园游会)
  2. jade   : 《雨落青石板》       90 BPM   Chinese R&B Pop (Ref: 青花瓷 / 东风破 / 爱很简单)
  3. disco  : 《午夜霓虹迪斯科》   118 BPM  Synth-Pop / Nu-Disco (Ref: Blinding Lights / Get Lucky / Levitating)
  4. coffee : 《旧毛衣与咖啡店》   94 BPM   Indie Bedroom Soul-Pop (Ref: My Jinji / 三人游 / きらり)
  5. sunset : 《落日私奔计划》     102 BPM  Pop-Rock Anthem (Ref: Viva La Vida / 夜空中最亮的星 / 温柔)
  6. kpop   : 《首尔午夜节拍》     106 BPM  Korean K-Hip-Hop / K-Pop (Ref: NewJeans Super Shy / Ditto / Zion.T)
  7. rap    : 《街头黄金时代》     92 BPM   Boom-Bap / West Coast Rap (Ref: Still D.R.E. / Nujabes / Stan)
"""
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

from ash_bank import RATE as SR, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc
from render_albums import (
    TAU, piano_note, rhodes_note, analog_pad, synth_bass,
    distorted_guitar, clean_guitar, apply_reverb,
)

OUT = Path(__file__).resolve().parents[1] / "assets/audio/vinyl"
BARS = 64  # Full pop song structure (8 sections x 8 bars)


def synth_lead(midi: int, dur_sec: float, style: str = "bright") -> np.ndarray:
    """Catchy pop synth lead (City Pop brassy / Synth-Pop saw / G-Funk whistle / K-Pop pluck)."""
    n = int((dur_sec + 0.35) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    if style == "whistle":
        # Iconic West Coast G-Funk portamento whistle sine/triangle!
        vib = 1.0 + 0.008 * np.clip(t / 0.15, 0, 1) * np.sin(TAU * 5.8 * t)
        p = np.cumsum(TAU * hz * vib / SR)
        x = (np.sin(p) + 0.18 * np.sin(3.0 * p)).astype(np.float32)
        env = (1.0 - np.exp(-t / 0.025)) * np.exp(-np.maximum(t - dur_sec, 0.0) * 6.5)
        return (x * env * np.minimum(1.0, (t[-1] - t) / 0.05) * 0.45).astype(np.float32)
    if style == "pluck":
        # Crisp K-Pop / NewJeans synth pluck
        p = TAU * hz * t
        x = (np.sin(p) + 0.62 * np.sin(2 * p) * np.exp(-t * 5.0) + 0.35 * np.sin(3 * p) * np.exp(-t * 9.0)).astype(np.float32)
        x = sosfilt(butter(2, np.clip(hz * 6.5, 900.0, 7500.0), btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
        env = (1.0 - np.exp(-t / 0.004)) * np.exp(-t * 3.8) * np.exp(-np.maximum(t - dur_sec, 0.0) * 10.0)
        return (x * env * np.minimum(1.0, (t[-1] - t) / 0.04) * 0.54).astype(np.float32)
    # Brassy Synth-Pop / City Pop detuned lead
    p = TAU * hz * t
    x = (
        0.50 * (np.sin(p * 0.996) + np.sin(p * 1.004))
        + 0.42 * np.sin(2.0 * p)
        + 0.28 * np.sin(3.0 * p)
        + 0.16 * np.sin(4.0 * p)
        + 0.10 * np.sin(5.0 * p)
    ).astype(np.float32)
    lp = 3600.0 if style == "bright" else 2200.0
    x = sosfilt(butter(2, lp, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    env = (1.0 - np.exp(-t / 0.014)) * np.exp(-t * 0.85) * np.exp(-np.maximum(t - dur_sec, 0.0) * 7.0)
    return (x * env * np.minimum(1.0, (t[-1] - t) / 0.05) * 0.46).astype(np.float32)


def sub_808(midi: int, dur_sec: float, slide_semi: float = 0.0) -> np.ndarray:
    """Warm punchy 808 bass for K-Hip-Hop / Rap / R&B."""
    n = int((dur_sec + 0.18) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz0 = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    hz_t = hz0 * (1.0 + 0.35 * np.exp(-t * 48.0)) * (2.0 ** ((slide_semi * np.clip(t / max(0.08, dur_sec), 0.0, 1.0)) / 12.0))
    p = np.cumsum(TAU * hz_t / SR)
    x = np.tanh((np.sin(p) + 0.25 * np.sin(2.0 * p)) * 1.35).astype(np.float32)
    env = (1.0 - np.exp(-t / 0.005)) * np.exp(-t * 1.9) * np.exp(-np.maximum(t - dur_sec, 0.0) * 14.0)
    return (x * env * np.minimum(1.0, (t[-1] - t) / 0.04) * 0.68).astype(np.float32)


def hand_clap(rng: np.random.Generator) -> np.ndarray:
    """Crisp layered Pop/Disco/Hip-Hop handclap."""
    n = int(0.24 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    noise = rng.normal(size=n).astype(np.float32)
    bp = sosfilt(butter(2, [950.0, 3200.0], btype="bandpass", fs=SR, output="sos"), noise).astype(np.float32)
    burst = np.zeros(n, dtype=np.float32)
    for ms, g in ((0, 0.7), (11, 0.8), (22, 1.0)):
        i0 = int(ms * SR / 1000)
        burst[i0:] += g * np.exp(-(t[:n - i0]) * 26.0)
    return (bp * burst * 0.75).astype(np.float32)


def add_vinyl_patina(y: np.ndarray, rng: np.random.Generator, amount: float = 0.0045) -> np.ndarray:
    """Ultra-subtle warm vinyl surface dust & needle warmth (musical, never distracting)."""
    n = len(y)
    # Soft filtered surface warmth
    hiss = sosfilt(butter(2, [1400.0, 6200.0], btype="bandpass", fs=SR, output="sos"),
                   rng.normal(size=(n, 2)).astype(np.float32), axis=0) * (amount * 0.35)
    # Sparse tiny dust pops (~3 per second)
    pops = np.zeros((n, 2), dtype=np.float32)
    count = int((n / SR) * 2.8)
    idxs = rng.integers(0, n - 40, size=count)
    for idx in idxs:
        ch = int(rng.integers(0, 2))
        pops[idx:idx + 8, ch] += float(rng.uniform(-1.0, 1.0)) * amount * 3.8 * np.exp(-np.arange(8) * 0.45)
    return (y + hiss + pops).astype(np.float32)


VINYL_SPECS = {
    "soda":   {"bpm": 112.0, "title": "橘子汽水与海风", "seed": 1120},
    "jade":   {"bpm": 90.0,  "title": "雨落青石板",     "seed": 9010},
    "disco":  {"bpm": 118.0, "title": "午夜霓虹迪斯科", "seed": 1180},
    "coffee": {"bpm": 94.0,  "title": "旧毛衣与咖啡店", "seed": 9410},
    "sunset": {"bpm": 102.0, "title": "落日私奔计划",   "seed": 1020},
    "kpop":   {"bpm": 106.0, "title": "首尔午夜节拍",   "seed": 1060},
    "rap":    {"bpm": 92.0,  "title": "街头黄金时代",   "seed": 9210},
}


def render_vinyl(vid: str) -> None:
    spec = VINYL_SPECS[vid]
    bpm = spec["bpm"]
    beat = 60.0 / bpm
    total_beats = BARS * 4
    size = round(total_beats * beat * SR)
    rng = np.random.default_rng(spec["seed"])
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

    # Song sections: 0=Intro, 1=Verse1, 2=Pre, 3=Chorus1, 4=Verse2, 5=Bridge/Solo, 6=FinalChorus, 7=Outro
    def section_of(bar: int) -> int:
        return bar // 8

    # =========================================================================
    # 1. SODA — 80s City Pop / Funk (Ref: Plastic Love / Ride on Time)
    # =========================================================================
    if vid == "soda":
        # Lush Fmaj9 - E7#9 - Am9 - Gm9/C7 Royal City Pop progression! (+1 semitone lift in Final Chorus!)
        base_chords = [
            (41, (53, 57, 60, 64, 67)),  # Fmaj9
            (40, (52, 56, 59, 62, 67)),  # E7#9
            (33, (45, 52, 55, 59, 64)),  # Am9
            (36, (48, 55, 58, 62, 65)),  # C11 / Gm9/C
        ]
        # Catchy, singable 4-bar chorus hook (offset, midi, dur_beats)
        chorus_hook = [
            [(0.0, 72, 0.75), (0.75, 76, 0.75), (1.5, 79, 1.0), (2.5, 76, 0.5), (3.0, 74, 1.0)],
            [(0.0, 72, 0.75), (0.75, 71, 0.75), (1.5, 67, 1.25), (3.0, 69, 0.5), (3.5, 71, 0.5)],
            [(0.0, 72, 1.0), (1.0, 76, 0.5), (1.5, 79, 1.0), (2.5, 81, 0.75), (3.25, 79, 0.75)],
            [(0.0, 76, 0.75), (0.75, 74, 0.75), (1.5, 72, 1.5), (3.25, 69, 0.75)],
        ]
        verse_mel = [
            [(0.5, 69, 0.5), (1.0, 72, 0.75), (2.0, 74, 0.75), (3.0, 72, 0.75)],
            [(0.5, 71, 0.5), (1.0, 72, 0.75), (2.0, 67, 1.25)],
            [(0.5, 67, 0.5), (1.0, 69, 0.75), (1.75, 72, 0.75), (2.75, 76, 1.0)],
            [(0.0, 74, 0.75), (1.0, 72, 1.0), (2.5, 69, 1.0)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            lift = 1 if sec == 6 else 0  # Iconic City Pop +1 semitone final chorus modulation!
            bass, mid = base_chords[bar % 4]
            bass += lift
            mid = tuple(m + lift for m in mid)
            # Bouncy slap/octave bass
            if sec != 7 or bar < 60:
                bpat = [(0.0, bass), (0.75, bass + 12), (1.5, bass), (2.0, bass + 7), (2.75, bass + 12), (3.5, bass + 10)]
                for off, bn in bpat:
                    add(b0 + off, synth_bass(bn, 0.36 * beat, 980.0, 0.25), 0.34 if sec in (3, 6) else 0.28, 0.0)
            # Rhodes 9th chords
            for off in (0.0, 1.5, 2.5):
                for idx_m, nm in enumerate(mid[:4]):
                    add(b0 + off + idx_m * 0.015, rhodes_note(nm, 1.1 * beat, 0.28), 0.16, -0.22 + 0.14 * idx_m)
            # Funky clean guitar strums on offbeats in Pre/Chorus/Bridge
            if sec in (0, 2, 3, 4, 6):
                for off in (0.5, 1.5, 2.5, 3.25):
                    add(b0 + off, clean_guitar(mid[(int(off) + bar) % 4] + 12, 0.32 * beat, take(0), rng, 5400.0), 0.22, -0.34)
            # Crisp 80s groove drums
            if sec < 7 or bar < 60:
                add(b0 + 0.0, drum_hit(2, take(1), 1.42, 11.0), 0.42, 0.0)
                add(b0 + 2.0, drum_hit(2, take(1), 1.42, 11.0), 0.40, 0.0)
                if sec in (3, 6):
                    add(b0 + 1.5, drum_hit(2, take(1), 1.46, 12.0), 0.28, 0.0)
                add(b0 + 1.0, drum_hit(1, take(2), 1.02, 5.2), 0.34, 0.0)
                add(b0 + 3.0, drum_hit(1, take(2), 1.04, 5.0), 0.36, 0.0)
                if sec in (3, 6):
                    add(b0 + 1.0, hand_clap(rng), 0.26, -0.18)
                    add(b0 + 3.0, hand_clap(rng), 0.26, 0.18)
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(3), 1.65, 21.0), 0.16 if h % 2 == 0 else 0.10, 0.30)
            # Melody & Featured Solos
            if sec in (1, 4):
                for off, nm, ln in verse_mel[bar % 4]:
                    add(b0 + off, synth_lead(nm + lift, ln * beat, "warm"), 0.30, 0.12)
            elif sec == 2:
                add(b0 + 0.0, play_inst("violin_ens", mid[3] + 12, 3.6 * beat, 0.20, 0.40, 6400.0), 0.28, 0.22)
                for off, nm, ln in verse_mel[bar % 4]:
                    add(b0 + off, play_inst("flute", nm + lift, ln * beat, 0.08, 0.25, 6800.0), 0.32, 0.18)
            elif sec in (0, 3, 6, 7):
                for off, nm, ln in chorus_hook[bar % 4]:
                    add(b0 + off, synth_lead(nm + lift, ln * beat, "bright"), 0.34 if sec in (3, 6) else 0.26, 0.10)
                    if sec in (3, 6):
                        add(b0 + off, play_inst("flute", nm + lift, ln * beat, 0.06, 0.22, 7200.0), 0.24, 0.26)
                if sec in (3, 6):
                    add(b0, play_inst("violin_ens", mid[2] + 12, 3.8 * beat, 0.18, 0.42, 6400.0), 0.24, -0.24)
            elif sec == 5:
                # Silky Muted Trumpet Solo in Bridge!
                solo_n = [76, 79, 81, 79, 76, 74, 72, 74][bar % 8] + lift
                add(b0 + 0.25, play_inst("trumpet_mute", solo_n, 2.2 * beat, 0.08, 0.32, 5200.0), 0.42, 0.16)
                add(b0 + 2.75, play_inst("trumpet_mute", solo_n - 2, 1.0 * beat, 0.08, 0.28, 5200.0), 0.34, 0.20)
        y = apply_reverb(y, size, 0.26, 1.9)

    # =========================================================================
    # 2. JADE — Chinese R&B Pop (Ref: 青花瓷 / 东风破 / 爱很简单)
    # =========================================================================
    elif vid == "jade":
        # G Major / E Pentatonic R&B: G - D/F# - Em7 - Bm7 - Cmaj7 - G/B - Am7 - D9sus4
        ch8 = [
            (43, (55, 59, 62, 67, 71)), (42, (54, 57, 62, 66, 69)),
            (40, (52, 55, 59, 62, 67)), (35, (47, 50, 54, 57, 62)),
            (36, (48, 52, 55, 59, 64)), (35, (47, 50, 55, 59, 62)),
            (33, (45, 48, 52, 55, 60)), (38, (50, 55, 57, 60, 64)),
        ]
        # Ultra-catchy pentatonic Chinese R&B Chorus Hook!
        jade_hook = [
            [(0.0, 74, 0.5), (0.5, 76, 0.5), (1.0, 79, 1.0), (2.0, 76, 0.5), (2.5, 74, 0.5), (3.0, 71, 1.0)],
            [(0.0, 74, 0.75), (0.75, 71, 0.75), (1.5, 69, 1.5), (3.0, 71, 0.5), (3.5, 74, 0.5)],
            [(0.0, 76, 1.0), (1.0, 79, 0.5), (1.5, 81, 1.0), (2.5, 79, 0.75), (3.25, 76, 0.75)],
            [(0.0, 74, 0.5), (0.5, 76, 0.5), (1.0, 74, 1.25), (2.5, 71, 1.25)],
            [(0.0, 72, 0.5), (0.5, 74, 0.5), (1.0, 76, 1.0), (2.0, 74, 0.5), (2.5, 71, 0.5), (3.0, 67, 1.0)],
            [(0.0, 69, 0.75), (0.75, 71, 0.75), (1.5, 74, 1.5), (3.25, 71, 0.75)],
            [(0.0, 69, 0.5), (0.5, 71, 0.5), (1.0, 72, 1.0), (2.0, 74, 0.75), (2.75, 76, 1.0)],
            [(0.0, 74, 2.5), (3.0, 71, 1.0)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch8[bar % 8]
            # Guzheng-style Real Harp + Upright Piano foundation
            for k in range(8 if sec in (3, 4, 6) else 4):
                add(b0 + k * (0.5 if sec in (3, 4, 6) else 1.0),
                    play_inst("harp", mid[(k + bar) % 5] + (12 if k >= 4 else 0), 1.6 * beat, 0.005, 0.65, 7400.0),
                    0.24, -0.26 + 0.07 * k)
            add(b0, piano_note(bass + 12, 3.6 * beat, 0.88), 0.26, -0.14)
            for k in (1.0, 2.5):
                add(b0 + k, piano_note(mid[int(k) % 4], 1.4 * beat, 0.86), 0.20, 0.14)
            # Smooth R&B Groove (enters in Verse 1 bar 12, full in Pre/Chorus/Verse2)
            if (sec == 1 and bar >= 12) or sec in (2, 3, 4, 5, 6):
                for ka in (0.0, 1.75, 2.5):
                    add(b0 + ka, sub_808(bass, 0.6 * beat), 0.34, 0.0)
                    add(b0 + ka, drum_hit(2, take(1), 1.38, 11.0), 0.36, 0.0)
                add(b0 + 1.0, drum_hit(3, take(2), 1.08, 7.5), 0.32, -0.06)
                add(b0 + 3.0, drum_hit(1, take(2), 1.02, 5.5), 0.34, 0.06)
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(3), 1.72, 24.0), 0.14 if h % 2 == 0 else 0.08, 0.28)
            # Catchy Pentatonic Melodies (Flute in Verse/Intro, Flute+Violin Ensemble in Chorus, Solo Violin Erhu in Bridge!)
            if sec in (0, 1, 2, 4, 7):
                for off, nm, ln in jade_hook[bar % 8]:
                    if sec == 7 and bar >= 60 and off > 1.5:
                        continue
                    add(b0 + off, play_inst("flute", nm, ln * beat, 0.08, 0.30, 6600.0), 0.34, 0.18)
            elif sec in (3, 6):
                for off, nm, ln in jade_hook[bar % 8]:
                    add(b0 + off, play_inst("flute", nm, ln * beat, 0.06, 0.26, 6800.0), 0.34, 0.22)
                    add(b0 + off, play_inst("solo_violin", nm, ln * beat, 0.08, 0.28, 6200.0), 0.30, -0.20)
                add(b0, play_inst("violin_ens", mid[3], 3.8 * beat, 0.20, 0.45, 5800.0), 0.28, 0.0)
                add(b0, play_inst("cello_sus", bass + 12, 3.8 * beat, 0.20, 0.45, 3800.0), 0.28, -0.22)
            elif sec == 5:
                # Expressive Erhu-style Solo Violin + Flute call-and-response Bridge!
                for off, nm, ln in jade_hook[bar % 8]:
                    inst = "solo_violin" if bar % 2 == 0 else "flute"
                    add(b0 + off, play_inst(inst, nm + (12 if bar >= 44 else 0), ln * beat, 0.10, 0.35, 6400.0), 0.40, 0.0)
        y = apply_reverb(y, size, 0.34, 2.3)

    # =========================================================================
    # 3. DISCO — Synth-Pop / Nu-Disco (Ref: Blinding Lights / Get Lucky)
    # =========================================================================
    elif vid == "disco":
        # F Minor / Ab Major infectious Nu-Disco: Fm7 - Cm7 - Eb - Bb
        ch4 = [
            (41, (53, 56, 60, 63, 67)),  # Fm9
            (36, (48, 51, 55, 58, 62)),  # Cm9
            (39, (51, 55, 58, 62, 67)),  # Ebmaj9
            (34, (46, 50, 53, 58, 62)),  # Bbadd9
        ]
        # Iconic earworm Blinding-Lights-style synth riff!
        disco_riff = [
            [(0.0, 77, 0.75), (0.75, 77, 0.5), (1.25, 75, 0.5), (1.75, 77, 0.5), (2.25, 79, 0.75), (3.0, 72, 1.0)],
            [(0.0, 75, 1.0), (1.0, 77, 0.5), (1.5, 75, 0.5), (2.0, 72, 1.5)],
            [(0.0, 79, 0.75), (0.75, 77, 0.5), (1.25, 75, 0.75), (2.0, 74, 0.75), (2.75, 75, 0.5), (3.25, 77, 0.75)],
            [(0.0, 74, 1.0), (1.0, 72, 0.75), (1.75, 70, 1.5)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch4[bar % 4]
            # Filter-sweep bridge (sec == 5): strip drums for 4 bars, then build!
            drop_drums = (sec == 5 and bar < 44) or (sec == 7 and bar >= 60)
            # Driving octave disco bass
            for e in range(8):
                bn = bass + (12 if e % 2 == 1 else 0)
                co = 420.0 + 1200.0 * ((bar - 40) / 7.0) if sec == 5 else (1150.0 if sec in (3, 6) else 780.0)
                add(b0 + e * 0.5, synth_bass(bn, 0.34 * beat, co, 0.32), 0.34, 0.0)
            # Four-on-the-floor disco kick + clap + open offbeat hat!
            if not drop_drums:
                for k in range(4):
                    add(b0 + k, drum_hit(2, take(1), 1.44, 11.5), 0.44, 0.0)
                add(b0 + 1.0, drum_hit(1, take(2), 1.00, 4.8), 0.36, 0.0)
                add(b0 + 3.0, drum_hit(1, take(2), 1.02, 4.8), 0.38, 0.0)
                add(b0 + 1.0, hand_clap(rng), 0.32, -0.20)
                add(b0 + 3.0, hand_clap(rng), 0.32, 0.20)
                for h in (0.5, 1.5, 2.5, 3.5):
                    add(b0 + h, drum_hit(5, take(3), 1.55, 13.0), 0.22, 0.28)
            elif sec == 5 and bar == 43:
                for r in range(8):
                    add(b0 + r * 0.5, drum_hit(0, take(2), 1.04, 7.0), 0.16 + 0.04 * r, 0.0)
            # Funky Nu-Disco clean guitar (Get Lucky feel!)
            if sec in (1, 3, 4, 6):
                for st in (0.5, 1.25, 2.5, 3.25):
                    add(b0 + st, clean_guitar(mid[(int(st) + bar) % 4] + 12, 0.28 * beat, take(0), rng, 5800.0), 0.24, -0.34)
            # Lush synth pad
            add(b0, analog_pad(mid[0], 3.8 * beat, 1600.0 if sec in (3, 6) else 950.0, 0.003), 0.24, 0.18)
            # Catchy Lead Riff!
            if sec in (0, 3, 6, 7):
                for off, nm, ln in disco_riff[bar % 4]:
                    add(b0 + off, synth_lead(nm + (12 if sec == 6 else 0), ln * beat, "bright"), 0.34, 0.08)
            elif sec in (1, 4):
                for off, nm, ln in disco_riff[bar % 4][:3]:
                    add(b0 + off, rhodes_note(nm, ln * beat, 0.32), 0.30, 0.16)
            elif sec == 2:
                add(b0, play_inst("violin_ens", mid[3] + 12, 3.7 * beat, 0.18, 0.38, 6600.0), 0.30, 0.0)
        y = apply_reverb(y, size, 0.26, 1.8)

    # =========================================================================
    # 4. COFFEE — Indie Bedroom Soul-Pop (Ref: 落日飞车 My Jinji / 方大同 三人游)
    # =========================================================================
    elif vid == "coffee":
        # Lush dreamy Dmaj9 - Bm9 - Gmaj9 - A13 (warm nostalgic sunset pop)
        ch4 = [
            (38, (50, 54, 57, 61, 64)),  # Dmaj9
            (35, (47, 50, 54, 57, 61)),  # Bm9
            (43, (55, 59, 62, 66, 69)),  # Gmaj9
            (33, (45, 49, 55, 59, 64)),  # A13
        ]
        soul_hook = [
            [(0.0, 73, 0.67), (0.67, 74, 0.67), (1.33, 78, 1.33), (2.67, 76, 0.67), (3.33, 73, 0.67)],
            [(0.0, 71, 1.0), (1.0, 73, 0.67), (1.67, 74, 1.33), (3.0, 69, 1.0)],
            [(0.0, 71, 0.67), (0.67, 74, 0.67), (1.33, 76, 1.33), (2.67, 74, 0.67), (3.33, 71, 0.67)],
            [(0.0, 73, 1.67), (2.0, 69, 1.5)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch4[bar % 4]
            # Walking pizzicato upright bass
            walk = [bass, bass + 4, bass + 7, bass + 11] if bar % 2 == 0 else [bass, bass + 7, bass + 4, bass + 2]
            for st in (0.0, 1.67, 2.0, 3.33):
                add(b0 + st, play_inst("bass_pizz", walk[int(st) % 4], 0.9 * beat, 0.008, 0.28, 3000.0), 0.42, -0.06)
            # Warm Rhodes dreamy chords
            for off in (0.0, 2.33):
                for idx_m, nm in enumerate(mid[:4]):
                    add(b0 + off + idx_m * 0.02, rhodes_note(nm, 1.8 * beat, 0.20), 0.19, -0.24 + 0.16 * idx_m)
            # Clean indie chorus guitar
            if sec in (1, 2, 3, 4, 6):
                for off in (0.67, 1.67, 2.67, 3.67):
                    add(b0 + off, clean_guitar(mid[(int(off) + bar) % 4] + 12, 0.7 * beat, take(0), rng, 3800.0), 0.22, 0.30)
            # Laid-back swing brush drums
            if sec < 7 or bar < 60:
                add(b0 + 0.0, drum_hit(2, take(1), 1.34, 10.5), 0.34, 0.0)
                add(b0 + 2.33, drum_hit(2, take(1), 1.38, 11.0), 0.28, 0.0)
                add(b0 + 1.0, drum_hit(3, take(2), 1.04, 8.5), 0.26, -0.08)
                add(b0 + 3.0, drum_hit(3, take(2), 1.04, 8.5), 0.28, 0.08)
                for r in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                    add(b0 + r, drum_hit(5, take(3), 1.68, 22.0), 0.14 if r in (0.0, 2.0) else 0.09, 0.32)
            # Muted Trumpet & Flute & Rhodes dreamy hooks!
            if sec in (0, 3, 6):
                for off, nm, ln in soul_hook[bar % 4]:
                    add(b0 + off, play_inst("trumpet_mute", nm, ln * beat, 0.09, 0.34, 4600.0), 0.36, 0.16)
                if sec in (3, 6):
                    add(b0, play_inst("violin_ens", mid[3], 3.8 * beat, 0.24, 0.50, 5200.0), 0.24, -0.22)
            elif sec in (1, 2, 4, 7):
                for off, nm, ln in soul_hook[bar % 4]:
                    add(b0 + off, rhodes_note(nm, ln * beat, 0.28), 0.30, 0.14)
            elif sec == 5:
                for off, nm, ln in soul_hook[bar % 4]:
                    add(b0 + off, play_inst("flute", nm, ln * beat, 0.10, 0.36, 6200.0), 0.34, 0.18)
        y = apply_reverb(y, size, 0.34, 2.4)

    # =========================================================================
    # 5. SUNSET — Pop-Rock Sing-Along Anthem (Ref: Viva La Vida / 夜空中最亮的星)
    # =========================================================================
    elif vid == "sunset":
        # Uplifting C Major / A Minor Anthem: F - G - C - Am (Viva La Vida / Starlight feel!)
        ch4 = [
            (41, (53, 57, 60, 64, 67)),  # Fmaj7
            (43, (55, 59, 62, 67, 71)),  # G
            (36, (48, 52, 55, 60, 64)),  # C
            (33, (45, 48, 52, 57, 60)),  # Am
        ]
        anthem_hook = [
            [(0.0, 76, 0.75), (0.75, 76, 0.75), (1.5, 77, 0.5), (2.0, 76, 1.0), (3.0, 72, 1.0)],
            [(0.0, 74, 0.75), (0.75, 74, 0.75), (1.5, 76, 0.5), (2.0, 74, 1.0), (3.0, 71, 1.0)],
            [(0.0, 72, 1.0), (1.0, 76, 0.5), (1.5, 79, 1.5), (3.0, 76, 1.0)],
            [(0.0, 76, 0.75), (0.75, 74, 0.75), (1.5, 72, 2.0)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch4[bar % 4]
            # Coldplay-style pulsing orchestral strings + piano chords!
            if sec in (0, 2, 3, 5, 6):
                for st in (0.0, 0.75, 1.5, 2.0, 2.75, 3.5):
                    add(b0 + st, piano_note(mid[int(st) % 4], 0.55 * beat, 0.92), 0.22, -0.18)
                add(b0, play_inst("violin_ens", mid[3] + (12 if sec == 6 else 0), 3.7 * beat, 0.14, 0.40, 6400.0), 0.30 if sec in (3, 6) else 0.22, 0.22)
                add(b0, play_inst("cello_sus", bass + 12, 3.8 * beat, 0.16, 0.42, 4200.0), 0.30, -0.22)
            else:
                # Intimate acoustic guitar + piano in Verse & Outro
                for k in range(4):
                    add(b0 + k, clean_guitar(mid[(k + bar) % 4], 1.2 * beat, take(0), rng, 4400.0), 0.26, -0.26)
                add(b0, piano_note(bass + 12, 3.5 * beat, 0.88), 0.26, 0.14)
            # Anthem Rock Drums & Bass
            if sec in (2, 3, 4, 5, 6):
                for e in (0.0, 1.0, 2.0, 3.0):
                    add(b0 + e, synth_bass(bass, 0.85 * beat, 560.0, 0.24), 0.34, 0.0)
                if sec == 2:
                    # Pre-chorus building tom/snare march!
                    for k in range(4):
                        add(b0 + k, drum_hit(2, take(1), 1.40, 10.5), 0.34, 0.0)
                        add(b0 + k + 0.5, drum_hit(3, take(2), 0.98, 7.5), 0.20, 0.0)
                else:
                    for ka in (0.0, 1.5, 2.0):
                        add(b0 + ka, drum_hit(2, take(1), 1.40, 10.5), 0.42, 0.0)
                    add(b0 + 1.0, drum_hit(1, take(2), 0.98, 4.8), 0.38, 0.0)
                    add(b0 + 3.0, drum_hit(1, take(2), 1.00, 4.8), 0.40, 0.0)
                    if bar % 4 == 0 and sec in (3, 6):
                        add(b0, drum_hit(4, take(3), 0.98, 2.0), 0.34, 0.26)
                        add(b0, play_perc("timp_f", 0.95, 2.5), 0.36, -0.15)
            # Soaring Chorus Guitars & Sing-Along Lead
            if sec in (3, 6):
                add(b0, distorted_guitar(bass + 12, 3.5 * beat, take(6), False, 4.8, -5.0), 0.22, -0.52)
                add(b0, distorted_guitar(bass + 19, 3.5 * beat, take(7), False, 4.8, 5.0), 0.20, 0.52)
            for off, nm, ln in anthem_hook[bar % 4]:
                if sec == 7 and bar >= 60 and off > 1.0:
                    continue
                if sec in (3, 6):
                    add(b0 + off, play_inst("solo_violin", nm + (12 if sec == 6 else 0), ln * beat, 0.06, 0.26, 6800.0), 0.34, 0.14)
                    add(b0 + off, piano_note(nm, ln * beat, 0.96), 0.30, -0.14)
                else:
                    add(b0 + off, piano_note(nm, ln * beat, 0.90), 0.32, 0.12)
        y = apply_reverb(y, size, 0.32, 2.2)

    # =========================================================================
    # 6. KPOP — Korean K-Hip-Hop / K-Pop (Ref: NewJeans Super Shy / Ditto / Zion.T)
    # =========================================================================
    elif vid == "kpop":
        # Fresh glossy K-Pop: Em9 - A13 - Dmaj9 - Bm9 (sleek Seoul night vibe!)
        ch4 = [
            (40, (52, 55, 59, 62, 66)),  # Em9
            (33, (45, 49, 55, 59, 64)),  # A13
            (38, (50, 54, 57, 61, 64)),  # Dmaj9
            (35, (47, 50, 54, 57, 61)),  # Bm9
        ]
        # Super catchy K-Pop syncopated pluck hook!
        kpop_hook = [
            [(0.0, 74, 0.5), (0.5, 76, 0.5), (1.25, 78, 0.5), (1.75, 76, 0.5), (2.5, 74, 0.75), (3.25, 71, 0.75)],
            [(0.0, 73, 0.5), (0.75, 76, 0.75), (1.5, 73, 0.5), (2.25, 71, 0.75), (3.0, 69, 0.75)],
            [(0.0, 74, 0.75), (0.75, 78, 0.5), (1.25, 81, 0.75), (2.0, 78, 0.5), (2.5, 76, 0.75), (3.25, 74, 0.75)],
            [(0.0, 71, 0.75), (0.75, 73, 0.5), (1.5, 74, 1.5), (3.25, 71, 0.75)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch4[bar % 4]
            # Glossy Rhodes 9th chords
            for off in (0.0, 1.75, 2.5):
                for idx_m, nm in enumerate(mid[:4]):
                    add(b0 + off + idx_m * 0.012, rhodes_note(nm, 1.0 * beat, 0.30), 0.17, -0.22 + 0.14 * idx_m)
            # Bouncy 808 slide bass (Korean Hip-Hop signature!)
            if sec < 7 or bar < 60:
                add(b0 + 0.0, sub_808(bass, 0.9 * beat, 0.0), 0.44, 0.0)
                add(b0 + 1.5, sub_808(bass, 0.65 * beat, 2.0 if bar % 2 == 1 else 0.0), 0.38, 0.0)
                add(b0 + 2.5, sub_808(bass + 7, 0.75 * beat, -2.0 if sec in (3, 6) else 0.0), 0.36, 0.0)
            # Jersey-Club / K-Hip-Hop crisp bouncy drums!
            if sec < 7 or bar < 60:
                kicks = (0.0, 1.0, 2.0, 2.75, 3.5) if sec in (3, 6) else (0.0, 1.5, 2.5)
                for ka in kicks:
                    add(b0 + ka, drum_hit(2, take(1), 1.48, 12.0), 0.42, 0.0)
                add(b0 + 1.0, hand_clap(rng), 0.34, -0.16)
                add(b0 + 3.0, hand_clap(rng), 0.34, 0.16)
                add(b0 + 1.0, drum_hit(3, take(2), 1.12, 8.5), 0.28, 0.0)
                add(b0 + 3.0, drum_hit(3, take(2), 1.12, 8.5), 0.30, 0.0)
                # Fast trap/K-pop hi-hat rolls on beat 3.5
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(3), 1.75, 26.0), 0.15 if h % 2 == 0 else 0.09, 0.28)
                if bar % 2 == 1:
                    for tr in (3.5, 3.67, 3.83):
                        add(b0 + tr, drum_hit(5, take(3), 1.82, 28.0), 0.12, -0.25)
            # Glossy K-Pop Pluck & Flute Hook!
            for off, nm, ln in kpop_hook[bar % 4]:
                if sec in (0, 3, 6, 7):
                    add(b0 + off, synth_lead(nm, ln * beat, "pluck"), 0.36, 0.08)
                    if sec in (3, 6):
                        add(b0 + off, play_inst("flute", nm, ln * beat, 0.06, 0.20, 7200.0), 0.22, 0.24)
                elif sec in (1, 2, 4):
                    add(b0 + off, synth_lead(nm, ln * beat, "pluck"), 0.24, -0.14)
                elif sec == 5:
                    # Smooth Korean R&B Hip-Hop bridge with muted trumpet & lush pad
                    add(b0 + off, play_inst("trumpet_mute", nm, ln * beat, 0.08, 0.28, 4800.0), 0.34, 0.16)
            if sec in (2, 3, 5, 6):
                add(b0, analog_pad(mid[2], 3.7 * beat, 1300.0, 0.003), 0.22, 0.0)
        y = apply_reverb(y, size, 0.24, 1.7)

    # =========================================================================
    # 7. RAP — Golden-Era Boom-Bap / West Coast Rap (Ref: Still D.R.E. / Nujabes)
    # =========================================================================
    elif vid == "rap":
        # Iconic A Minor Boom-Bap / West Coast progression: Am - Am/G - Fmaj7 - E7
        ch4 = [
            (33, (45, 52, 57, 60, 64)),  # Am
            (31, (43, 52, 55, 60, 64)),  # Am/G
            (41, (53, 57, 60, 64, 69)),  # Fmaj7
            (40, (52, 56, 59, 62, 64)),  # E7
        ]
        # Iconic staccato Still-D.R.E.-style high piano/string chop + G-Funk whistle!
        g_whistle = [
            [(0.0, 81, 0.75), (0.75, 84, 0.75), (1.5, 83, 0.5), (2.0, 81, 1.0), (3.0, 79, 1.0)],
            [(0.0, 76, 1.5), (2.0, 79, 0.75), (2.75, 81, 1.0)],
            [(0.0, 84, 0.75), (0.75, 83, 0.75), (1.5, 81, 1.0), (2.5, 79, 0.75), (3.25, 76, 0.75)],
            [(0.0, 76, 1.0), (1.0, 79, 0.5), (1.5, 76, 1.5)],
        ]
        for bar in range(BARS):
            sec = section_of(bar)
            b0 = bar * 4.0
            bass, mid = ch4[bar % 4]
            # Iconic crisp staccato 8th-note high piano + string pizzicato riff (Still D.R.E. / Nujabes!)
            if sec != 5:
                for e in range(8):
                    acc = 0.30 if e in (0, 3, 6) else 0.19
                    add(b0 + e * 0.5, piano_note(mid[2] + 12, 0.22 * beat, 0.96), acc, -0.18)
                    add(b0 + e * 0.5, piano_note(mid[3] + 12, 0.22 * beat, 0.96), acc * 0.85, 0.18)
            else:
                # Jazz-Rap Nujabes Bridge: warm Rhodes + real Flute & Muted Trumpet!
                for idx_m, nm in enumerate(mid[:4]):
                    add(b0 + idx_m * 0.03, rhodes_note(nm, 3.4 * beat, 0.24), 0.22, -0.20 + 0.12 * idx_m)
                add(b0 + 0.5, play_inst("flute", mid[3] + 12, 2.2 * beat, 0.10, 0.35, 6400.0), 0.34, 0.22)
            # Heavy Boom-Bap / West Coast 808 & Sub Bass
            if sec < 7 or bar < 60:
                add(b0 + 0.0, sub_808(bass, 1.2 * beat), 0.46, 0.0)
                add(b0 + 2.25, sub_808(bass, 0.8 * beat), 0.40, 0.0)
                add(b0 + 3.5, sub_808(bass + 7, 0.45 * beat), 0.34, 0.0)
                # Classic Boom-Bap heavy kick + snappy snare + swung hi-hat!
                for ka in (0.0, 1.75, 2.25):
                    add(b0 + ka, drum_hit(2, take(1), 1.32, 9.5), 0.48, 0.0)
                add(b0 + 1.0, drum_hit(1, take(2), 1.04, 5.0), 0.44, 0.0)
                add(b0 + 3.0, drum_hit(1, take(2), 1.06, 4.8), 0.46, 0.0)
                if sec in (3, 6):
                    add(b0 + 1.0, hand_clap(rng), 0.28, -0.20)
                    add(b0 + 3.0, hand_clap(rng), 0.28, 0.20)
                for h in range(8):
                    sw = 0.05 if h % 2 == 1 else 0.0  # Classic MPC Boom-Bap swing!
                    add(b0 + h * 0.5 + sw, drum_hit(5, take(3), 1.65, 22.0), 0.16 if h % 2 == 0 else 0.10, 0.26)
            # G-Funk Whistle Lead & Real Brass Hits in Hooks/Chorus!
            if sec in (0, 3, 6):
                for off, nm, ln in g_whistle[bar % 4]:
                    add(b0 + off, synth_lead(nm, ln * beat, "whistle"), 0.32, 0.12)
                if sec in (3, 6):
                    add(b0, play_inst("violin_ens", mid[2] + 12, 3.6 * beat, 0.16, 0.36, 6000.0), 0.26, -0.24)
                    add(b0 + 0.0, play_inst("horn_sus", mid[0], 1.2 * beat, 0.06, 0.22, 3800.0), 0.30, 0.24)
            elif sec in (1, 2, 4):
                # Jazz-hop muted trumpet stabs punctuating the rap verse!
                if bar % 2 == 0:
                    add(b0 + 2.5, play_inst("trumpet_mute", mid[3] + 12, 1.1 * beat, 0.06, 0.24, 5000.0), 0.32, 0.22)
        y = apply_reverb(y, size, 0.22, 1.7)

    # Add subtle warm vinyl patina + calibrate lush Pop mastering loudness
    y = add_vinyl_patina(y, rng, 0.0042)
    y = sosfilt(butter(2, 28.0, btype="highpass", fs=SR, output="sos"), y, axis=0).astype(np.float32)
    cur_rms = max(1e-6, float(np.sqrt(np.mean(y ** 2))))
    y *= (10.0 ** (-17.5 / 20.0)) / cur_rms
    y = (0.72 * np.tanh(y / 0.72)).astype(np.float32)

    out_path = OUT / f"vinyl_{vid}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.40) as out:
        for i in range(0, size, 4096):
            out.write(y[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(y ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(y)))))
    print(f"Wrote {out_path.name:18s} ({spec['title']}) len={len(y)/SR:.2f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(VINYL_SPECS.keys())
    for v in targets:
        render_vinyl(v)
    print("ALL 7 POP VINYL RECORDS RENDERED SUCCESSFULLY.", flush=True)
