"""Pro 3-Bus Studio-DSP Remaster for all 11 remaining Adaptive 7-Stem Cassettes:
  neon, alley, mist, ferry, requiem, guofeng, mandopop, country, blues, jpop, anime.
Every album has:
  - Bespoke hand-written 4-bar catchy Hook melody + Act II climactic variation
  - Genre-authentic chord progression & distinct drum/bass groove
  - Strict 3-bus Low/Mid/High separation + 3-layer heavy drums + elastic sidechain bass + >380Hz send reverb!
"""
from pathlib import Path
import sys
import numpy as np
import soundfile as sf

from ash_bank import RATE as SR, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc
from render_albums import (
    OUT, BARS, TOTAL_BEATS, act_contour, piano_note, rhodes_note,
    celesta_note, analog_pad, distorted_guitar, clean_guitar,
)
from render_vinyl_songs import synth_lead, sub_808, hand_clap
from studio_dsp import (
    hpf, eq_peak, eq_high_shelf,
    studio_kick, studio_snare, studio_hat, studio_rim,
    elastic_bass, apply_sidechain, add_send_reverb, master_polish,
)

# Each album spec: bpm, groove, bed_inst, daily_inst, home_inst, road_inst, fury_inst, chords(4x3 acts), hook_a(4 bars)
ALBUM_PRO_SPECS = {
    "neon": {
        "bpm": 84.0, "groove": "synth", "bed": "analog", "daily": "trumpet_mute", "home": "solo_violin",
        "road": "synth_bright", "fury": "synth_bright", "ch_pad": "rhodes", "extra": "clap",
        "chords": [
            (36, 43, (48, 51, 55, 58, 62)), (32, 39, (44, 48, 51, 55, 58)),
            (41, 48, (53, 56, 60, 63, 67)), (31, 38, (43, 47, 50, 53, 58)),
        ],
        "hook": [
            [(0.0, 72, 0.95), (1.0, 74, 0.45), (1.5, 75, 0.95), (2.5, 74, 0.45), (3.0, 72, 0.95)],
            [(0.0, 70, 0.70), (0.75, 67, 0.70), (1.5, 63, 1.40), (3.25, 67, 0.70)],
            [(0.0, 68, 0.95), (1.0, 72, 0.45), (1.5, 75, 0.95), (2.5, 77, 0.70), (3.25, 75, 0.70)],
            [(0.0, 74, 1.15), (1.5, 72, 0.70), (2.25, 71, 1.40)],
        ],
    },
    "alley": {
        "bpm": 82.0, "groove": "rock", "bed": "cello", "daily": "flute", "home": "piano",
        "road": "trumpet_mute", "fury": "violin_ens", "ch_pad": "harp", "extra": "timp",
        "chords": [
            (41, 48, (53, 57, 60, 64, 67)), (43, 50, (55, 59, 62, 64, 67)),
            (40, 47, (52, 55, 59, 62, 67)), (33, 40, (45, 52, 55, 59, 64)),
        ],
        "hook": [
            [(0.0, 69, 0.45), (0.5, 72, 0.45), (1.0, 76, 0.95), (2.0, 74, 0.45), (2.5, 72, 0.45), (3.0, 69, 0.95)],
            [(0.0, 71, 0.70), (0.75, 74, 0.70), (1.5, 76, 1.15), (3.0, 74, 0.45), (3.5, 72, 0.45)],
            [(0.0, 76, 0.95), (1.0, 79, 0.45), (1.5, 81, 0.95), (2.5, 79, 0.70), (3.25, 76, 0.70)],
            [(0.0, 74, 0.70), (0.75, 72, 0.70), (1.5, 69, 1.80)],
        ],
    },
    "mist": {
        "bpm": 72.0, "groove": "industrial", "bed": "cello", "daily": "guitar", "home": "celesta",
        "road": "solo_violin", "fury": "violin_ens", "ch_pad": "rhodes", "extra": "anvil",
        "chords": [
            (30, 37, (42, 45, 49, 52, 56)), (31, 38, (43, 47, 50, 54, 57)),
            (28, 35, (40, 44, 47, 52, 54)), (37, 44, (49, 52, 56, 59, 61)),
        ],
        "hook": [
            [(0.0, 66, 0.95), (1.0, 67, 0.45), (1.5, 66, 0.95), (2.5, 64, 0.45), (3.0, 61, 0.95)],
            [(0.0, 62, 0.70), (0.75, 66, 0.70), (1.5, 67, 1.35), (3.25, 64, 0.70)],
            [(0.0, 64, 0.95), (1.0, 66, 0.45), (1.5, 69, 0.95), (2.5, 67, 0.70), (3.25, 66, 0.70)],
            [(0.0, 64, 1.15), (1.5, 62, 0.70), (2.25, 61, 1.40)],
        ],
    },
    "ferry": {
        "bpm": 88.0, "groove": "swing", "bed": "pizz", "daily": "trumpet_mute", "home": "piano",
        "road": "flute", "fury": "trumpet_mute", "ch_pad": "rhodes", "extra": "horn",
        "chords": [
            (40, 47, (52, 55, 59, 62, 66)), (33, 40, (45, 48, 52, 55, 59)),
            (38, 45, (50, 54, 57, 60, 64)), (35, 42, (47, 51, 54, 57, 60)),
        ],
        "hook": [
            [(0.0, 71, 0.62), (0.67, 74, 0.62), (1.33, 76, 1.25), (2.67, 74, 0.62), (3.33, 71, 0.62)],
            [(0.0, 69, 0.95), (1.0, 71, 0.62), (1.67, 72, 1.25), (3.0, 67, 0.95)],
            [(0.0, 69, 0.62), (0.67, 72, 0.62), (1.33, 74, 1.25), (2.67, 72, 0.62), (3.33, 69, 0.62)],
            [(0.0, 71, 1.50), (2.0, 66, 1.40)],
        ],
    },
    "requiem": {
        "bpm": 80.0, "groove": "epic", "bed": "organ", "daily": "solo_violin", "home": "violin_ens",
        "road": "horn_sus", "fury": "violin_ens", "ch_pad": "piano", "extra": "timp",
        "chords": [
            (31, 38, (43, 46, 50, 53, 57)), (27, 34, (39, 43, 46, 50, 55)),
            (29, 36, (41, 45, 48, 53, 57)), (38, 45, (50, 54, 57, 60, 62)),
        ],
        "hook": [
            [(0.0, 67, 0.95), (1.0, 70, 0.45), (1.5, 74, 0.95), (2.5, 72, 0.45), (3.0, 70, 0.95)],
            [(0.0, 70, 0.70), (0.75, 67, 0.70), (1.5, 63, 1.40), (3.25, 67, 0.70)],
            [(0.0, 69, 0.95), (1.0, 72, 0.45), (1.5, 74, 0.95), (2.5, 77, 0.70), (3.25, 74, 0.70)],
            [(0.0, 74, 1.15), (1.5, 72, 0.70), (2.25, 69, 1.40)],
        ],
    },
    "guofeng": {
        "bpm": 78.0, "groove": "epic", "bed": "cello", "daily": "flute", "home": "harp",
        "road": "violin_ens", "fury": "flute", "ch_pad": "harp", "extra": "timp",
        "chords": [
            (38, 45, (50, 52, 57, 62, 64)), (34, 41, (46, 50, 53, 57, 62)),
            (36, 43, (48, 52, 55, 57, 62)), (33, 40, (45, 50, 52, 55, 60)),
        ],
        "hook": [
            [(0.0, 74, 0.45), (0.5, 76, 0.45), (1.0, 81, 0.95), (2.0, 79, 0.45), (2.5, 76, 0.45), (3.0, 74, 0.95)],
            [(0.0, 70, 0.70), (0.75, 74, 0.70), (1.5, 77, 1.15), (3.0, 74, 0.45), (3.5, 72, 0.45)],
            [(0.0, 72, 0.95), (1.0, 76, 0.45), (1.5, 79, 0.95), (2.5, 76, 0.70), (3.25, 74, 0.70)],
            [(0.0, 72, 0.70), (0.75, 69, 0.70), (1.5, 74, 1.80)],
        ],
    },
    "mandopop": {
        "bpm": 92.0, "groove": "rock", "bed": "analog", "daily": "guitar", "home": "piano",
        "road": "guitar", "fury": "violin_ens", "ch_pad": "piano", "extra": "clap",
        "chords": [
            (43, 50, (55, 59, 62, 67, 71)), (42, 50, (54, 57, 62, 66, 69)),
            (40, 47, (52, 55, 59, 62, 67)), (36, 43, (48, 52, 55, 60, 64)),
        ],
        "hook": [
            [(0.0, 71, 0.70), (0.75, 74, 0.70), (1.5, 79, 0.95), (2.5, 76, 0.45), (3.0, 74, 0.95)],
            [(0.0, 74, 0.70), (0.75, 71, 0.70), (1.5, 69, 1.25), (3.0, 71, 0.45), (3.5, 74, 0.45)],
            [(0.0, 76, 0.95), (1.0, 79, 0.45), (1.5, 76, 0.95), (2.5, 74, 0.70), (3.25, 71, 0.70)],
            [(0.0, 72, 0.70), (0.75, 74, 0.70), (1.5, 71, 1.70)],
        ],
    },
    "country": {
        "bpm": 96.0, "groove": "train", "bed": "pizz", "daily": "solo_violin", "home": "piano",
        "road": "solo_violin", "fury": "solo_violin", "ch_pad": "guitar", "extra": "rim",
        "chords": [
            (43, 50, (55, 59, 62, 67, 71)), (36, 43, (48, 52, 55, 60, 64)),
            (38, 45, (50, 54, 57, 62, 66)), (43, 50, (55, 59, 62, 67, 71)),
        ],
        "hook": [
            [(0.0, 74, 0.45), (0.5, 76, 0.45), (1.0, 79, 0.95), (2.0, 76, 0.45), (2.5, 74, 0.45), (3.0, 71, 0.95)],
            [(0.0, 72, 0.70), (0.75, 76, 0.70), (1.5, 79, 0.95), (2.5, 76, 0.70), (3.25, 72, 0.70)],
            [(0.0, 74, 0.95), (1.0, 78, 0.45), (1.5, 81, 0.95), (2.5, 78, 0.70), (3.25, 74, 0.70)],
            [(0.0, 71, 0.70), (0.75, 74, 0.70), (1.5, 67, 1.70)],
        ],
    },
    "blues": {
        "bpm": 74.0, "groove": "swing", "bed": "organ", "daily": "trumpet_mute", "home": "piano",
        "road": "trumpet_mute", "fury": "trumpet_mute", "ch_pad": "rhodes", "extra": "horn",
        "chords": [
            (33, 40, (45, 49, 52, 55, 60)), (38, 45, (50, 54, 57, 60, 65)),
            (33, 40, (45, 49, 52, 55, 60)), (40, 47, (52, 56, 59, 62, 67)),
        ],
        "hook": [
            [(0.0, 69, 0.62), (0.67, 72, 0.62), (1.33, 74, 0.62), (2.0, 75, 0.62), (2.67, 72, 1.0)],
            [(0.0, 74, 0.62), (0.67, 72, 0.62), (1.33, 69, 1.33), (3.0, 67, 0.80)],
            [(0.0, 72, 0.62), (0.67, 74, 0.62), (1.33, 76, 1.25), (2.67, 72, 1.0)],
            [(0.0, 74, 0.95), (1.0, 72, 0.62), (1.67, 69, 1.60)],
        ],
    },
    "jpop": {
        "bpm": 104.0, "groove": "synth", "bed": "rhodes", "daily": "flute", "home": "piano",
        "road": "synth_pluck", "fury": "violin_ens", "ch_pad": "rhodes", "extra": "clap",
        "chords": [
            (41, 48, (53, 57, 60, 64, 67)), (43, 50, (55, 59, 62, 65, 69)),
            (40, 47, (52, 55, 59, 62, 67)), (33, 40, (45, 48, 52, 55, 59)),
        ],
        "hook": [
            [(0.0, 72, 0.45), (0.5, 76, 0.45), (1.0, 79, 0.95), (2.0, 76, 0.45), (2.5, 74, 0.45), (3.0, 72, 0.95)],
            [(0.0, 74, 0.70), (0.75, 76, 0.70), (1.5, 79, 1.15), (3.0, 76, 0.45), (3.5, 74, 0.45)],
            [(0.0, 76, 0.95), (1.0, 79, 0.45), (1.5, 81, 0.95), (2.5, 79, 0.70), (3.25, 76, 0.70)],
            [(0.0, 74, 0.70), (0.75, 72, 0.70), (1.5, 69, 1.70)],
        ],
    },
    "anime": {
        "bpm": 132.0, "groove": "rock", "bed": "cello", "daily": "solo_violin", "home": "piano",
        "road": "violin_ens", "fury": "violin_ens", "ch_pad": "piano", "extra": "timp",
        "chords": [
            (35, 42, (47, 50, 54, 57, 61)), (31, 38, (43, 47, 50, 54, 59)),
            (38, 45, (50, 54, 57, 62, 66)), (33, 40, (45, 49, 52, 57, 61)),
        ],
        "hook": [
            [(0.0, 71, 0.70), (0.75, 74, 0.70), (1.5, 78, 0.95), (2.5, 76, 0.45), (3.0, 74, 0.95)],
            [(0.0, 74, 0.70), (0.75, 71, 0.70), (1.5, 78, 1.15), (3.0, 76, 0.45), (3.5, 74, 0.45)],
            [(0.0, 78, 0.95), (1.0, 81, 0.45), (1.5, 83, 0.95), (2.5, 81, 0.70), (3.25, 78, 0.70)],
            [(0.0, 76, 0.70), (0.75, 74, 0.70), (1.5, 73, 1.70)],
        ],
    },
}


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


def _play_voice(kind: str, midi: int, dur_sec: float, take_fn, rng: np.random.Generator) -> np.ndarray:
    if kind == "piano":
        return piano_note(midi, dur_sec, 0.98)
    if kind == "rhodes":
        return rhodes_note(midi, dur_sec, 0.30)
    if kind == "celesta":
        return celesta_note(midi, dur_sec)
    if kind == "guitar":
        return clean_guitar(midi, dur_sec, take_fn(0), rng, 5800.0)
    if kind == "synth_bright":
        return synth_lead(midi, dur_sec, "bright")
    if kind == "synth_pluck":
        return synth_lead(midi, dur_sec, "pluck")
    if kind == "harp":
        return play_inst("harp", midi, dur_sec, 0.005, 0.62, 7400.0)
    if kind == "flute":
        return play_inst("flute", midi + (12 if midi < 66 else 0), dur_sec, 0.07, 0.26, 7000.0)
    if kind == "trumpet_mute":
        return play_inst("trumpet_mute", midi, dur_sec, 0.07, 0.28, 5400.0)
    if kind == "solo_violin":
        return play_inst("solo_violin", midi, dur_sec, 0.07, 0.28, 6800.0)
    if kind == "violin_ens":
        return play_inst("violin_ens", midi, dur_sec, 0.10, 0.32, 7000.0)
    if kind == "horn_sus":
        return play_inst("horn_sus", midi - (12 if midi > 68 else 0), dur_sec, 0.09, 0.30, 3800.0)
    return piano_note(midi, dur_sec, 0.95)


def render_cassette_pro(album_id: str, layer: int) -> None:
    sp = ALBUM_PRO_SPECS[album_id]
    bpm = sp["bpm"]
    beat = 60.0 / bpm
    size = round(TOTAL_BEATS * beat * SR)
    rng = np.random.default_rng(abs(hash(album_id + "_pro")) % 9000 + layer * 131)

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
        s = eq_peak(hpf(sig, hp_hz), 2950.0, 2.8, 1.1)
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

    def add_snare(at_b, g=0.60, pan=0.0, ghost=False, rev=0.22):
        s = studio_snare(take(2), rng, ghost)
        put(bus_mid, at_b, s, g, pan)
        if not ghost and rev > 0.0:
            put(bus_send, at_b, s, g * rev, pan)

    chords = sp["chords"]
    hook = sp["hook"]
    groove = sp["groove"]

    for bar in range(BARS):
        b0, c = bar * 4.0, act_contour(bar)
        bass, fifth, mid = chords[bar % 4]
        climax = 28 <= bar <= 35
        act2 = 16 <= bar <= 35
        act3 = bar >= 36
        mel = hook[bar % 4]

        # STEM 0: BED — 100% Dry Elastic Bass + High-Passed Carved Harmonic Foundation
        if layer == 0:
            if sp["bed"] == "pizz":
                walk = [bass, fifth, bass + 3, fifth - 2] if bar % 2 == 0 else [bass, bass + 5, bass + 7, bass + 10]
                for st in range(4):
                    put(bus_low, b0 + st, elastic_bass(walk[st], 0.72 * beat, 0.72, True), 0.50 * c, 0.0)
            else:
                put(bus_low, b0 + 0.0, elastic_bass(bass, 1.70 * beat, 0.58, True), 0.52 * c, 0.0)
                put(bus_low, b0 + 2.0, elastic_bass(bass, 1.60 * beat, 0.50, True), 0.44 * c, 0.0)
            if sp["bed"] in ("analog", "organ", "rhodes"):
                pad = analog_pad(mid[0], 3.7 * beat, 1150.0, 0.003) if sp["bed"] != "rhodes" else rhodes_note(mid[0], 3.6 * beat, 0.22)
                add_mid(b0, pad, 0.34 * c, -0.18, rev=0.20)
                if bar >= 12:
                    add_mid(b0 + 0.2, analog_pad(mid[2], 3.5 * beat, 1450.0, 0.003), 0.22 * c, 0.22, rev=0.18, hp_hz=240.0)
            else:
                add_mid(b0, play_inst("cello_sus", bass + 12, 3.8 * beat, 0.20, 0.36, 3600.0), 0.36 * c, -0.18, rev=0.20, hp_hz=180.0)
                if bar >= 12:
                    add_mid(b0 + 0.4, play_inst("cello_sus", mid[2], 3.4 * beat, 0.24, 0.38, 3800.0), 0.24 * c, 0.22, rev=0.18, hp_hz=220.0)

        # STEM 1: DAILY — Crisp Upfront Hook Melody + Subtle Groove Pocket
        elif layer == 1:
            if bar >= 4 and bar < 44:
                put(bus_mid, b0 + 1.0, studio_rim(take(4)), 0.24 * c, -0.14)
                put(bus_mid, b0 + 3.0, studio_rim(take(4)), 0.26 * c, 0.14)
                if groove == "swing":
                    for r in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                        put(bus_lead, b0 + r, studio_hat(take(5), rng, False), (0.28 if r in (0.0, 2.0) else 0.14) * c, 0.32)
            # Clean accompaniment chords
            for off in (0.0, 2.0):
                add_mid(b0 + off, _play_voice(sp["ch_pad"], mid[int(off) % 4], 1.5 * beat, take, rng), 0.24 * c, -0.24, rev=0.16, hp_hz=240.0)
            for off, nm, ln in mel:
                if bar >= 44 and off > 1.5:
                    continue
                add_lead(b0 + off, _play_voice(sp["daily"], nm + (12 if climax and nm < 72 else 0), (ln + 0.2) * beat, take, rng), 0.46 * c, 0.16)

        # STEM 2: HOME — Intimate Crystal Shelter Ballad (Carved Accompaniment + Sparkling Lead)
        elif layer == 2:
            n_arp = 8 if act2 else 4
            for k in range(n_arp):
                if bar >= 45 and k >= 2:
                    continue
                add_mid(b0 + k * (4.0 / n_arp), _play_voice(sp["ch_pad"], mid[(k + bar) % 5], 1.2 * beat, take, rng),
                        0.24 * c, -0.24 + 0.06 * k, rev=0.18, hp_hz=210.0)
            for off, nm, ln in mel:
                if bar >= 46 and off > 1.0:
                    continue
                add_lead(b0 + off, _play_voice(sp["home"], nm + (12 if climax and nm < 70 else 0), (ln + 0.3) * beat, take, rng), 0.44 * c, 0.14)

        # STEM 3: ROAD — Heavy Groove Kit + Elastic Sidechain Bass + Genre Lead!
        elif layer == 3:
            if bar < 44:
                if groove == "train":
                    add_kick(b0 + 0.0, 0.74 * c, 52.0, 1.15)
                    add_kick(b0 + 2.0, 0.72 * c, 52.0, 1.15)
                    for e in range(8):
                        add_snare(b0 + e * 0.5, (0.56 if e in (2, 6) else 0.24) * c, -0.06, ghost=(e not in (2, 6)))
                elif groove == "swing":
                    add_kick(b0 + 0.0, 0.72 * c, 50.0, 1.0)
                    add_kick(b0 + 2.33, 0.62 * c, 50.0, 0.95)
                    add_snare(b0 + 1.0, 0.54 * c, -0.06)
                    add_snare(b0 + 3.0, 0.58 * c, 0.06)
                    for r in (0.0, 1.0, 1.67, 2.0, 3.0, 3.67):
                        put(bus_lead, b0 + r, studio_hat(take(5), rng, False), (0.38 if r in (0.0, 2.0) else 0.18) * c, 0.32)
                else:
                    k_pat = (0.0, 1.5, 2.0) if act2 else (0.0, 2.0)
                    for ka in k_pat:
                        add_kick(b0 + ka, 0.76 * c, 49.0, 1.2)
                    add_snare(b0 + 1.0, 0.58 * c, -0.04)
                    add_snare(b0 + 3.0, 0.62 * c, 0.04)
                    add_snare(b0 + 1.75, 0.30 * c, -0.10, ghost=True)
                    if sp["extra"] == "clap":
                        put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 700.0), 0.34 * c, -0.22)
                        put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 700.0), 0.34 * c, 0.22)
                    for h in range(8):
                        put(bus_lead, b0 + h * 0.5, studio_hat(take(5), rng, h == 7 and bar % 2 == 1), (0.38 if h % 2 == 0 else 0.18) * c, 0.32)
            # Elastic bouncy driving bass
            for bb, dl in ((0.0, 0.55), (0.5, 0.38), (1.5, 0.42), (2.0, 0.55), (2.5, 0.38), (3.5, 0.38)):
                bn = bass + (12 if groove == "synth" and bb in (0.5, 2.5) else 0)
                put(bus_low, b0 + bb, elastic_bass(bn, dl * beat, 0.90, False), 0.50 * c, 0.0)
            for e in (0.5, 1.5, 2.5, 3.5):
                add_mid(b0 + e, _play_voice(sp["ch_pad"], mid[(int(e) + bar) % 4] + 12, 0.45 * beat, take, rng), 0.24 * c, -0.34 if e < 2 else 0.34, rev=0.12, hp_hz=320.0)
            for off, nm, ln in mel:
                add_lead(b0 + off, _play_voice(sp["road"], nm + (12 if climax and nm < 72 else 0), (ln + 0.2) * beat, take, rng), 0.42 * c, 0.14)

        # STEM 4: TENSION — Deep Heavy Heartbeat + Carved Tremolo + Sharp Metallic Ticks
        elif layer == 4:
            for h_at in ((0.0, 0.75, 2.0, 2.75) if act2 else (0.0, 1.5, 2.5)):
                add_kick(b0 + h_at, 0.68 * c, 44.0, 0.75)
                put(bus_low, b0 + h_at, elastic_bass(bass, 0.36 * beat, 0.70, True), 0.46 * c, 0.0)
            add_mid(b0, play_inst("cello_trem", bass + 12, 3.7 * beat, 0.12, 0.28, 3600.0), 0.38 * c, -0.26, rev=0.18, hp_hz=190.0)
            if bar >= 8:
                add_lead(b0 + 0.25, play_inst("violin_trem", mid[2] + 1, 3.3 * beat, 0.14, 0.28, 6400.0), 0.34 * c, 0.30, rev=0.22, hp_hz=420.0)
            if sp["extra"] == "anvil" and bar % 2 == 0:
                add_lead(b0 + 0.5, play_perc("anvil", 0.96, 2.4), 0.34 * c, -0.38, rev=0.30, hp_hz=450.0)
            for tk in (0.5, 2.25, 3.5):
                put(bus_lead, b0 + tk, studio_hat(take(5), rng, False), 0.24 * c, -0.38 if tk < 2 else 0.38)

        # STEM 5: FURY — Massive Weighted Kit + Tight High-Passed Guitars + Soaring Hook Lead!
        elif layer == 5:
            if not act3:
                for ka in ((0.0, 0.5, 1.5, 2.0, 2.5, 3.25) if bar >= 20 else (0.0, 1.5, 2.0)):
                    add_kick(b0 + ka, 0.80 * c, 47.0, 1.25)
                add_snare(b0 + 1.0, 0.68 * c, -0.04)
                add_snare(b0 + 3.0, 0.72 * c, 0.04)
                add_snare(b0 + 1.75, 0.32 * c, -0.10, ghost=True)
                if sp["extra"] == "clap":
                    put(bus_mid, b0 + 1.0, hpf(hand_clap(rng), 700.0), 0.34 * c, -0.22)
                    put(bus_mid, b0 + 3.0, hpf(hand_clap(rng), 700.0), 0.34 * c, 0.22)
                if bar % 4 == 0:
                    put(bus_lead, b0, hpf(drum_hit(4, take(4), 0.98, 2.0), 1800.0), 0.38 * c, 0.28)
                for h in range(8):
                    put(bus_lead, b0 + h * 0.5, studio_hat(take(5), rng, h == 7), (0.38 if h % 2 == 0 else 0.20) * c, -0.30)
                for e in range(8):
                    put(bus_low, b0 + e * 0.5, elastic_bass(bass, 0.38 * beat, 0.92, False), 0.46 * c, 0.0)
                open_b = {0.0, 1.0, 2.0, 3.0} if climax else ({0.0, 1.5, 2.5} if act2 else {0.0, 2.0})
                for e in range(8):
                    ch = e * 0.5
                    pm = ch not in open_b
                    dl = 0.34 if pm else 0.88
                    add_mid(b0 + ch, distorted_guitar(bass + 12, dl * beat, take(6), pm, 7.0, -6.0), 0.32 * c, -0.62, rev=0.08, hp_hz=195.0)
                    add_mid(b0 + ch + 0.008, distorted_guitar(fifth + 12, dl * beat, take(7), pm, 7.0, 6.0), 0.30 * c, 0.62, rev=0.08, hp_hz=195.0)
            else:
                add_kick(b0 + 0.0, 0.84 * c, 45.0, 1.3)
                put(bus_low, b0 + 0.0, elastic_bass(bass, 3.2 * beat, 0.72, False), 0.52 * c, 0.0)
                if bar < 46:
                    add_snare(b0 + 2.0, 0.76 * c, 0.0, rev=0.30)
                    put(bus_lead, b0 + 2.0, hpf(drum_hit(4, take(4), 0.94, 2.1), 1800.0), 0.34 * c, 0.24)
                add_mid(b0, distorted_guitar(bass + 12, 3.4 * beat, take(6), False, 6.8, -6.0), 0.34 * c, -0.58, rev=0.10, hp_hz=195.0)
                add_mid(b0 + 0.01, distorted_guitar(fifth + 12, 3.4 * beat, take(7), False, 6.8, 6.0), 0.32 * c, 0.58, rev=0.10, hp_hz=195.0)
            for off, nm, ln in mel:
                add_lead(b0 + off, _play_voice(sp["fury"], nm + (12 if nm < 72 else 0), (ln + 0.2) * beat, take, rng), 0.40 * c, 0.18)

        # STEM 6: FILL — Heavy Studio 1-Beat Pickup
        elif layer == 6:
            for bi in range(4):
                bt = b0 + bi
                put(bus_low, bt + 0.00, studio_kick(take(1), 50.0, 1.15), 0.56, 0.0)
                add_snare(bt + 0.00, 0.56, -0.22, rev=0.16)
                add_snare(bt + 0.25, 0.60, -0.05, rev=0.18)
                put(bus_mid, bt + 0.50, hpf(drum_hit(3, take(9), 0.88, 6.0), 120.0), 0.62, 0.14)
                put(bus_mid, bt + 0.75, hpf(drum_hit(3, take(9), 0.74, 5.5), 110.0), 0.68, 0.28)

    if kick_beats:
        bus_mid = apply_sidechain(bus_mid, kick_beats, beat, size, depth=0.38, release_s=0.11)
        bus_send = apply_sidechain(bus_send, kick_beats, beat, size, depth=0.52, release_s=0.13)

    dry = bus_low + bus_mid + bus_lead
    wet_amt = [0.22, 0.26, 0.28, 0.20, 0.22, 0.18, 0.18][layer]
    mix = add_send_reverb(dry, bus_send, size, wet_amount=wet_amt, decay_s=1.50)
    target_rms = [-21.0, -19.2, -19.0, -18.2, -18.8, -17.2, -17.8][layer]
    sub_b = 2.0 if layer in (0, 3, 4, 5) else 0.0
    mix = master_polish(mix, target_rms, ceiling=0.76, mud_cut_db=-2.8, air_db=2.4, sub_boost_db=sub_b)

    names = ["bed", "daily", "home", "road", "tension", "fury", "fill"]
    out_path = OUT / f"{album_id}_{names[layer]}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.42) as out:
        for i in range(0, size, 4096):
            out.write(mix[i:i + 4096])
    rms_db = 20.0 * np.log10(max(1e-6, float(np.sqrt(np.mean(mix ** 2)))))
    pk_db = 20.0 * np.log10(max(1e-6, float(np.max(np.abs(mix)))))
    print(f"Wrote {out_path.name:22s} len={len(mix)/SR:.3f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(ALBUM_PRO_SPECS.keys())
    for aid in targets:
        print(f"=== Pro Studio Remaster: {aid} ({ALBUM_PRO_SPECS[aid]['bpm']} BPM) ===", flush=True)
        for lyr in range(7):
            render_cassette_pro(aid, lyr)
    print("ALL TARGET PRO CASSETTES COMPLETE.", flush=True)
