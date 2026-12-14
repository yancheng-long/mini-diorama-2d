"""Pro Studio-DSP Remaster of ALL 7 Pop Vinyl Records (64-bar complete Pop song form).
Every record uses 3 strictly separated mixing buses:
  - bus_low  : 100% DRY heavy 3-layer studio kick + elastic bass / 808 (ZERO reverb on lows!)
  - bus_mid  : EQ-carved (>180Hz, -3.5dB@260Hz) chords, guitars, 3-layer weighted snare + ghost notes, sidechain-ducked by kicks
  - bus_lead : Crystal upfront (>300Hz, +3dB presence, +2.5dB air) catchy Hook melodies + >5.8kHz accented hi-hats
  - bus_send : 22ms pre-delayed high-passed (>380Hz) plate reverb ONLY on melodic/snare elements!
"""
from pathlib import Path
import sys
import numpy as np
import soundfile as sf

from ash_bank import RATE as SR, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc
from render_albums import TAU, piano_note, rhodes_note, analog_pad, distorted_guitar, clean_guitar
from render_vinyl_songs import OUT, BARS, VINYL_SPECS, synth_lead, sub_808, hand_clap, add_vinyl_patina
from studio_dsp import (
    hpf, lpf, eq_peak, eq_high_shelf,
    studio_kick, studio_snare, studio_hat, studio_rim,
    elastic_bass, apply_sidechain, add_send_reverb, master_polish,
)


def _add_to(buf: np.ndarray, size: int, beat: float, at_beat: float, sig: np.ndarray, gain: float, pan: float = 0.0) -> None:
    start = round(at_beat * beat * SR) % size
    g_l = gain * np.sqrt(max(0.0, 0.5 * (1.0 - pan)))
    g_r = gain * np.sqrt(max(0.0, 0.5 * (1.0 + pan)))
    n = min(len(sig), size - start)
    buf[start:start + n, 0] += sig[:n] * g_l
    buf[start:start + n, 1] += sig[:n] * g_r
    if n < len(sig):
        rem = len(sig) - n
        buf[:rem, 0] += sig[n:] * g_l
        buf[:rem, 1] += sig[n:] * g_r


def render_vinyl_pro(vid: str) -> None:
    spec = VINYL_SPECS[vid]
    bpm = spec["bpm"]
    beat = 60.0 / bpm
    size = round(BARS * 4 * beat * SR)
    rng = np.random.default_rng(spec["seed"] + 500)

    bus_low = np.zeros((size, 2), dtype=np.float32)
    bus_mid = np.zeros((size, 2), dtype=np.float32)
    bus_lead = np.zeros((size, 2), dtype=np.float32)
    bus_send = np.zeros((size, 2), dtype=np.float32)
    kick_beats: list[float] = []
    takes = [0] * 12

    def take(i: int) -> int:
        takes[i] += 1
        return takes[i]

    def put(buf, at_b, sig, g, pan=0.0):
        _add_to(buf, size, beat, at_b, sig, g, pan)

    def add_lead(at_b, sig, g, pan=0.0, rev=0.22, hp_hz=280.0):
        s = eq_peak(hpf(sig, hp_hz), 2900.0, 2.8, 1.1)
        put(bus_lead, at_b, s, g, pan)
        if rev > 0.0:
            put(bus_send, at_b, s, g * rev, pan)

    def add_mid(at_b, sig, g, pan=0.0, rev=0.14, hp_hz=185.0):
        s = eq_peak(hpf(sig, hp_hz), 260.0, -3.5, 1.2)
        put(bus_mid, at_b, s, g, pan)
        if rev > 0.0:
            put(bus_send, at_b, s, g * rev, pan)

    def add_kick(at_b, g=0.76, sub_hz=49.0, punch=1.15):
        kick_beats.append(at_b)
        put(bus_low, at_b, studio_kick(take(1), sub_hz, punch), g, 0.0)

    def add_snare(at_b, g=0.60, pan=0.0, ghost=False, rev=0.24):
        s = studio_snare(take(2), rng, ghost)
        put(bus_mid, at_b, s, g, pan)
        if not ghost and rev > 0.0:
            put(bus_send, at_b, s, g * rev, pan)

    # =========================================================================
    # 1. SODA — 80s City Pop / Funk (112 BPM)
    # =========================================================================
    if vid == "soda":
        base_chords = [
            (41, (53, 57, 60, 64, 67)), (40, (52, 56, 59, 62, 67)),
            (33, (45, 52, 55, 59, 64)), (36, (48, 55, 58, 62, 65)),
        ]
        chorus_hook = [
            [(0.0, 72, 0.70), (0.75, 76, 0.70), (1.5, 79, 0.95), (2.5, 76, 0.45), (3.0, 74, 0.95)],
            [(0.0, 72, 0.70), (0.75, 71, 0.70), (1.5, 67, 1.20), (3.0, 69, 0.45), (3.5, 71, 0.45)],
            [(0.0, 72, 0.95), (1.0, 76, 0.45), (1.5, 79, 0.95), (2.5, 81, 0.70), (3.25, 79, 0.70)],
            [(0.0, 76, 0.70), (0.75, 74, 0.70), (1.5, 72, 1.45), (3.25, 69, 0.70)],
        ]
        verse_mel = [
            [(0.5, 69, 0.45), (1.0, 72, 0.70), (2.0, 74, 0.70), (3.0, 72, 0.70)],
            [(0.5, 71, 0.45), (1.0, 72, 0.70), (2.0, 67, 1.20)],
            [(0.5, 67, 0.45), (1.0, 69, 0.70), (1.75, 72, 0.70), (2.75, 76, 0.95)],
            [(0.0, 74, 0.70), (1.0, 72, 0.95), (2.5, 69, 0.95)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            lift = 1 if sec == 6 else 0
            bass, mid = base_chords[bar % 4]
            bass += lift
            mid = tuple(m + lift for m in mid)
            if sec < 7 or bar < 60:
                for off, bn, dl in ((0.0, bass, 0.55), (0.75, bass + 12, 0.40), (1.5, bass, 0.45), (2.0, bass + 7, 0.50), (2.75, bass + 12, 0.40), (3.5, bass + 10, 0.35)):
                    put(bus_low, b0 + off, elastic_bass(bn, dl * beat, 0.92, False), 0.48 if sec in (3, 6) else 0.42, 0.0)
                add_kick(b0 + 0.0, 0.76, 52.0, 1.2)
                add_kick(b0 + 2.0, 0.74, 52.0, 1.15)
                if sec in (3, 6):
                    add_kick(b0 + 1.5, 0.56, 54.0, 1.0)
                add_snare(b0 + 1.0, 0.58, -0.04)
                add_snare(b0 + 3.0, 0.62, 0.04)
                add_snare(b0 + 1.75, 0.30, -0.10, ghost=True)
                if sec in (3, 6):
                    put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 650.0), 0.34, -0.22)
                    put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 650.0), 0.34, 0.22)
                for h in range(8):
                    put(bus_lead, b0 + h * 0.5, studio_hat(take(3), rng, h == 7 and bar % 2 == 1), 0.38 if h % 2 == 0 else 0.18, 0.32)
            for off in (0.0, 1.5, 2.5):
                for idx_m, nm in enumerate(mid[:4]):
                    add_mid(b0 + off + idx_m * 0.012, rhodes_note(nm, 1.0 * beat, 0.28), 0.18, -0.24 + 0.16 * idx_m)
            if sec in (0, 2, 3, 4, 6):
                for off in (0.5, 1.5, 2.5, 3.25):
                    add_mid(b0 + off, clean_guitar(mid[(int(off) + bar) % 4] + 12, 0.28 * beat, take(0), rng, 6400.0), 0.28, -0.36, rev=0.12, hp_hz=360.0)
            if sec in (1, 4):
                for off, nm, ln in verse_mel[bar % 4]:
                    add_lead(b0 + off, synth_lead(nm + lift, ln * beat, "warm"), 0.38, 0.10)
            elif sec == 2:
                add_mid(b0, play_inst("violin_ens", mid[3] + 12, 3.5 * beat, 0.16, 0.34, 6800.0), 0.28, 0.24, hp_hz=320.0)
                for off, nm, ln in verse_mel[bar % 4]:
                    add_lead(b0 + off, play_inst("flute", nm + lift, ln * beat, 0.06, 0.22, 7200.0), 0.40, 0.18)
            elif sec in (0, 3, 6, 7):
                for off, nm, ln in chorus_hook[bar % 4]:
                    add_lead(b0 + off, synth_lead(nm + lift, ln * beat, "bright"), 0.40 if sec in (3, 6) else 0.32, 0.10)
                    if sec in (3, 6):
                        add_lead(b0 + off, play_inst("flute", nm + lift, ln * beat, 0.05, 0.20, 7400.0), 0.28, 0.28)
            elif sec == 5:
                solo_n = [76, 79, 81, 79, 76, 74, 72, 74][bar % 8] + lift
                add_lead(b0 + 0.25, play_inst("trumpet_mute", solo_n, 2.1 * beat, 0.07, 0.30, 5600.0), 0.48, 0.16)
                add_lead(b0 + 2.75, play_inst("trumpet_mute", solo_n - 2, 0.95 * beat, 0.07, 0.26, 5600.0), 0.38, 0.20)

    # =========================================================================
    # 2. JADE — Chinese R&B Pop (90 BPM)
    # =========================================================================
    elif vid == "jade":
        ch8 = [
            (43, (55, 59, 62, 67, 71)), (42, (54, 57, 62, 66, 69)),
            (40, (52, 55, 59, 62, 67)), (35, (47, 50, 54, 57, 62)),
            (36, (48, 52, 55, 59, 64)), (35, (47, 50, 55, 59, 62)),
            (33, (45, 48, 52, 55, 60)), (38, (50, 55, 57, 60, 64)),
        ]
        jade_hook = [
            [(0.0, 74, 0.48), (0.5, 76, 0.48), (1.0, 79, 0.95), (2.0, 76, 0.48), (2.5, 74, 0.48), (3.0, 71, 0.95)],
            [(0.0, 74, 0.70), (0.75, 71, 0.70), (1.5, 69, 1.40), (3.0, 71, 0.48), (3.5, 74, 0.48)],
            [(0.0, 76, 0.95), (1.0, 79, 0.48), (1.5, 81, 0.95), (2.5, 79, 0.70), (3.25, 76, 0.70)],
            [(0.0, 74, 0.48), (0.5, 76, 0.48), (1.0, 74, 1.20), (2.5, 71, 1.20)],
            [(0.0, 72, 0.48), (0.5, 74, 0.48), (1.0, 76, 0.95), (2.0, 74, 0.48), (2.5, 71, 0.48), (3.0, 67, 0.95)],
            [(0.0, 69, 0.70), (0.75, 71, 0.70), (1.5, 74, 1.40), (3.25, 71, 0.70)],
            [(0.0, 69, 0.48), (0.5, 71, 0.48), (1.0, 72, 0.95), (2.0, 74, 0.70), (2.75, 76, 0.95)],
            [(0.0, 74, 2.40), (3.0, 71, 0.95)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch8[bar % 8]
            for k in range(8 if sec in (3, 4, 6) else 4):
                add_mid(b0 + k * (0.5 if sec in (3, 4, 6) else 1.0),
                        play_inst("harp", mid[(k + bar) % 5] + (12 if k >= 4 else 0), 1.4 * beat, 0.005, 0.55, 7600.0),
                        0.26, -0.26 + 0.07 * k, rev=0.22, hp_hz=260.0)
            add_mid(b0, piano_note(mid[0], 3.2 * beat, 0.88), 0.24, -0.14)
            if (sec == 1 and bar >= 12) or sec in (2, 3, 4, 5, 6):
                for ka in (0.0, 1.75, 2.5):
                    add_kick(b0 + ka, 0.76, 48.0, 1.1)
                    put(bus_low, b0 + ka, sub_808(bass, 0.70 * beat), 0.46, 0.0)
                add_snare(b0 + 1.0, 0.50, -0.06)
                add_snare(b0 + 3.0, 0.60, 0.06)
                add_snare(b0 + 1.75, 0.28, -0.10, ghost=True)
                for h in range(8):
                    put(bus_lead, b0 + h * 0.5, studio_hat(take(3), rng, h == 7 and bar % 2 == 1), 0.34 if h % 2 == 0 else 0.16, 0.30)
            else:
                put(bus_low, b0, elastic_bass(bass, 3.2 * beat, 0.45, True), 0.42, 0.0)
            if sec in (0, 1, 2, 4, 7):
                for off, nm, ln in jade_hook[bar % 8]:
                    if sec == 7 and bar >= 60 and off > 1.5:
                        continue
                    add_lead(b0 + off, play_inst("flute", nm, ln * beat, 0.06, 0.26, 7000.0), 0.42, 0.18)
            elif sec in (3, 6):
                for off, nm, ln in jade_hook[bar % 8]:
                    add_lead(b0 + off, play_inst("flute", nm, ln * beat, 0.05, 0.24, 7200.0), 0.38, 0.22)
                    add_lead(b0 + off, play_inst("solo_violin", nm, ln * beat, 0.07, 0.26, 6800.0), 0.34, -0.20)
                add_mid(b0, play_inst("violin_ens", mid[3], 3.6 * beat, 0.18, 0.38, 6200.0), 0.26, 0.0, hp_hz=320.0)
            elif sec == 5:
                for off, nm, ln in jade_hook[bar % 8]:
                    inst = "solo_violin" if bar % 2 == 0 else "flute"
                    add_lead(b0 + off, play_inst(inst, nm + (12 if bar >= 44 else 0), ln * beat, 0.08, 0.30, 6800.0), 0.46, 0.0)

    # =========================================================================
    # 3. DISCO — Synth-Pop / Nu-Disco (118 BPM)
    # =========================================================================
    elif vid == "disco":
        ch4 = [
            (41, (53, 56, 60, 63, 67)), (36, (48, 51, 55, 58, 62)),
            (39, (51, 55, 58, 62, 67)), (34, (46, 50, 53, 58, 62)),
        ]
        disco_riff = [
            [(0.0, 77, 0.70), (0.75, 77, 0.45), (1.25, 75, 0.45), (1.75, 77, 0.45), (2.25, 79, 0.70), (3.0, 72, 0.95)],
            [(0.0, 75, 0.95), (1.0, 77, 0.45), (1.5, 75, 0.45), (2.0, 72, 1.40)],
            [(0.0, 79, 0.70), (0.75, 77, 0.45), (1.25, 75, 0.70), (2.0, 74, 0.70), (2.75, 75, 0.45), (3.25, 77, 0.70)],
            [(0.0, 74, 0.95), (1.0, 72, 0.70), (1.75, 70, 1.40)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch4[bar % 4]
            drop_drums = (sec == 5 and bar < 44) or (sec == 7 and bar >= 60)
            for e in range(8):
                bn = bass + (12 if e % 2 == 1 else 0)
                put(bus_low, b0 + e * 0.5, elastic_bass(bn, 0.36 * beat, 0.95, False), 0.46, 0.0)
            if not drop_drums:
                for k in range(4):
                    add_kick(b0 + k, 0.80, 50.0, 1.25)
                add_snare(b0 + 1.0, 0.58, 0.0)
                add_snare(b0 + 3.0, 0.62, 0.0)
                put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 700.0), 0.38, -0.22)
                put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 700.0), 0.38, 0.22)
                for h in (0.5, 1.5, 2.5, 3.5):
                    put(bus_lead, b0 + h, studio_hat(take(3), rng, True), 0.44, 0.30)
            elif sec == 5 and bar == 43:
                for r in range(8):
                    add_snare(b0 + r * 0.5, 0.28 + 0.06 * r, 0.0)
            if sec in (1, 3, 4, 6):
                for st in (0.5, 1.25, 2.5, 3.25):
                    add_mid(b0 + st, clean_guitar(mid[(int(st) + bar) % 4] + 12, 0.26 * beat, take(0), rng, 6600.0), 0.28, -0.36, hp_hz=360.0)
            add_mid(b0, analog_pad(mid[0], 3.6 * beat, 1500.0 if sec in (3, 6) else 950.0, 0.003), 0.24, 0.18, hp_hz=240.0)
            if sec in (0, 3, 6, 7):
                for off, nm, ln in disco_riff[bar % 4]:
                    add_lead(b0 + off, synth_lead(nm + (12 if sec == 6 else 0), ln * beat, "bright"), 0.42, 0.08)
            elif sec in (1, 4):
                for off, nm, ln in disco_riff[bar % 4][:3]:
                    add_lead(b0 + off, rhodes_note(nm, ln * beat, 0.34), 0.36, 0.16)
            elif sec == 2:
                add_lead(b0, play_inst("violin_ens", mid[3] + 12, 3.5 * beat, 0.14, 0.34, 7000.0), 0.34, 0.0)

    # =========================================================================
    # 4. COFFEE — Indie Bedroom Soul-Pop (94 BPM)
    # =========================================================================
    elif vid == "coffee":
        ch4 = [
            (38, (50, 54, 57, 61, 64)), (35, (47, 50, 54, 57, 61)),
            (43, (55, 59, 62, 66, 69)), (33, (45, 49, 55, 59, 64)),
        ]
        soul_hook = [
            [(0.0, 73, 0.62), (0.67, 74, 0.62), (1.33, 78, 1.25), (2.67, 76, 0.62), (3.33, 73, 0.62)],
            [(0.0, 71, 0.95), (1.0, 73, 0.62), (1.67, 74, 1.25), (3.0, 69, 0.95)],
            [(0.0, 71, 0.62), (0.67, 74, 0.62), (1.33, 76, 1.25), (2.67, 74, 0.62), (3.33, 71, 0.62)],
            [(0.0, 73, 1.55), (2.0, 69, 1.40)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch4[bar % 4]
            walk = [bass, bass + 4, bass + 7, bass + 11] if bar % 2 == 0 else [bass, bass + 7, bass + 4, bass + 2]
            for st in (0.0, 1.67, 2.0, 3.33):
                put(bus_low, b0 + st, elastic_bass(walk[int(st) % 4], 0.72 * beat, 0.68, True), 0.48, -0.06)
            for off in (0.0, 2.33):
                for idx_m, nm in enumerate(mid[:4]):
                    add_mid(b0 + off + idx_m * 0.018, rhodes_note(nm, 1.6 * beat, 0.22), 0.20, -0.24 + 0.16 * idx_m)
            if sec in (1, 2, 3, 4, 6):
                for off in (0.67, 1.67, 2.67, 3.67):
                    add_mid(b0 + off, clean_guitar(mid[(int(off) + bar) % 4] + 12, 0.6 * beat, take(0), rng, 4600.0), 0.24, 0.30, hp_hz=320.0)
            if sec < 7 or bar < 60:
                add_kick(b0 + 0.0, 0.70, 50.0, 0.95)
                add_kick(b0 + 2.33, 0.60, 50.0, 0.90)
                add_snare(b0 + 1.0, 0.46, -0.08)
                add_snare(b0 + 3.0, 0.52, 0.08)
                add_snare(b0 + 1.67, 0.24, -0.10, ghost=True)
                for r in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                    put(bus_lead, b0 + r, studio_hat(take(3), rng, False), 0.32 if r in (0.0, 2.0) else 0.16, 0.34)
            if sec in (0, 3, 6):
                for off, nm, ln in soul_hook[bar % 4]:
                    add_lead(b0 + off, play_inst("trumpet_mute", nm, ln * beat, 0.07, 0.30, 5200.0), 0.44, 0.16)
                if sec in (3, 6):
                    add_mid(b0, play_inst("violin_ens", mid[3], 3.6 * beat, 0.20, 0.42, 5600.0), 0.24, -0.24, hp_hz=320.0)
            elif sec in (1, 2, 4, 7):
                for off, nm, ln in soul_hook[bar % 4]:
                    add_lead(b0 + off, rhodes_note(nm, ln * beat, 0.32), 0.38, 0.14)
            elif sec == 5:
                for off, nm, ln in soul_hook[bar % 4]:
                    add_lead(b0 + off, play_inst("flute", nm, ln * beat, 0.08, 0.30, 6800.0), 0.42, 0.18)

    # =========================================================================
    # 5. SUNSET — Pop-Rock Anthem (102 BPM)
    # =========================================================================
    elif vid == "sunset":
        ch4 = [
            (41, (53, 57, 60, 64, 67)), (43, (55, 59, 62, 67, 71)),
            (36, (48, 52, 55, 60, 64)), (33, (45, 48, 52, 57, 60)),
        ]
        anthem_hook = [
            [(0.0, 76, 0.70), (0.75, 76, 0.70), (1.5, 77, 0.45), (2.0, 76, 0.95), (3.0, 72, 0.95)],
            [(0.0, 74, 0.70), (0.75, 74, 0.70), (1.5, 76, 0.45), (2.0, 74, 0.95), (3.0, 71, 0.95)],
            [(0.0, 72, 0.95), (1.0, 76, 0.45), (1.5, 79, 1.40), (3.0, 76, 0.95)],
            [(0.0, 76, 0.70), (0.75, 74, 0.70), (1.5, 72, 1.90)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch4[bar % 4]
            if sec in (0, 2, 3, 5, 6):
                for st in (0.0, 0.75, 1.5, 2.0, 2.75, 3.5):
                    add_mid(b0 + st, piano_note(mid[int(st) % 4], 0.50 * beat, 0.94), 0.24, -0.18)
                add_mid(b0, play_inst("violin_ens", mid[3] + (12 if sec == 6 else 0), 3.6 * beat, 0.12, 0.34, 6800.0), 0.30 if sec in (3, 6) else 0.22, 0.24, hp_hz=320.0)
                add_mid(b0, play_inst("cello_sus", bass + 12, 3.6 * beat, 0.14, 0.36, 4000.0), 0.28, -0.24, hp_hz=175.0)
            else:
                for k in range(4):
                    add_mid(b0 + k, clean_guitar(mid[(k + bar) % 4], 1.1 * beat, take(0), rng, 5200.0), 0.28, -0.26, hp_hz=240.0)
                put(bus_low, b0, elastic_bass(bass, 3.2 * beat, 0.50, True), 0.44, 0.0)
            if sec in (2, 3, 4, 5, 6):
                for e in (0.0, 1.0, 2.0, 3.0):
                    put(bus_low, b0 + e, elastic_bass(bass, 0.75 * beat, 0.85, False), 0.48, 0.0)
                if sec == 2:
                    for k in range(4):
                        add_kick(b0 + k, 0.68, 50.0, 1.0)
                        add_snare(b0 + k + 0.5, 0.36, 0.0, ghost=True)
                else:
                    for ka in (0.0, 1.5, 2.0):
                        add_kick(b0 + ka, 0.78, 49.0, 1.2)
                    add_snare(b0 + 1.0, 0.62, -0.04)
                    add_snare(b0 + 3.0, 0.66, 0.04)
                    add_snare(b0 + 1.75, 0.30, -0.10, ghost=True)
                    for h in range(8):
                        put(bus_lead, b0 + h * 0.5, studio_hat(take(3), rng, h == 7), 0.36 if h % 2 == 0 else 0.18, 0.30)
                    if bar % 4 == 0 and sec in (3, 6):
                        put(bus_lead, b0, hpf(drum_hit(4, take(4), 0.98, 2.0), 1800.0), 0.36, 0.26)
            if sec in (3, 6):
                add_mid(b0, distorted_guitar(bass + 12, 3.4 * beat, take(6), False, 5.2, -5.0), 0.26, -0.56, rev=0.10, hp_hz=200.0)
                add_mid(b0, distorted_guitar(bass + 19, 3.4 * beat, take(7), False, 5.2, 5.0), 0.24, 0.56, rev=0.10, hp_hz=200.0)
            for off, nm, ln in anthem_hook[bar % 4]:
                if sec == 7 and bar >= 60 and off > 1.0:
                    continue
                if sec in (3, 6):
                    add_lead(b0 + off, play_inst("solo_violin", nm + (12 if sec == 6 else 0), ln * beat, 0.05, 0.24, 7200.0), 0.38, 0.16)
                    add_lead(b0 + off, piano_note(nm, ln * beat, 1.0), 0.34, -0.14)
                else:
                    add_lead(b0 + off, piano_note(nm, ln * beat, 0.96), 0.38, 0.12)

    # =========================================================================
    # 6. KPOP — Korean K-Hip-Hop / K-Pop (106 BPM)
    # =========================================================================
    elif vid == "kpop":
        ch4 = [
            (40, (52, 55, 59, 62, 66)), (33, (45, 49, 55, 59, 64)),
            (38, (50, 54, 57, 61, 64)), (35, (47, 50, 54, 57, 61)),
        ]
        kpop_hook = [
            [(0.0, 74, 0.45), (0.5, 76, 0.45), (1.25, 78, 0.45), (1.75, 76, 0.45), (2.5, 74, 0.70), (3.25, 71, 0.70)],
            [(0.0, 73, 0.45), (0.75, 76, 0.70), (1.5, 73, 0.45), (2.25, 71, 0.70), (3.0, 69, 0.70)],
            [(0.0, 74, 0.70), (0.75, 78, 0.45), (1.25, 81, 0.70), (2.0, 78, 0.45), (2.5, 76, 0.70), (3.25, 74, 0.70)],
            [(0.0, 71, 0.70), (0.75, 73, 0.45), (1.5, 74, 1.40), (3.25, 71, 0.70)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch4[bar % 4]
            for off in (0.0, 1.75, 2.5):
                for idx_m, nm in enumerate(mid[:4]):
                    add_mid(b0 + off + idx_m * 0.012, rhodes_note(nm, 0.95 * beat, 0.30), 0.18, -0.22 + 0.14 * idx_m)
            if sec < 7 or bar < 60:
                put(bus_low, b0 + 0.0, sub_808(bass, 0.85 * beat, 0.0), 0.56, 0.0)
                put(bus_low, b0 + 1.5, sub_808(bass, 0.60 * beat, 2.0 if bar % 2 == 1 else 0.0), 0.48, 0.0)
                put(bus_low, b0 + 2.5, sub_808(bass + 7, 0.70 * beat, -2.0 if sec in (3, 6) else 0.0), 0.44, 0.0)
                kicks = (0.0, 1.0, 2.0, 2.75, 3.5) if sec in (3, 6) else (0.0, 1.5, 2.5)
                for ka in kicks:
                    add_kick(b0 + ka, 0.78, 52.0, 1.25)
                add_snare(b0 + 1.0, 0.54, 0.0)
                add_snare(b0 + 3.0, 0.58, 0.0)
                put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 720.0), 0.38, -0.20)
                put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 720.0), 0.38, 0.20)
                for h in range(8):
                    put(bus_lead, b0 + h * 0.5, studio_hat(take(3), rng, False), 0.36 if h % 2 == 0 else 0.18, 0.28)
                if bar % 2 == 1:
                    for tr in (3.5, 3.67, 3.83):
                        put(bus_lead, b0 + tr, studio_hat(take(3), rng, False), 0.24, -0.28)
            for off, nm, ln in kpop_hook[bar % 4]:
                if sec in (0, 3, 6, 7):
                    add_lead(b0 + off, synth_lead(nm, ln * beat, "pluck"), 0.42, 0.08)
                    if sec in (3, 6):
                        add_lead(b0 + off, play_inst("flute", nm, ln * beat, 0.05, 0.18, 7400.0), 0.26, 0.24)
                elif sec in (1, 2, 4):
                    add_lead(b0 + off, synth_lead(nm, ln * beat, "pluck"), 0.30, -0.14)
                elif sec == 5:
                    add_lead(b0 + off, play_inst("trumpet_mute", nm, ln * beat, 0.07, 0.26, 5200.0), 0.40, 0.16)

    # =========================================================================
    # 7. RAP — Golden-Era Boom-Bap / West Coast Rap (92 BPM)
    # =========================================================================
    elif vid == "rap":
        ch4 = [
            (33, (45, 52, 57, 60, 64)), (31, (43, 52, 55, 60, 64)),
            (41, (53, 57, 60, 64, 69)), (40, (52, 56, 59, 62, 64)),
        ]
        g_whistle = [
            [(0.0, 81, 0.70), (0.75, 84, 0.70), (1.5, 83, 0.45), (2.0, 81, 0.95), (3.0, 79, 0.95)],
            [(0.0, 76, 1.40), (2.0, 79, 0.70), (2.75, 81, 0.95)],
            [(0.0, 84, 0.70), (0.75, 83, 0.70), (1.5, 81, 0.95), (2.5, 79, 0.70), (3.25, 76, 0.70)],
            [(0.0, 76, 0.95), (1.0, 79, 0.45), (1.5, 76, 1.40)],
        ]
        for bar in range(BARS):
            sec, b0 = bar // 8, bar * 4.0
            bass, mid = ch4[bar % 4]
            if sec != 5:
                for e in range(8):
                    acc = 0.34 if e in (0, 3, 6) else 0.20
                    add_mid(b0 + e * 0.5, piano_note(mid[2] + 12, 0.20 * beat, 1.0), acc, -0.22, rev=0.10, hp_hz=320.0)
                    add_mid(b0 + e * 0.5, piano_note(mid[3] + 12, 0.20 * beat, 1.0), acc * 0.85, 0.22, rev=0.10, hp_hz=320.0)
            else:
                for idx_m, nm in enumerate(mid[:4]):
                    add_mid(b0 + idx_m * 0.025, rhodes_note(nm, 3.2 * beat, 0.24), 0.22, -0.20 + 0.12 * idx_m)
                add_lead(b0 + 0.5, play_inst("flute", mid[3] + 12, 2.0 * beat, 0.08, 0.32, 6800.0), 0.40, 0.22)
            if sec < 7 or bar < 60:
                put(bus_low, b0 + 0.0, sub_808(bass, 1.1 * beat), 0.58, 0.0)
                put(bus_low, b0 + 2.25, sub_808(bass, 0.75 * beat), 0.48, 0.0)
                put(bus_low, b0 + 3.5, sub_808(bass + 7, 0.42 * beat), 0.40, 0.0)
                for ka in (0.0, 1.75, 2.25):
                    add_kick(b0 + ka, 0.84, 47.0, 1.3)
                add_snare(b0 + 1.0, 0.68, 0.0)
                add_snare(b0 + 3.0, 0.72, 0.0)
                add_snare(b0 + 1.75, 0.28, -0.10, ghost=True)
                if sec in (3, 6):
                    put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 700.0), 0.34, -0.22)
                    put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 700.0), 0.34, 0.22)
                for h in range(8):
                    sw = 0.05 if h % 2 == 1 else 0.0
                    put(bus_lead, b0 + h * 0.5 + sw, studio_hat(take(3), rng, h == 7 and bar % 2 == 1), 0.38 if h % 2 == 0 else 0.18, 0.28)
            if sec in (0, 3, 6):
                for off, nm, ln in g_whistle[bar % 4]:
                    add_lead(b0 + off, synth_lead(nm, ln * beat, "whistle"), 0.38, 0.12)
                if sec in (3, 6):
                    add_mid(b0, play_inst("violin_ens", mid[2] + 12, 3.4 * beat, 0.12, 0.32, 6400.0), 0.28, -0.26, hp_hz=360.0)
                    add_mid(b0, play_inst("horn_sus", mid[0], 1.1 * beat, 0.05, 0.20, 3800.0), 0.34, 0.26, hp_hz=220.0)
            elif sec in (1, 2, 4) and bar % 2 == 0:
                add_lead(b0 + 2.5, play_inst("trumpet_mute", mid[3] + 12, 1.0 * beat, 0.05, 0.22, 5400.0), 0.38, 0.22)

    # Real Kick Sidechain Ducking on Mid Chords & Reverb Send -> huge bounce & clarity!
    if kick_beats:
        bus_mid = apply_sidechain(bus_mid, kick_beats, beat, size, depth=0.34, release_s=0.10)
        bus_send = apply_sidechain(bus_send, kick_beats, beat, size, depth=0.48, release_s=0.12)

    dry = bus_low + bus_mid + bus_lead
    mix = add_send_reverb(dry, bus_send, size, wet_amount=0.22, decay_s=1.45)
    mix = add_vinyl_patina(mix, rng, 0.0036)
    mix = master_polish(mix, target_rms_db=-17.0, ceiling=0.78, mud_cut_db=-2.8, air_db=2.5, sub_boost_db=2.2)

    out_path = OUT / f"vinyl_{vid}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.45) as out:
        for i in range(0, size, 4096):
            out.write(mix[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(mix ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(mix)))))
    print(f"Wrote {out_path.name:18s} ({spec['title']}) len={len(mix)/SR:.2f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(VINYL_SPECS.keys())
    for v in targets:
        render_vinyl_pro(v)
    print("ALL 7 POP VINYL PRO REMASTERS COMPLETE.", flush=True)
