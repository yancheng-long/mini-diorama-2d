"""Studio-grade Vol.2 6-album 7-stem adaptive score renderer using real CC0 VSCO 2 CE samples,
VSCO 2 Upright Piano, FreePats FSBS Direct Guitar, and VSCO 2 Percussion.

Albums (all 48 bars / 192 beats, 3-Act progression with bar-by-bar variation):
  - guofeng  : 《山河月明》     78 BPM, D Pentatonic (古风中国风: 真人竖琴/古筝感 + 表情长笛 + 独奏小提琴 + 东方战鼓)
  - mandopop : 《风吹老磁带》   92 BPM, G Maj/E Min  (70-00年代华语流行摇滚: 伍佰/许巍清音扫弦 + 过载吉他 + 温暖钢琴)
  - country  : 《尘土公路》     96 BPM, G Major      (美国乡村: Boom-chick 木吉他 + 真人Fiddle小提琴 + 拨弦贝斯 + 乡村电吉他)
  - blues    : 《锈铁酒馆》     74 BPM, A 12-Bar     (纯正蓝调: 12小节蓝调进行 ×4 + 三连音摇摆 + 蓝调电吉他 + 弱音小号 + 风琴)
  - jpop     : 《东京末班电车》 104 BPM, F Maj/D Min (日系 City Pop/轻摇滚: 王道进行 IV-V-iii-vi + Rhodes九和弦 + 灵动贝斯)
  - anime    : 《破晓之翼》     132 BPM, B Min/D Maj (二次元燃系: 动漫高音钢琴分解 + 史诗弦乐群 + 高速J-Rock失真吉他)
"""
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

from ash_bank import RATE as SR, string as guitar_sample, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc
from render_albums import (
    OUT, BARS, TOTAL_BEATS, TAU, act_contour, piano_note, rhodes_note,
    analog_pad, synth_bass, distorted_guitar, clean_guitar, apply_reverb,
)

VOL2_CONFIGS = {
    "guofeng":  {"bpm": 78.0,  "title": "山河月明"},
    "mandopop": {"bpm": 92.0,  "title": "风吹老磁带"},
    "country":  {"bpm": 96.0,  "title": "尘土公路"},
    "blues":    {"bpm": 74.0,  "title": "锈铁酒馆"},
    "jpop":     {"bpm": 104.0, "title": "东京末班电车"},
    "anime":    {"bpm": 132.0, "title": "破晓之翼"},
}


def build_vol2_chords(album_id: str) -> list[tuple[int, int, tuple[int, ...], int]]:
    """Genre-authentic 48-bar 3-Act harmonic progressions."""
    if album_id == "guofeng":
        # D Minor / D Pentatonic (D E F A C -> rich Chinese Guzheng/Flute voicings)
        # Chords: Dm9, Bbmaj7, C6/9, Am7, Gm9, Fmaj7, Asus4, Dm(add9)
        pool = [
            (38, 45, (50, 52, 57, 62, 64), 69),  # 0: Dsus2/Dm
            (34, 41, (46, 50, 53, 57, 62), 69),  # 1: Bbmaj7
            (36, 43, (48, 52, 55, 57, 62), 67),  # 2: C6/9
            (33, 40, (45, 50, 52, 55, 60), 67),  # 3: Am7(11)
            (31, 38, (43, 46, 50, 53, 57), 62),  # 4: Gm9
            (41, 48, (53, 57, 60, 62, 67), 72),  # 5: Fmaj9
            (33, 40, (45, 50, 52, 57, 64), 69),  # 6: Asus4
        ]
        form = [
            0, 1, 2, 0,  4, 2, 3, 6,  0, 5, 2, 3,  1, 4, 2, 6,
            0, 1, 2, 5,  4, 3, 1, 6,  5, 2, 0, 3,  1, 2, 5, 6,  0, 1, 2, 0,
            1, 5, 4, 3,  1, 2, 4, 6,  1, 4, 6, 0,
        ]
        return [pool[i] for i in form]

    if album_id == "mandopop":
        # 70-00s Chinese Pop/Rock (Xu Wei / Wu Bai): G -> D/F# -> Em7 -> Bm7 -> C -> G/B -> Am7 -> Dsus4
        pool = [
            (43, 50, (55, 59, 62, 67, 71), 74),  # 0: G
            (42, 50, (54, 57, 62, 66, 69), 74),  # 1: D/F#
            (40, 47, (52, 55, 59, 62, 67), 71),  # 2: Em7
            (35, 42, (47, 50, 54, 57, 62), 66),  # 3: Bm7
            (36, 43, (48, 52, 55, 60, 64), 67),  # 4: Cadd9
            (33, 40, (45, 48, 52, 55, 60), 64),  # 5: Am7
            (38, 45, (50, 55, 57, 62, 66), 69),  # 6: Dsus4/D
        ]
        form = [
            0, 1, 2, 3,  4, 0, 5, 6,  2, 3, 4, 0,  5, 2, 4, 6,
            0, 1, 2, 3,  4, 6, 0, 2,  4, 6, 3, 2,  5, 4, 6, 6,  0, 1, 2, 4,
            4, 1, 2, 3,  5, 4, 6, 0,  4, 5, 6, 0,
        ]
        return [pool[i] for i in form]

    if album_id == "country":
        # American Country (G Major / Mixolydian: G - C - D - Em - F)
        pool = [
            (43, 50, (55, 59, 62, 67, 71), 74),  # 0: G
            (36, 43, (48, 52, 55, 60, 64), 67),  # 1: C
            (38, 45, (50, 54, 57, 62, 66), 69),  # 2: D
            (40, 47, (52, 55, 59, 64, 67), 71),  # 3: Em
            (41, 48, (53, 57, 60, 65, 69), 72),  # 4: F (Mixolydian outlaw touch)
            (33, 40, (45, 48, 52, 57, 60), 64),  # 5: Am
        ]
        form = [
            0, 0, 1, 0,  1, 0, 2, 2,  0, 1, 3, 2,  1, 4, 2, 0,
            0, 1, 2, 0,  3, 1, 0, 2,  1, 2, 0, 3,  1, 5, 2, 2,  0, 1, 2, 0,
            1, 0, 3, 2,  4, 1, 2, 0,  1, 2, 0, 0,
        ]
        return [pool[i] for i in form]

    if album_id == "blues":
        # Authentic 12-Bar Blues x 4 = 48 Bars in A7 / D7 / E7!
        A7  = (33, 40, (45, 49, 52, 55, 60), 64)
        D7  = (38, 45, (50, 54, 57, 60, 65), 69)
        E7  = (40, 47, (52, 56, 59, 62, 67), 71)
        A9  = (33, 40, (45, 49, 55, 59, 64), 67)
        D9  = (38, 45, (50, 54, 60, 64, 69), 72)
        E9  = (40, 47, (52, 56, 62, 66, 71), 74)
        F7  = (41, 48, (53, 57, 60, 63, 68), 72)  # Jazz-blues bVI turnaround spice
        chorus1 = [A7, A7, A7, A7,  D7, D7, A7, A7,  E7, D7, A7, E7]
        chorus2 = [A7, D7, A7, A9,  D9, D7, A7, A9,  E9, D9, A7, E7]
        chorus3 = [A9, D9, A9, A7,  D9, D9, A9, F7,  E9, D9, A9, E9]
        chorus4 = [A7, D7, A7, A7,  D7, D7, A7, A7,  E7, D7, A7, A9]
        return chorus1 + chorus2 + chorus3 + chorus4

    if album_id == "jpop":
        # Japanese City Pop / Royal Road (IVmaj7 - V7 - iii7 - vi7 in C/F: Fmaj7 - G13 - Em7 - Am9)
        pool = [
            (41, 48, (53, 57, 60, 64, 67), 72),  # 0: Fmaj9
            (43, 50, (55, 59, 62, 65, 69), 74),  # 1: G13
            (40, 47, (52, 55, 59, 62, 67), 71),  # 2: Em7
            (33, 40, (45, 48, 52, 55, 59), 64),  # 3: Am9
            (38, 45, (50, 53, 57, 60, 64), 69),  # 4: Dm9
            (36, 43, (48, 52, 55, 59, 62), 67),  # 5: Cmaj9
            (39, 46, (51, 55, 58, 62, 65), 70),  # 6: Ebmaj9 (City Pop borrowed bIII!)
        ]
        form = [
            0, 1, 2, 3,  4, 1, 5, 5,  0, 1, 2, 3,  4, 6, 1, 1,
            0, 1, 2, 3,  0, 1, 3, 5,  4, 1, 2, 3,  0, 1, 2, 3,  0, 1, 5, 3,
            0, 1, 2, 3,  4, 6, 5, 3,  4, 1, 0, 5,
        ]
        return [pool[i] for i in form]

    # anime: High-energy B Minor / D Major (Bm - G - D - A -> Sawano / RADWIMPS epic anthem!)
    pool = [
        (35, 42, (47, 50, 54, 57, 61), 66),  # 0: Bm9
        (31, 38, (43, 47, 50, 54, 59), 66),  # 1: Gmaj7
        (38, 45, (50, 54, 57, 62, 66), 69),  # 2: Dadd9
        (33, 40, (45, 49, 52, 57, 61), 64),  # 3: Aadd9
        (40, 47, (52, 55, 59, 62, 66), 71),  # 4: Em9
        (42, 49, (54, 57, 61, 64, 69), 73),  # 5: F#m7
        (42, 49, (54, 58, 61, 64, 69), 73),  # 6: F#7
    ]
    form = [
        0, 1, 2, 3,  0, 1, 4, 6,  1, 3, 5, 0,  4, 1, 3, 6,
        1, 3, 5, 0,  1, 2, 3, 6,  0, 1, 2, 3,  1, 2, 3, 0,  1, 3, 5, 0,
        1, 2, 3, 0,  4, 5, 1, 3,  1, 3, 2, 0,
    ]
    return [pool[i] for i in form]


def render_vol2_stem(album_id: str, layer: int) -> None:
    cfg = VOL2_CONFIGS[album_id]
    bpm = cfg["bpm"]
    beat = 60.0 / bpm
    size = round(TOTAL_BEATS * beat * SR)
    rng = np.random.default_rng(abs(hash(album_id)) % 9000 + layer * 131)
    chords = build_vol2_chords(album_id)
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

    mel_arc = [
        0, 2, 1, 3,  2, 4, 3, 1,  2, 3, 4, 2,  1, 3, 2, 4,
        3, 4, 5, 4,  6, 5, 4, 3,  5, 6, 7, 5,  7, 6, 7, 5,  7, 6, 5, 4,
        4, 3, 2, 3,  2, 1, 2, 0,  1, 2, 1, 0,
    ]

    # =========================================================================
    # STEM 0: BED — Genre Foundation
    # =========================================================================
    if layer == 0:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            if album_id == "guofeng":
                add(b0, play_inst("cello_sus", bass + 12, 4.0 * beat, 0.28, 0.55, 3600.0), 0.42 * c, -0.15)
                for k in (0, 2):
                    add(b0 + k * 1.5, play_inst("harp", mid[(k + bar) % len(mid)], 2.4 * beat, 0.006, 0.78, 6800.0), 0.28 * c, 0.24)
            elif album_id == "mandopop":
                add(b0, analog_pad(bass + 12, 3.9 * beat, 920.0, 0.002), 0.30 * c, -0.16)
                add(b0, synth_bass(bass, 3.6 * beat, 360.0, 0.14), 0.38 * c, 0.0)
                if bar >= 16:
                    add(b0, play_inst("cello_sus", mid[0], 3.8 * beat, 0.22, 0.45, 3800.0), 0.26 * c, 0.20)
            elif album_id == "country":
                # Classic Country Boom-Chick upright bass (Root on 1, Fifth on 3)
                add(b0 + 0.0, play_inst("bass_pizz", bass, 1.6 * beat, 0.008, 0.30, 3200.0), 0.50 * c, 0.0)
                add(b0 + 2.0, play_inst("bass_pizz", fifth, 1.6 * beat, 0.008, 0.30, 3200.0), 0.46 * c, 0.0)
                add(b0 + 1.0, clean_guitar(mid[1], 0.85 * beat, take(0), rng, 4200.0), 0.24 * c, -0.25)
                add(b0 + 3.0, clean_guitar(mid[2], 0.85 * beat, take(0), rng, 4200.0), 0.24 * c, 0.25)
            elif album_id == "blues":
                # Warm Hammond organ pad + 12/8 slow blues walking pizzicato bass
                add(b0, analog_pad(mid[0], 3.9 * beat, 1150.0, 0.003), 0.30 * c, 0.18)
                add(b0, analog_pad(mid[2], 3.9 * beat, 1150.0, 0.003), 0.22 * c, -0.18)
                walk = [bass, bass + 4, bass + 7, bass + 10] if bar % 2 == 0 else [bass, bass + 7, bass + 10, bass + 9]
                for st in range(4):
                    add(b0 + st, play_inst("bass_pizz", walk[st], 0.9 * beat, 0.008, 0.26, 2800.0), 0.46 * c, -0.06)
            elif album_id == "jpop":
                # Lush City Pop Rhodes chord pad + warm sub bass
                for idx_n, nm in enumerate(mid[:4]):
                    add(b0 + idx_n * 0.02, rhodes_note(nm, 3.6 * beat, 0.26), 0.22 * c, -0.24 + 0.16 * idx_n)
                for bb in (0.0, 1.5, 2.5):
                    add(b0 + bb, synth_bass(bass, 0.65 * beat, 540.0, 0.18), 0.34 * c, 0.0)
            elif album_id == "anime":
                # Bright anime string pad + bass root
                add(b0, play_inst("cello_sus", bass + 12, 3.9 * beat, 0.16, 0.42, 4600.0), 0.38 * c, -0.18)
                add(b0, synth_bass(bass, 3.5 * beat, 480.0, 0.22), 0.36 * c, 0.0)
                if bar >= 16:
                    add(b0, play_inst("violin_ens", mid[3], 3.8 * beat, 0.22, 0.45, 6200.0), 0.26 * c, 0.22)
        y = apply_reverb(y, size, 0.38, 2.4)

    # =========================================================================
    # STEM 1: DAILY — Genre Signature Lead
    # =========================================================================
    elif layer == 1:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            md = mel_arc[bar]
            n1 = mid[md % len(mid)] + (12 if md >= 5 else 0)
            n2 = mid[(md + 2) % len(mid)] + (12 if bar >= 28 else 0)
            if album_id == "guofeng":
                # Guzheng-like cascading harp arpeggios + Bamboo Flute + Erhu-like Solo Violin!
                for k in range(6 if bar >= 16 else 4):
                    add(b0 + k * 0.5, play_inst("harp", mid[(k + bar) % len(mid)] + (12 if k >= 3 else 0),
                                                1.5 * beat, 0.005, 0.65, 7400.0), 0.30 * c, -0.26 + 0.09 * k)
                if bar < 46:
                    inst_lead = "flute" if (bar % 4 < 2) else "solo_violin"
                    pitch_l = n1 + (12 if inst_lead == "flute" and n1 < 67 else 0)
                    add(b0 + 0.25, play_inst(inst_lead, pitch_l, 2.6 * beat, 0.12, 0.42, 6400.0), 0.40 * c, 0.20)
            elif album_id == "mandopop":
                # Xu Wei / Wu Bai acoustic folk-rock fingerpicking + soulful lead guitar
                for e in (0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
                    if bar >= 44 and e >= 2.0:
                        continue
                    add(b0 + e, clean_guitar(mid[(int(e * 2) + bar) % len(mid)], 0.9 * beat, take(0), rng, 3900.0),
                        (0.32 if e in (0.0, 2.0) else 0.22) * c, -0.28)
                if bar >= 8 and bar < 46:
                    add(b0 + 0.5, clean_guitar(n1 + 12, 2.2 * beat, take(1), rng, 4600.0), 0.34 * c, 0.26)
            elif album_id == "country":
                # Country acoustic strums + real VSCO 2 Fiddle (Solo Violin) lively melody!
                for off, nm in ((0.0, n1), (1.0, mid[(md + 1) % len(mid)]), (1.5, n2), (2.5, n1), (3.5, mid[md % len(mid)])):
                    if bar >= 44 and off >= 2.0:
                        continue
                    add(b0 + off, play_inst("solo_violin", nm, 0.85 * beat, 0.04, 0.18, 6600.0), 0.38 * c, 0.22)
                for st in (0.5, 1.5, 2.5, 3.5):
                    add(b0 + st, clean_guitar(mid[(int(st) + bar) % len(mid)], 0.65 * beat, take(0), rng, 4800.0), 0.28 * c, -0.28)
            elif album_id == "blues":
                # 12/8 Shuffle Blues: soulful electric guitar bends + real Muted Trumpet call & response!
                if bar % 2 == 0:
                    for off, nm in ((0.0, n1), (0.67, n1 + 3), (1.67, n2), (2.67, n1)):
                        add(b0 + off, clean_guitar(nm, 1.2 * beat, take(0), rng, 3400.0), 0.38 * c, -0.22)
                else:
                    add(b0 + 0.33, play_inst("trumpet_mute", n1, 2.0 * beat, 0.08, 0.32, 4600.0), 0.42 * c, 0.22)
                    add(b0 + 2.67, play_inst("trumpet_mute", n2, 1.1 * beat, 0.08, 0.26, 4600.0), 0.34 * c, 0.25)
                for sh in (0.0, 0.67, 1.0, 1.67, 2.0, 2.67, 3.0, 3.67):
                    add(b0 + sh, drum_hit(5, take(5), 1.62, 22.0), (0.14 if sh % 1.0 == 0 else 0.09) * c, 0.32)
            elif album_id == "jpop":
                # Sparkling City Pop Rhodes lead + funky clean guitar + expressive flute!
                for off, nm in ((0.0, n1), (0.75, n2), (1.5, n1 + 2), (2.5, n2), (3.25, n1)):
                    add(b0 + off, rhodes_note(nm, 0.9 * beat, 0.34), 0.34 * c, -0.18)
                if bar >= 12 and bar < 44:
                    add(b0 + 0.5, play_inst("flute", n1 + (12 if n1 < 68 else 0), 2.2 * beat, 0.08, 0.30, 6800.0), 0.36 * c, 0.24)
            elif album_id == "anime":
                # Sparkling high-register Anime Upright Piano arpeggios + Solo Violin!
                for e in range(8):
                    if bar >= 44 and e >= 4:
                        continue
                    add(b0 + e * 0.5, piano_note(mid[(e + bar) % len(mid)] + 12, 0.65 * beat, 0.96), 0.30 * c, -0.22 + 0.06 * e)
                if bar >= 8 and bar < 44:
                    add(b0, play_inst("solo_violin", n1 + 12, 3.4 * beat, 0.14, 0.38, 6800.0), 0.38 * c, 0.20)
        y = apply_reverb(y, size, 0.38, 2.3)

    # =========================================================================
    # STEM 2: HOME — Warm Nostalgic Refuge per Genre
    # =========================================================================
    elif layer == 2:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            md = mel_arc[bar]
            m1 = mid[md % len(mid)] + (12 if md >= 4 else 0)
            m2 = mid[(md + 1) % len(mid)] + (12 if bar >= 24 else 0)
            if album_id == "guofeng":
                # Moonlit pavilion: Real Harp + Expressive Flute + tender Upright Piano
                for k in range(8 if bar >= 16 else 4):
                    add(b0 + k * (0.5 if bar >= 16 else 1.0), play_inst("harp", mid[(k + bar) % len(mid)] + 12, 1.8 * beat, 0.005, 0.75, 7200.0), 0.28 * c, -0.24 + 0.07 * k)
                add(b0 + 0.25, play_inst("flute", m1 + (12 if m1 < 68 else 0), 2.8 * beat, 0.12, 0.42, 6200.0), 0.36 * c, 0.22)
                add(b0, piano_note(bass + 12, 3.4 * beat, 0.80), 0.24 * c, -0.14)
            elif album_id == "mandopop":
                # 90s Classic Mandopop piano ballad + warm cello!
                add(b0, piano_note(bass + 12, 3.5 * beat, 0.86), 0.28 * c, -0.18)
                for k in range(6 if bar >= 16 else 4):
                    add(b0 + k * 0.5, piano_note(mid[(k + bar) % len(mid)], 1.2 * beat, 0.88), 0.24 * c, -0.14 + 0.06 * k)
                add(b0 + 0.04, piano_note(m1, 2.2 * beat, 0.92), 0.34 * c, 0.18)
                add(b0 + 2.0, piano_note(m2, 1.8 * beat, 0.90), 0.30 * c, 0.22)
                if 16 <= bar <= 39:
                    add(b0, play_inst("cello_sus", mid[0], 3.7 * beat, 0.24, 0.48, 3800.0), 0.28 * c, -0.20)
            elif album_id == "country":
                # Warm porch acoustic guitar waltz/folk + gentle fiddle & upright piano
                for k in range(4):
                    add(b0 + k, clean_guitar(mid[(k + bar) % len(mid)], 1.4 * beat, take(0), rng, 4000.0), 0.30 * c, -0.22)
                add(b0 + 0.04, piano_note(m1, 2.0 * beat, 0.85), 0.32 * c, 0.18)
                add(b0 + 2.0, piano_note(m2, 1.8 * beat, 0.82), 0.28 * c, 0.22)
                if 16 <= bar <= 38:
                    add(b0 + 0.5, play_inst("solo_violin", m1, 2.8 * beat, 0.16, 0.40, 5600.0), 0.28 * c, 0.26)
            elif album_id == "blues":
                # Late-night smoky tavern blues piano + slow muted trumpet sigh
                for idx_n, nm in enumerate(mid[:4]):
                    add(b0 + idx_n * 0.04, piano_note(nm, 3.2 * beat, 0.78), 0.24 * c, -0.20 + 0.12 * idx_n)
                add(b0 + 0.67, piano_note(m1, 1.8 * beat, 0.86), 0.34 * c, 0.18)
                add(b0 + 2.67, piano_note(m2, 1.4 * beat, 0.84), 0.30 * c, 0.24)
                if 12 <= bar <= 40 and bar % 2 == 1:
                    add(b0 + 0.33, play_inst("trumpet_mute", m1, 2.6 * beat, 0.14, 0.42, 4000.0), 0.32 * c, -0.22)
            elif album_id == "jpop":
                # Cozy Japanese lo-fi / anime slice-of-life Rhodes + Upright Piano + Flute
                for k in range(4):
                    add(b0 + k, rhodes_note(mid[(k + bar) % len(mid)], 1.5 * beat, 0.22), 0.28 * c, -0.20)
                add(b0 + 0.04, piano_note(m1, 2.0 * beat, 0.90), 0.32 * c, 0.18)
                add(b0 + 2.0, piano_note(m2, 1.8 * beat, 0.88), 0.28 * c, 0.22)
                if 16 <= bar <= 38:
                    add(b0 + 0.5, play_inst("flute", m1 + 12, 2.6 * beat, 0.12, 0.38, 6400.0), 0.26 * c, 0.25)
            elif album_id == "anime":
                # Makoto Shinkai / RADWIMPS emotional piano & strings ballad!
                for k in range(8 if bar >= 16 else 4):
                    add(b0 + k * (0.5 if bar >= 16 else 1.0), piano_note(mid[(k + bar) % len(mid)], 1.2 * beat, 0.92), 0.26 * c, -0.20 + 0.05 * k)
                add(b0, piano_note(m1 + (12 if 28 <= bar <= 35 else 0), 2.2 * beat, 0.96), 0.36 * c, 0.16)
                add(b0 + 2.0, piano_note(m2, 1.8 * beat, 0.92), 0.30 * c, 0.20)
                if bar >= 12:
                    add(b0, play_inst("violin_ens", m1, 3.6 * beat, 0.22, 0.48, 5800.0), 0.30 * c, 0.24)
        y = apply_reverb(y, size, 0.44, 2.6)

    # =========================================================================
    # STEM 3: ROAD — Driving Cruise Groove per Genre
    # =========================================================================
    elif layer == 3:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            md = mel_arc[bar]
            soar = mid[md % len(mid)] + (12 if 24 <= bar <= 35 else 0)
            if album_id == "guofeng":
                # Galloping horse-hoof percussion + flowing harp + soaring violin/flute!
                for e in (0.0, 0.5, 1.5, 2.0, 2.5, 3.5):
                    add(b0 + e, play_inst("harp", mid[(int(e * 2) + bar) % len(mid)], 0.9 * beat, 0.005, 0.45, 7000.0), 0.28 * c, -0.25 if e < 2 else 0.25)
                if 4 <= bar < 44:
                    add(b0 + 0.0, play_perc("timp_mf", 0.96, 3.0), 0.38 * c, 0.0)
                    add(b0 + 1.5, drum_hit(2, take(2), 1.44, 11.0), 0.32 * c, 0.0)
                    add(b0 + 2.0, play_perc("timp_mf", 1.02, 3.2), 0.34 * c, 0.0)
                    add(b0 + 3.0, drum_hit(3, take(3), 1.02, 7.5), 0.26 * c, 0.12)
                if bar >= 12:
                    add(b0, play_inst("violin_ens", soar, 3.7 * beat, 0.20, 0.45, 6000.0), 0.36 * c, 0.18)
            elif album_id == "mandopop":
                # Wu Bai / Xu Wei highway rock: crisp 8th strummed guitar + live rock kick/snare + soaring lead!
                for e in range(8):
                    add(b0 + e * 0.5, clean_guitar(mid[(e + bar) % len(mid)], 0.6 * beat, take(0), rng, 4600.0),
                        (0.32 if e in (0, 3, 6) else 0.22) * c, -0.32 if e % 2 == 0 else 0.32)
                for bb in (0.0, 1.5, 2.0, 3.5):
                    add(b0 + bb, synth_bass(bass, 0.55 * beat, 520.0, 0.24), 0.36 * c, 0.0)
                if bar < 44:
                    for ka in (0.0, 1.5, 2.0):
                        add(b0 + ka, drum_hit(2, take(2), 1.40, 10.5), 0.42 * c, 0.0)
                    add(b0 + 1.0, drum_hit(1, take(3), 0.98, 5.2), 0.36 * c, -0.05)
                    add(b0 + 3.0, drum_hit(1, take(3), 1.00, 5.0), 0.38 * c, 0.05)
                    for h in range(8):
                        add(b0 + h * 0.5, drum_hit(5, take(5), 1.52, 18.0), 0.15 * c, 0.28)
                if bar >= 16:
                    add(b0, distorted_guitar(soar, 2.2 * beat, take(6), False, 4.5, 0.0), 0.26 * c, 0.16)
            elif album_id == "country":
                # American Country Train-Beat Highway!
                for e in range(8):
                    add(b0 + e * 0.5, drum_hit(3, take(3), 1.06, 9.5), (0.28 if e in (2, 6) else 0.15) * c, -0.10)
                add(b0 + 0.0, drum_hit(2, take(2), 1.45, 11.0), 0.40 * c, 0.0)
                add(b0 + 2.0, drum_hit(2, take(2), 1.45, 11.0), 0.38 * c, 0.0)
                for st in range(4):
                    add(b0 + st, play_inst("bass_pizz", bass if st % 2 == 0 else fifth, 0.85 * beat, 0.008, 0.24, 3200.0), 0.44 * c, 0.0)
                for off in (0.5, 1.5, 2.5, 3.5):
                    add(b0 + off, clean_guitar(mid[(int(off) + bar) % len(mid)], 0.55 * beat, take(0), rng, 5000.0), 0.30 * c, -0.32)
                if bar >= 12:
                    add(b0, play_inst("solo_violin", soar, 1.8 * beat, 0.05, 0.22, 6600.0), 0.38 * c, 0.24)
                    add(b0 + 2.0, play_inst("solo_violin", mid[(md + 2) % len(mid)], 1.8 * beat, 0.05, 0.22, 6600.0), 0.34 * c, 0.24)
            elif album_id == "blues":
                # Mid-tempo Texas Blues Shuffle cruise!
                for sh in (0.0, 0.67, 1.0, 1.67, 2.0, 2.67, 3.0, 3.67):
                    add(b0 + sh, distorted_guitar(bass + 12 if sh % 1.0 == 0 else fifth + 12, 0.42 * beat, take(6), True, 4.2, -3.0), 0.28 * c, -0.35)
                    add(b0 + sh, drum_hit(5, take(5), 1.55, 18.0), (0.18 if sh % 1.0 == 0 else 0.11) * c, 0.30)
                add(b0 + 0.0, drum_hit(2, take(2), 1.38, 10.0), 0.42 * c, 0.0)
                add(b0 + 2.0, drum_hit(2, take(2), 1.38, 10.0), 0.38 * c, 0.0)
                add(b0 + 1.0, drum_hit(1, take(3), 0.96, 5.2), 0.36 * c, 0.0)
                add(b0 + 3.0, drum_hit(1, take(3), 0.98, 5.0), 0.38 * c, 0.0)
                if bar >= 12:
                    add(b0 + 0.33, play_inst("trumpet_mute", soar, 2.2 * beat, 0.08, 0.32, 4800.0), 0.36 * c, 0.22)
            elif album_id == "jpop":
                # Bouncy City Pop / J-Pop Night Drive!
                for e in range(8):
                    bn = bass + (12 if e in (1, 3, 5, 7) else 0)
                    add(b0 + e * 0.5, synth_bass(bn, 0.38 * beat, 920.0, 0.26), 0.36 * c, 0.0)
                    add(b0 + e * 0.5, drum_hit(5, take(5), 1.62, 20.0), (0.17 if e % 2 == 0 else 0.10) * c, 0.28)
                for ka in (0.0, 1.5, 2.0, 3.0):
                    add(b0 + ka, drum_hit(2, take(2), 1.44, 11.0), 0.40 * c, 0.0)
                add(b0 + 1.0, drum_hit(1, take(3), 1.04, 5.5), 0.36 * c, 0.0)
                add(b0 + 3.0, drum_hit(1, take(3), 1.06, 5.5), 0.38 * c, 0.0)
                for st in (0.5, 1.5, 2.5, 3.5):
                    add(b0 + st, clean_guitar(mid[(int(st) + bar) % len(mid)], 0.45 * beat, take(0), rng, 5200.0), 0.28 * c, -0.32)
                if bar >= 16:
                    add(b0, play_inst("flute" if bar % 2 == 0 else "solo_violin", soar, 2.8 * beat, 0.08, 0.30, 6600.0), 0.34 * c, 0.20)
            elif album_id == "anime":
                # High-energy 132 BPM Anime OP Cruise!
                for e in range(8):
                    add(b0 + e * 0.5, synth_bass(bass, 0.38 * beat, 860.0, 0.34), 0.36 * c, 0.0)
                    add(b0 + e * 0.5, piano_note(mid[(e + bar) % len(mid)] + 12, 0.55 * beat, 0.95), 0.24 * c, -0.24)
                for ka in (0.0, 1.5, 2.0, 2.5):
                    add(b0 + ka, drum_hit(2, take(2), 1.42, 11.0), 0.42 * c, 0.0)
                add(b0 + 1.0, drum_hit(1, take(3), 1.02, 5.0), 0.38 * c, 0.0)
                add(b0 + 3.0, drum_hit(1, take(3), 1.04, 5.0), 0.40 * c, 0.0)
                if bar >= 12:
                    add(b0, play_inst("violin_ens", soar + 12, 3.6 * beat, 0.12, 0.36, 6600.0), 0.38 * c, 0.22)
        y = apply_reverb(y, size, 0.32, 2.1)

    # =========================================================================
    # STEM 4: TENSION — Genre-tinted Suspense & Dread
    # =========================================================================
    elif layer == 4:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            for h_at in ((0.0, 0.75, 2.0, 2.75) if 24 <= bar <= 35 else (0.0, 1.5, 2.5)):
                add(b0 + h_at, synth_bass(bass, 0.42 * beat, 280.0, 0.46), 0.40 * c, 0.0)
            add(b0, play_inst("cello_trem", bass + 12, 3.8 * beat, 0.16, 0.36, 3800.0), 0.38 * c, -0.24)
            if bar >= 8:
                add(b0 + 0.25, play_inst("violin_trem", mid[2] + (1 if bar % 2 == 0 else 0), 3.4 * beat, 0.20, 0.36, 5400.0), 0.30 * c, 0.28)
            if album_id in ("guofeng", "anime"):
                add(b0 + 0.0, play_perc("timp_mf", 0.90, 2.5), 0.34 * c, -0.14)
                if bar >= 16:
                    add(b0, play_inst("horn_sus", mid[0], 3.2 * beat, 0.16, 0.36, 3200.0), 0.30 * c, 0.18)
            elif album_id in ("blues", "country"):
                for st in (0.0, 1.5, 3.0):
                    add(b0 + st, play_inst("bass_pizz", bass + (1 if st == 1.5 else 0), 0.65 * beat, 0.008, 0.22, 2800.0), 0.38 * c, -0.12)
                if bar >= 16:
                    add(b0 + 0.5, play_inst("horn_sus", bass + 12, 2.8 * beat, 0.16, 0.35, 2800.0), 0.30 * c, 0.22)
            else:
                for s8 in range(8):
                    add(b0 + s8 * 0.5, synth_bass(bass + (12 if s8 % 3 == 0 else 0), 0.26 * beat, 760.0, 0.38), 0.26 * c, -0.18 if s8 % 2 == 0 else 0.18)
        y = apply_reverb(y, size, 0.32, 2.3)

    # =========================================================================
    # STEM 5: FURY — Genre-Authentic Combat Climax + Half-Time Act III Breakdown
    # =========================================================================
    elif layer == 5:
        for bar, (bass, fifth, mid, top) in enumerate(chords):
            b0, c = bar * 4.0, act_contour(bar)
            half_time = bar >= 36
            md = mel_arc[bar]
            anthem = mid[md % len(mid)] + (12 if bar >= 24 else 0)

            if not half_time:
                open_b = {0.0, 2.0} if bar < 16 else {0.0, 1.5, 2.5}
                if 28 <= bar <= 35:
                    open_b = {0.0, 1.0, 2.0, 3.0}
                for e in range(8):
                    ch = e * 0.5
                    pm = ch not in open_b
                    dl = 0.36 if pm else 0.90
                    drv = 5.6 if album_id in ("blues", "country", "jpop") else 7.2
                    add(b0 + ch, distorted_guitar(bass + 12, dl * beat, take(6), pm, drv, -5.0), 0.34 * c, -0.58)
                    add(b0 + ch + 0.008, distorted_guitar(fifth + 12, dl * beat, take(7), pm, drv, 6.0), 0.32 * c, 0.58)
                kicks = (0.0, 1.5, 2.0) if bar < 24 else (0.0, 0.5, 1.5, 2.0, 2.5, 3.25)
                for ka in kicks:
                    add(b0 + ka, drum_hit(2, take(2), 1.38, 10.5), 0.50 * c, 0.0)
                add(b0 + 1.0, drum_hit(1, take(3), 0.98, 4.6), 0.44 * c, -0.06)
                add(b0 + 3.0, drum_hit(1, take(3), 1.00, 4.5), 0.46 * c, 0.06)
                if bar % 4 == 0 or bar in (16, 28, 32):
                    add(b0, drum_hit(4, take(4), 0.98, 2.1), 0.36 * c, 0.28)
                for h in range(8):
                    add(b0 + h * 0.5, drum_hit(5, take(5), 1.50, 14.0), (0.19 if h % 2 == 0 else 0.12) * c, -0.26)
            else:
                add(b0, distorted_guitar(bass + 12, 3.6 * beat, take(6), False, 6.8, -5.0), 0.36 * c, -0.56)
                add(b0 + 0.01, distorted_guitar(fifth + 12, 3.6 * beat, take(7), False, 6.8, 6.0), 0.34 * c, 0.56)
                add(b0 + 0.0, drum_hit(2, take(2), 1.32, 9.0), 0.48 * c, 0.0)
                add(b0 + 0.0, play_perc("timp_f", 0.92, 2.2), 0.40 * c, -0.15)
                if bar < 46:
                    add(b0 + 2.0, drum_hit(1, take(3), 0.92, 4.0), 0.46 * c, 0.0)
                    add(b0 + 2.0, drum_hit(4, take(4), 0.94, 2.2), 0.32 * c, 0.22)

            # Signature heroic lead per genre in Fury!
            if bar >= 12:
                if album_id == "guofeng":
                    add(b0, play_inst("flute", anthem + (12 if anthem < 68 else 0), 3.2 * beat, 0.08, 0.34, 6600.0), 0.36 * c, 0.22)
                    add(b0, play_inst("violin_ens", anthem, 3.6 * beat, 0.14, 0.42, 6200.0), 0.36 * c, -0.22)
                elif album_id == "country":
                    add(b0, play_inst("solo_violin", anthem, 1.8 * beat, 0.04, 0.20, 6800.0), 0.38 * c, 0.22)
                    add(b0 + 2.0, play_inst("solo_violin", mid[(md + 2) % len(mid)] + 12, 1.8 * beat, 0.04, 0.20, 6800.0), 0.36 * c, -0.22)
                elif album_id == "blues":
                    add(b0 + 0.25, play_inst("trumpet_mute", anthem, 2.4 * beat, 0.06, 0.32, 5200.0), 0.38 * c, 0.20)
                    add(b0, play_inst("horn_sus", mid[0], 3.2 * beat, 0.12, 0.36, 3600.0), 0.34 * c, -0.20)
                elif album_id == "anime":
                    add(b0, play_inst("violin_ens", anthem + 12, 3.6 * beat, 0.10, 0.38, 6800.0), 0.38 * c, 0.20)
                    add(b0, play_inst("horn_sus", mid[2], 3.4 * beat, 0.12, 0.36, 3800.0), 0.34 * c, -0.20)
                    for e in range(4):
                        add(b0 + e, piano_note(mid[(e + bar) % len(mid)] + 12, 0.8 * beat, 0.98), 0.24 * c, 0.0)
                else:
                    add(b0, play_inst("violin_ens", anthem, 3.5 * beat, 0.14, 0.40, 6000.0), 0.34 * c, 0.20)
                    add(b0, play_inst("horn_sus", mid[0], 3.4 * beat, 0.14, 0.38, 3600.0), 0.32 * c, -0.20)
        y = apply_reverb(y, size, 0.24, 1.9)

    # =========================================================================
    # STEM 6: FILL — 1-Beat Studio Timpani + Snare-to-Tom Pickup on EVERY beat
    # =========================================================================
    elif layer == 6:
        for beat_idx in range(TOTAL_BEATS):
            add(beat_idx + 0.00, play_perc("timp_f", 0.96, 3.8), 0.46, -0.14)
            add(beat_idx + 0.00, drum_hit(0, take(8), 1.02, 7.0), 0.42, -0.22)
            add(beat_idx + 0.25, drum_hit(0, take(8), 0.96, 7.0), 0.46, -0.05)
            add(beat_idx + 0.50, drum_hit(3, take(9), 0.92, 6.5), 0.52, 0.12)
            add(beat_idx + 0.75, drum_hit(3, take(9), 0.80, 6.0), 0.58, 0.28)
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
    print(f"Wrote {out_path.name:22s} len={len(y)/SR:.3f}s rms={rms_db:.1f}dB peak={pk_db:.1f}dB", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ensure_vsco()
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(VOL2_CONFIGS.keys())
    for aid in targets:
        print(f"=== Rendering {aid} ({VOL2_CONFIGS[aid]['title']}, {VOL2_CONFIGS[aid]['bpm']} BPM) ===", flush=True)
        for lyr in range(7):
            render_vol2_stem(aid, lyr)
    print("ALL VOL2 TARGET ALBUMS RENDERED SUCCESSFULLY.", flush=True)
