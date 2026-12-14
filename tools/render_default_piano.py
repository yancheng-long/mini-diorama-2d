"""Render the Default Empty-Deck Score 'Sunlit Quiet' (晴空余温) — Minecraft-inspired Warm Felt Piano.
68 BPM, 4/4, 48 bars (192 beats, 169.412s), F Major / D Minor warmth.
Simple, clean, warm VSCO 2 Upright Piano chords with generous breathing space.
Combat moods (TENSION & FURY) are completely silent (no combat music — fades cleanly to silence!).
"""
from pathlib import Path
import numpy as np
import soundfile as sf

from ash_bank import RATE as SR
from vsco_bank import fetch_all as ensure_vsco, play_inst
from render_albums import OUT, BARS, TOTAL_BEATS, piano_note
from studio_dsp import hpf, lpf, eq_peak, eq_high_shelf, add_send_reverb

BPM = 68.0
BEAT = 60.0 / BPM
SIZE = round(TOTAL_BEATS * BEAT * SR)

# Warm, nostalgic C418 Minecraft-style F Major / D Minor progression (48 bars, gentle 3-act breathing)
CHORDS = {
    "FM9":   (41, (53, 57, 60, 64, 67)),  # Fmaj9  (warm sunlit tonic)
    "Dm9":   (38, (50, 53, 57, 60, 64)),  # Dm9    (gentle nostalgic sigh)
    "BbM9":  (34, (46, 50, 53, 57, 60)),  # Bbmaj9 (open sky)
    "C6":    (36, (48, 52, 55, 57, 62)),  # C6/9   (peaceful suspension)
    "Am7":   (33, (45, 48, 52, 55, 60)),  # Am7    (tender reflection)
    "Gm9":   (31, (43, 46, 50, 53, 57)),  # Gm9    (soft dusk shadow)
    "C9s4":  (36, (48, 53, 55, 58, 62)),  # C9sus4 (floating resolve)
}

PROG = [
    # Act I (0-15): Quiet sunlit morning — pure open piano chords with breathing rests
    "FM9", "FM9", "Dm9", "Dm9",
    "BbM9", "C6", "FM9", "FM9",
    "Am7", "Dm9", "BbM9", "C9s4",
    "FM9", "Dm9", "Gm9", "C6",
    # Act II (16-35): Warm afternoon bloom — tender Sweden / Wet Hands melodic reflection
    "BbM9", "C6", "Am7", "Dm9",
    "BbM9", "C6", "FM9", "FM9",
    "Gm9", "Am7", "BbM9", "C9s4",
    "FM9", "Dm9", "BbM9", "C6",
    "Am7", "Dm9", "Gm9", "C9s4",
    # Act III (36-47): Gentle golden sunset — thinning back to pure warm chords & silence
    "FM9", "BbM9", "Dm9", "Am7",
    "BbM9", "Gm9", "C9s4", "FM9",
    "Dm9", "BbM9", "C6", "FM9",
]
assert len(PROG) == BARS


def felt_piano(midi: int, dur_sec: float, softness: float = 0.72) -> np.ndarray:
    """Warm, clean, intimate felt-piano tone using real VSCO 2 Upright Piano samples."""
    x = piano_note(midi, dur_sec, bright=softness)
    # Warmth shaping: gently roll off harsh hammer transients above 3.4kHz & carve 260Hz mud
    x = lpf(x, 3200.0 + 1400.0 * softness, order=2)
    x = eq_peak(x, 260.0, -2.5, 1.2)
    x = hpf(x, 55.0, order=2)
    return x


def _add_to(buf: np.ndarray, at_beat: float, sig: np.ndarray, gain: float, pan: float = 0.0) -> None:
    start = round(at_beat * BEAT * SR) % SIZE
    g_l = gain * np.sqrt(max(0.0, 0.5 * (1.0 - pan)))
    g_r = gain * np.sqrt(max(0.0, 0.5 * (1.0 + pan)))
    n = min(len(sig), SIZE - start)
    buf[start:start + n, 0] += sig[:n] * g_l
    buf[start:start + n, 1] += sig[:n] * g_r
    if n < len(sig):
        rem = len(sig) - n
        buf[:rem, 0] += sig[n:] * g_l
        buf[:rem, 1] += sig[n:] * g_r


def render_stem(layer: int) -> None:
    names = ["bed", "daily", "home", "road", "tension", "fury", "fill"]
    out_path = OUT / f"calm_{names[layer]}.ogg"

    # Combat & fill stems (4, 5, 6) are 100% pure silence — no combat music!
    if layer >= 4:
        silent = np.zeros((SIZE, 2), dtype=np.float32)
        with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.35) as out:
            for i in range(0, SIZE, 4096):
                out.write(silent[i:i + 4096])
        print(f"Wrote {out_path.name:18s} len={SIZE/SR:.3f}s (SILENT - no combat music)", flush=True)
        return

    rng = np.random.default_rng(6800 + layer * 101)
    dry = np.zeros((SIZE, 2), dtype=np.float32)
    send = np.zeros((SIZE, 2), dtype=np.float32)

    # Simple, deeply warm Minecraft-style sparse right-hand melody notes (bar -> list of (beat_off, midi, dur_beats))
    # Lots of intentional space & silence so every note feels peaceful and human!
    daily_sighs = {
        1:  [(0.0, 72, 2.8), (3.0, 69, 1.5)],
        3:  [(0.0, 67, 2.5), (2.5, 65, 2.0)],
        5:  [(0.0, 69, 2.0), (2.0, 72, 2.5)],
        7:  [(0.0, 69, 3.2)],
        9:  [(0.0, 72, 1.8), (2.0, 74, 2.2)],
        11: [(0.0, 72, 2.0), (2.0, 67, 2.4)],
        13: [(0.0, 69, 2.5), (2.5, 65, 2.0)],
        15: [(0.0, 67, 3.4)],
        16: [(0.0, 74, 1.8), (2.0, 72, 1.8)],
        17: [(0.0, 69, 1.8), (2.0, 67, 2.2)],
        18: [(0.0, 72, 2.0), (2.0, 76, 2.2)],
        19: [(0.0, 74, 2.5), (3.0, 72, 1.4)],
        20: [(0.0, 74, 1.8), (2.0, 77, 2.2)],
        21: [(0.0, 76, 1.8), (2.0, 72, 2.2)],
        22: [(0.0, 69, 3.5)],
        24: [(0.0, 70, 2.0), (2.0, 69, 2.0)],
        25: [(0.0, 72, 2.0), (2.0, 69, 2.2)],
        26: [(0.0, 74, 2.2), (2.5, 72, 1.8)],
        27: [(0.0, 67, 3.4)],
        28: [(0.0, 77, 2.2), (2.5, 76, 1.8)],
        29: [(0.0, 74, 2.0), (2.0, 72, 2.2)],
        30: [(0.0, 74, 2.0), (2.0, 69, 2.2)],
        31: [(0.0, 67, 3.0)],
        32: [(0.0, 72, 2.0), (2.0, 74, 2.0)],
        33: [(0.0, 72, 2.0), (2.0, 69, 2.2)],
        34: [(0.0, 67, 2.2), (2.5, 65, 1.8)],
        35: [(0.0, 67, 3.4)],
        36: [(0.0, 69, 3.2)],
        38: [(0.0, 72, 2.4), (2.5, 69, 1.8)],
        40: [(0.0, 70, 2.2), (2.5, 69, 1.8)],
        42: [(0.0, 67, 3.2)],
        44: [(0.0, 69, 2.5), (2.5, 65, 2.0)],
        46: [(0.0, 67, 2.5)],
        47: [(0.0, 69, 3.8)],
    }

    for bar, cn in enumerate(PROG):
        b0 = bar * 4.0
        bass, mid = CHORDS[cn]
        # Gentle organic dynamic curve across the 48 bars
        dyn = 0.78 + 0.22 * np.sin(np.pi * bar / 47.0)

        # ---------------------------------------------------------------------
        # STEM 0: BED — Warm, Clean, Spacious Felt-Piano Chords (the heart of Sweden!)
        # ---------------------------------------------------------------------
        if layer == 0:
            # Leave intentional breath on bar 23 & 43 for pure Minecraft serenity
            if bar in (23, 43):
                p = felt_piano(bass + 12, 3.8 * BEAT, 0.55)
                _add_to(dry, b0 + 0.02, p, 0.30 * dyn, -0.10)
                _add_to(send, b0 + 0.02, p, 0.24 * dyn, -0.10)
                continue
            # Warm gently rolled chord (root + 5th + 3rd + 7th/9th) with natural human micro-roll!
            voicing = [bass + 12, mid[0], mid[1], mid[2]]
            if bar >= 16 and bar < 40:
                voicing.append(mid[3])
            for idx_v, nm in enumerate(voicing):
                roll = idx_v * 0.045 + float(rng.uniform(-0.008, 0.008))
                vel = (0.34 if idx_v == 0 else (0.28 - idx_v * 0.02)) * dyn * float(rng.uniform(0.92, 1.06))
                pan = -0.22 + 0.12 * idx_v
                p = felt_piano(nm, 3.65 * BEAT, 0.68)
                _add_to(dry, b0 + roll, p, vel, pan)
                _add_to(send, b0 + roll, p, vel * 0.65, pan)

        # ---------------------------------------------------------------------
        # STEM 1: DAILY — Simple, Clean Sparse High Piano Sighs (breathing space!)
        # ---------------------------------------------------------------------
        elif layer == 1:
            if bar in daily_sighs:
                for off, nm, ln in daily_sighs[bar]:
                    hum = float(rng.uniform(-0.015, 0.015))
                    vel = 0.40 * dyn * float(rng.uniform(0.90, 1.06))
                    p = felt_piano(nm, ln * BEAT, 0.78)
                    _add_to(dry, b0 + off + hum, p, vel, 0.14)
                    _add_to(send, b0 + off + hum, p, vel * 0.78, 0.14)
            elif bar % 4 == 0:
                # Subtle single warm bell-like fifth resonance
                p = felt_piano(mid[2] + 12, 3.0 * BEAT, 0.62)
                _add_to(dry, b0 + 1.5, p, 0.20 * dyn, -0.16)
                _add_to(send, b0 + 1.5, p, 0.18 * dyn, -0.16)

        # ---------------------------------------------------------------------
        # STEM 2: HOME — Cozy Shelter Broken-Chord Piano Arpeggios + Singing Melody
        # ---------------------------------------------------------------------
        elif layer == 2:
            # Gentle Wet-Hands-style slow warm arpeggio (4 notes per bar, never rushed!)
            arp = [mid[0], mid[2], mid[3], mid[2]]
            for k in range(4):
                if bar >= 45 and k >= 2:
                    continue
                hum = float(rng.uniform(-0.012, 0.012))
                vel = (0.26 if k == 0 else 0.20) * dyn * float(rng.uniform(0.92, 1.05))
                p = felt_piano(arp[k], 2.2 * BEAT, 0.72)
                _add_to(dry, b0 + k * 1.0 + hum, p, vel, -0.18 + 0.12 * k)
                _add_to(send, b0 + k * 1.0 + hum, p, vel * 0.72, -0.18 + 0.12 * k)
            if bar in daily_sighs:
                for off, nm, ln in daily_sighs[bar]:
                    p = felt_piano(nm, ln * BEAT, 0.82)
                    _add_to(dry, b0 + off, p, 0.36 * dyn, 0.18)
                    _add_to(send, b0 + off, p, 0.28 * dyn, 0.18)

        # ---------------------------------------------------------------------
        # STEM 3: ROAD — Contemplative Piano Horizon + Whisper-Soft Warm Cello Swell
        # ---------------------------------------------------------------------
        elif layer == 3:
            # Soft warm Cello sustain breathing gently underneath the piano chords
            cel = hpf(play_inst("cello_sus", bass + 12, 3.9 * BEAT, 0.45, 0.65, 2200.0), 110.0)
            cel = eq_peak(cel, 260.0, -3.5, 1.2)
            _add_to(dry, b0, cel, 0.24 * dyn, -0.16)
            _add_to(send, b0, cel, 0.20 * dyn, -0.16)
            # Gentle steady half-note piano pulse
            for k, nm in ((0.0, mid[1]), (2.0, mid[3])):
                p = felt_piano(nm, 2.2 * BEAT, 0.72)
                _add_to(dry, b0 + k, p, 0.26 * dyn, 0.16)
                _add_to(send, b0 + k, p, 0.22 * dyn, 0.16)
            if bar in daily_sighs:
                for off, nm, ln in daily_sighs[bar]:
                    p = felt_piano(nm, ln * BEAT, 0.80)
                    _add_to(dry, b0 + off, p, 0.34 * dyn, 0.12)
                    _add_to(send, b0 + off, p, 0.28 * dyn, 0.12)

    # Clean, warm hall reverb (>380Hz pre-delayed so the warm felt piano stays crystal clear & cozy!)
    mix = add_send_reverb(dry, send, SIZE, wet_amount=0.34, decay_s=2.4)
    mix = hpf(mix, 32.0, order=2)
    mix = eq_peak(mix, 260.0, -2.0, 1.1)
    mix = eq_high_shelf(mix, 6500.0, 1.2)
    cur_rms = max(1e-6, float(np.sqrt(np.mean(mix ** 2))))
    # Calibrated cleanly for WorldMusic's 2x linear gain (matching gentle ambient piano comfort!)
    target_rms_db = [-26.5, -27.5, -26.5, -26.0][layer]
    mix *= (10.0 ** (target_rms_db / 20.0)) / cur_rms
    mix = (0.42 * np.tanh(mix / 0.42)).astype(np.float32)

    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.42) as out:
        for i in range(0, SIZE, 4096):
            out.write(mix[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(mix ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(mix)))))
    print(f"Wrote {out_path.name:18s} len={len(mix)/SR:.3f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    for lyr in range(7):
        render_stem(lyr)
    print("DONE DEFAULT WARM PIANO SCORE (68 BPM, 48 bars / 192 beats, silent combat).", flush=True)
