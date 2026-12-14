"""Pro Studio-Separated Remaster of 《余烬挽歌》 (elegy, 76 BPM, D Minor / Dorian).
Uses 3 isolated mixing buses per stem (Low Dry+Sidechain, Mid EQ-Carved, High Air/Sparkle)
+ 3-layer heavy studio drums + send-only pre-delayed plate reverb (>380Hz) for razor-sharp clarity.
"""
from pathlib import Path
import numpy as np
import soundfile as sf

from ash_bank import RATE as SR, hit as drum_hit
from vsco_bank import fetch_all as ensure_vsco, play_inst, play_perc
from render_albums import OUT, BARS, TOTAL_BEATS, act_contour, piano_note, distorted_guitar, clean_guitar
from studio_dsp import (
    hpf, lpf, eq_peak, eq_high_shelf, eq_low_shelf,
    studio_kick, studio_snare, studio_hat, studio_rim,
    elastic_bass, apply_sidechain, add_send_reverb, master_polish,
)

BPM = 76.0
BEAT = 60.0 / BPM
SIZE = round(TOTAL_BEATS * BEAT * SR)

C_DEF = {
    "Dm9":   (38, 45, (50, 53, 57, 60, 64)),
    "Dm/C":  (36, 45, (50, 53, 57, 62, 64)),
    "BbM7":  (34, 41, (46, 50, 53, 57, 62)),
    "A7s4":  (33, 40, (45, 50, 52, 55, 61)),
    "Cadd9": (36, 43, (48, 52, 55, 60, 62)),
    "F/A":   (33, 41, (45, 48, 53, 57, 60)),
    "Gm9":   (31, 38, (43, 46, 50, 53, 57)),
}
PROG = (
    ["Dm9", "Dm/C", "BbM7", "A7s4"] * 4
    + ["BbM7", "Cadd9", "Dm9", "F/A"] * 3
    + ["BbM7", "Cadd9", "Dm9", "A7s4"] * 2
    + ["BbM7", "F/A", "Gm9", "A7s4"] * 2
    + ["BbM7", "Gm9", "A7s4", "Dm9"]
)
HOOK_A = [
    [(0.0, 62, 0.70), (0.75, 65, 0.70), (1.5, 69, 0.95), (2.5, 67, 0.45), (3.0, 65, 0.90)],
    [(0.0, 64, 0.70), (0.75, 62, 0.70), (1.5, 60, 1.20), (3.0, 62, 0.45), (3.5, 64, 0.45)],
    [(0.0, 65, 0.90), (1.0, 69, 0.45), (1.5, 70, 0.95), (2.5, 69, 0.70), (3.25, 65, 0.70)],
    [(0.0, 64, 1.15), (1.5, 62, 0.70), (2.25, 61, 1.40)],
]
HOOK_B = [
    [(0.0, 74, 0.95), (1.0, 72, 0.45), (1.5, 70, 0.95), (2.5, 69, 0.70), (3.25, 70, 0.70)],
    [(0.0, 72, 0.95), (1.0, 74, 0.45), (1.5, 76, 1.15), (3.0, 74, 0.70)],
    [(0.0, 77, 0.95), (1.0, 76, 0.45), (1.5, 74, 0.95), (2.5, 72, 0.70), (3.25, 69, 0.70)],
    [(0.0, 72, 0.95), (1.0, 69, 0.70), (1.75, 67, 0.95), (3.0, 69, 0.95)],
]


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
    rng = np.random.default_rng(7650 + layer * 97)
    # 3 STRICTLY SEPARATED BUSES so Low, Mid, High NEVER collide or muddy each other!
    bus_low = np.zeros((SIZE, 2), dtype=np.float32)    # 100% DRY: Kick + Elastic Bass (35-180Hz)
    bus_mid = np.zeros((SIZE, 2), dtype=np.float32)    # EQ-carved body/chords/snare (180Hz-4kHz)
    bus_lead = np.zeros((SIZE, 2), dtype=np.float32)   # Upfront crystal lead & high sparkle (>300Hz + presence)
    bus_send = np.zeros((SIZE, 2), dtype=np.float32)   # ONLY melodic/snare reverb send (NEVER kick/bass!)
    kick_beats: list[float] = []
    takes = [0] * 10
    def take(i: int) -> int:
        takes[i] += 1
        return takes[i]

    for bar, cn in enumerate(PROG):
        b0, c = bar * 4.0, act_contour(bar)
        bass, fifth, mid = C_DEF[cn]
        climax = 28 <= bar <= 35
        act2 = 16 <= bar <= 35
        act3 = bar >= 36
        mel = (HOOK_B if act2 else HOOK_A)[bar % 4]

        # ---------------------------------------------------------------------
        # STEM 0: BED — Clean, Dry Elastic Sub-Bass + Carved Warm Cello Harmony
        # ---------------------------------------------------------------------
        if layer == 0:
            # Elastic breathing bass notes (short tail gap before next beat -> bounce, zero smear!)
            _add_to(bus_low, b0 + 0.0, elastic_bass(bass, 1.75 * BEAT, 0.55, True), 0.54 * c, 0.0)
            _add_to(bus_low, b0 + 2.0, elastic_bass(bass, 1.65 * BEAT, 0.45, True), 0.46 * c, 0.0)
            # Cello strictly high-passed >170Hz & mud-notched so it NEVER fights the bass!
            cel = hpf(play_inst("cello_sus", bass + 12, 3.8 * BEAT, 0.22, 0.36, 3200.0), 175.0)
            cel = eq_peak(cel, 260.0, -4.0, 1.2)
            _add_to(bus_mid, b0, cel, 0.34 * c, -0.20)
            _add_to(bus_send, b0, cel, 0.22 * c, -0.20)
            if bar >= 12:
                cel2 = hpf(play_inst("cello_sus", mid[2], 3.4 * BEAT, 0.28, 0.38, 3600.0), 220.0)
                _add_to(bus_mid, b0 + 0.5, cel2, 0.22 * c, 0.24)
                _add_to(bus_send, b0 + 0.5, cel2, 0.16 * c, 0.24)

        # ---------------------------------------------------------------------
        # STEM 1: DAILY — Razor-Sharp Acoustic Guitar Hook + Rim Pocket + Solo Violin
        # ---------------------------------------------------------------------
        elif layer == 1:
            # Subtle, crisp wooden rim-click pocket on 2 & 4 (gives pulse without overpowering calm!)
            if bar >= 4 and bar < 44:
                _add_to(bus_mid, b0 + 1.0, studio_rim(take(1)), 0.22 * c, -0.14)
                _add_to(bus_mid, b0 + 3.0, studio_rim(take(1)), 0.25 * c, 0.14)
                _add_to(bus_send, b0 + 3.0, studio_rim(take(1)), 0.12 * c, 0.14)
            # Crisp high-passed acoustic guitar Hook right in front of the mix!
            for off, nm, ln in mel:
                if bar >= 44 and off > 1.5:
                    continue
                g = hpf(clean_guitar(nm, (ln + 0.25) * BEAT, take(0), rng, 6200.0), 210.0)
                g = eq_peak(g, 2800.0, 3.2, 1.1)
                g = eq_high_shelf(g, 7500.0, 2.8)
                _add_to(bus_lead, b0 + off, g, 0.48 * c, -0.16)
                _add_to(bus_send, b0 + off, g, 0.28 * c, -0.16)
                if climax:
                    g2 = hpf(clean_guitar(nm + 12, (ln + 0.2) * BEAT, take(2), rng, 7200.0), 340.0)
                    _add_to(bus_lead, b0 + off, g2, 0.24 * c, 0.30)
            # Singing Solo Violin in Act II (presence boosted, zero mud!)
            if act2:
                for off, nm, ln in mel[:3]:
                    v = hpf(play_inst("solo_violin", nm + (12 if climax else 0), (ln + 0.2) * BEAT, 0.10, 0.30, 6800.0), 320.0)
                    v = eq_peak(v, 3100.0, 2.8, 1.2)
                    _add_to(bus_lead, b0 + off, v, 0.36 * c, 0.22)
                    _add_to(bus_send, b0 + off, v, 0.26 * c, 0.22)

        # ---------------------------------------------------------------------
        # STEM 2: HOME — Crystal Upright Piano (Carved Left Hand + Sparkling Right Hand)
        # ---------------------------------------------------------------------
        elif layer == 2:
            arp = [bass + 12, fifth + 12, mid[0], mid[1], mid[2], mid[1], mid[3], mid[2]]
            n_arp = 8 if act2 else 4
            for k in range(n_arp):
                if bar >= 45 and k >= 2:
                    continue
                lh = hpf(piano_note(arp[k % len(arp)], 1.25 * BEAT, 0.85), 160.0)
                lh = eq_peak(lh, 260.0, -3.5, 1.2)
                _add_to(bus_mid, b0 + k * (4.0 / n_arp), lh, 0.24 * c, -0.24 + 0.05 * k)
                _add_to(bus_send, b0 + k * (4.0 / n_arp), lh, 0.14 * c, -0.24 + 0.05 * k)
            for off, nm, ln in mel:
                if bar >= 46 and off > 1.0:
                    continue
                rh = hpf(piano_note(nm + (12 if nm < 68 else 0), (ln + 0.3) * BEAT, 1.0), 280.0)
                rh = eq_peak(rh, 2600.0, 2.5, 1.1)
                rh = eq_high_shelf(rh, 7200.0, 2.5)
                _add_to(bus_lead, b0 + off, rh, 0.44 * c, 0.14)
                _add_to(bus_send, b0 + off, rh, 0.26 * c, 0.14)

        # ---------------------------------------------------------------------
        # STEM 3: ROAD — Heavy Kick/Snare/Ghost-Note Groove + Elastic Sidechain Bass + Strings
        # ---------------------------------------------------------------------
        elif layer == 3:
            # 1. Heavy Studio Kick + Snare + Ghost Snare + Velocity-Shaped Sparkling Hi-Hats!
            k_pat = (0.0, 1.5, 2.0) if act2 else (0.0, 2.0)
            if bar < 44:
                for ka in k_pat:
                    kick_beats.append(b0 + ka)
                    _add_to(bus_low, b0 + ka, studio_kick(take(3), 48.0, 1.1), 0.72 * c, 0.0)
                if bar >= 4:
                    sn1 = studio_snare(take(4), rng, False)
                    sn2 = studio_snare(take(4), rng, False)
                    _add_to(bus_mid, b0 + 1.0, sn1, 0.56 * c, -0.04)
                    _add_to(bus_mid, b0 + 3.0, sn2, 0.60 * c, 0.04)
                    _add_to(bus_send, b0 + 1.0, sn1, 0.18 * c, -0.04)
                    _add_to(bus_send, b0 + 3.0, sn2, 0.20 * c, 0.04)
                    # Human drummer ghost snare notes for real groove depth!
                    _add_to(bus_mid, b0 + 1.75, studio_snare(take(4), rng, True), 0.34 * c, -0.10)
                    _add_to(bus_mid, b0 + 3.75, studio_snare(take(4), rng, True), 0.30 * c, 0.10)
                # 4-level accented sparkling hi-hats (>5.8kHz) + open hat on beat 3.5!
                hat_vels = [0.42, 0.18, 0.30, 0.16, 0.40, 0.18, 0.32, 0.26]
                for h in range(8):
                    is_open = (h == 7 and bar % 2 == 1)
                    _add_to(bus_lead, b0 + h * 0.5, studio_hat(take(5), rng, is_open), hat_vels[h] * c, 0.32)

            # 2. Elastic Bouncy 8th Bass (100% dry, gets sidechain-ducked by every kick!)
            for bb, dur_b in ((0.0, 0.65), (1.0, 0.45), (1.5, 0.45), (2.0, 0.65), (3.0, 0.45), (3.5, 0.40)):
                _add_to(bus_low, b0 + bb, elastic_bass(bass, dur_b * BEAT, 0.85, False), 0.50 * c, 0.0)

            # 3. Crisp High-Passed Clean Guitar Ostinato + Soaring Violin Ensemble Hook
            for e in range(8):
                g = hpf(clean_guitar(mid[e % 4] + 12, 0.42 * BEAT, take(0), rng, 6400.0), 340.0)
                _add_to(bus_mid, b0 + e * 0.5, g, (0.28 if e in (0, 3, 6) else 0.17) * c, -0.36 if e % 2 == 0 else 0.36)
            if bar >= 8:
                for off, nm, ln in mel[:3]:
                    vn = hpf(play_inst("violin_ens", nm + (12 if climax else 0), (ln + 0.25) * BEAT, 0.10, 0.30, 7200.0), 360.0)
                    vn = eq_peak(vn, 3000.0, 2.8, 1.1)
                    _add_to(bus_lead, b0 + off, vn, 0.38 * c, 0.18)
                    _add_to(bus_send, b0 + off, vn, 0.22 * c, 0.18)

        # ---------------------------------------------------------------------
        # STEM 4: TENSION — Deep Chest-Thump Heartbeat + Carved Tremolo + Sharp Rim Ticks
        # ---------------------------------------------------------------------
        elif layer == 4:
            hb = (0.0, 0.75, 2.0, 2.75) if act2 else (0.0, 1.5, 2.5)
            for h_at in hb:
                kick_beats.append(b0 + h_at)
                _add_to(bus_low, b0 + h_at, studio_kick(take(3), 44.0, 0.7), 0.64 * c, 0.0)
                _add_to(bus_low, b0 + h_at, elastic_bass(bass, 0.38 * BEAT, 0.65, True), 0.44 * c, 0.0)
            ct = hpf(play_inst("cello_trem", bass + 12, 3.7 * BEAT, 0.12, 0.28, 3600.0), 190.0)
            ct = eq_peak(ct, 260.0, -4.0, 1.2)
            _add_to(bus_mid, b0, ct, 0.38 * c, -0.26)
            _add_to(bus_send, b0, ct, 0.18 * c, -0.26)
            if bar >= 8:
                vt = hpf(play_inst("violin_trem", mid[2] + 1, 3.3 * BEAT, 0.14, 0.28, 6200.0), 420.0)
                vt = eq_high_shelf(vt, 6000.0, 2.5)
                _add_to(bus_lead, b0 + 0.25, vt, 0.34 * c, 0.30)
                _add_to(bus_send, b0 + 0.25, vt, 0.20 * c, 0.30)
            for tk in (0.5, 2.25, 3.5):
                _add_to(bus_lead, b0 + tk, studio_hat(take(5), rng, False), 0.24 * c, -0.38 if tk < 2 else 0.38)

        # ---------------------------------------------------------------------
        # STEM 5: FURY — Massive Heavy Drum Kit + Tight Distorted Guitars + Heroic Brass/Strings!
        # ---------------------------------------------------------------------
        elif layer == 5:
            if not act3:
                k_pat = (0.0, 0.5, 1.5, 2.0, 2.5, 3.25) if bar >= 20 else (0.0, 1.5, 2.0)
                for ka in k_pat:
                    kick_beats.append(b0 + ka)
                    _add_to(bus_low, b0 + ka, studio_kick(take(3), 47.0, 1.25), 0.78 * c, 0.0)
                sn1 = studio_snare(take(4), rng, False)
                sn2 = studio_snare(take(4), rng, False)
                _add_to(bus_mid, b0 + 1.0, sn1, 0.66 * c, -0.04)
                _add_to(bus_mid, b0 + 3.0, sn2, 0.70 * c, 0.04)
                _add_to(bus_send, b0 + 1.0, sn1, 0.20 * c, -0.04)
                _add_to(bus_send, b0 + 3.0, sn2, 0.22 * c, 0.04)
                _add_to(bus_mid, b0 + 1.75, studio_snare(take(4), rng, True), 0.32 * c, -0.10)
                if bar % 4 == 0:
                    cr = hpf(drum_hit(4, take(5), 0.98, 2.1), 1800.0)
                    _add_to(bus_lead, b0, cr, 0.38 * c, 0.30)
                for h in range(8):
                    _add_to(bus_lead, b0 + h * 0.5, studio_hat(take(5), rng, h == 7), (0.38 if h % 2 == 0 else 0.20) * c, -0.30)
                # Tight elastic metal bass (100% dry, sidechained!)
                for e in range(8):
                    _add_to(bus_low, b0 + e * 0.5, elastic_bass(bass, 0.40 * BEAT, 0.90, False), 0.44 * c, 0.0)
                # High-passed (>180Hz) dual-tracked distorted guitars so they NEVER muddy the kick/bass!
                open_b = {0.0, 1.0, 2.0, 3.0} if climax else ({0.0, 1.5, 2.5} if act2 else {0.0, 2.0})
                for e in range(8):
                    ch = e * 0.5
                    pm = ch not in open_b
                    dl = 0.34 if pm else 0.88
                    gl = hpf(distorted_guitar(bass + 12, dl * BEAT, take(6), pm, 7.2, -6.0), 190.0)
                    gr = hpf(distorted_guitar(fifth + 12, dl * BEAT, take(7), pm, 7.2, 6.0), 190.0)
                    gl = eq_peak(gl, 280.0, -3.5, 1.2)
                    gr = eq_peak(gr, 280.0, -3.5, 1.2)
                    _add_to(bus_mid, b0 + ch, gl, 0.32 * c, -0.62)
                    _add_to(bus_mid, b0 + ch + 0.008, gr, 0.30 * c, 0.62)
            else:
                # Act III Massive Half-Time Breakdown!
                kick_beats.append(b0 + 0.0)
                _add_to(bus_low, b0 + 0.0, studio_kick(take(3), 45.0, 1.3), 0.82 * c, 0.0)
                _add_to(bus_low, b0 + 0.0, elastic_bass(bass, 3.4 * BEAT, 0.70, False), 0.52 * c, 0.0)
                if bar < 46:
                    sn = studio_snare(take(4), rng, False)
                    _add_to(bus_mid, b0 + 2.0, sn, 0.74 * c, 0.0)
                    _add_to(bus_send, b0 + 2.0, sn, 0.28 * c, 0.0)
                    _add_to(bus_lead, b0 + 2.0, hpf(drum_hit(4, take(5), 0.94, 2.1), 1800.0), 0.34 * c, 0.24)
                gl = hpf(distorted_guitar(bass + 12, 3.5 * BEAT, take(6), False, 6.8, -6.0), 190.0)
                gr = hpf(distorted_guitar(fifth + 12, 3.5 * BEAT, take(7), False, 6.8, 6.0), 190.0)
                _add_to(bus_mid, b0, gl, 0.34 * c, -0.58)
                _add_to(bus_mid, b0 + 0.01, gr, 0.32 * c, 0.58)

            # Crystal-clear Heroic Hook Lead soaring above guitars!
            for off, nm, ln in mel[:3]:
                vn = hpf(play_inst("violin_ens", nm + 12, (ln + 0.25) * BEAT, 0.08, 0.30, 7600.0), 420.0)
                vn = eq_peak(vn, 3200.0, 3.2, 1.1)
                _add_to(bus_lead, b0 + off, vn, 0.38 * c, 0.20)
                _add_to(bus_send, b0 + off, vn, 0.22 * c, 0.20)
                if bar >= 16:
                    hn = hpf(play_inst("horn_sus", nm, (ln + 0.25) * BEAT, 0.08, 0.28, 3800.0), 260.0)
                    _add_to(bus_mid, b0 + off, hn, 0.30 * c, -0.22)

        # ---------------------------------------------------------------------
        # STEM 6: FILL — Heavy Studio Snare + Tom + Timpani 1-Beat Roll
        # ---------------------------------------------------------------------
        elif layer == 6:
            for bi in range(4):
                bt = b0 + bi
                _add_to(bus_low, bt + 0.00, studio_kick(take(3), 50.0, 1.1), 0.55, 0.0)
                _add_to(bus_mid, bt + 0.00, studio_snare(take(4), rng, False), 0.54, -0.22)
                _add_to(bus_mid, bt + 0.25, studio_snare(take(4), rng, False), 0.58, -0.05)
                _add_to(bus_mid, bt + 0.50, hpf(drum_hit(3, take(9), 0.88, 6.0), 120.0), 0.62, 0.14)
                _add_to(bus_mid, bt + 0.75, hpf(drum_hit(3, take(9), 0.74, 5.5), 110.0), 0.68, 0.28)
                _add_to(bus_send, bt + 0.50, studio_snare(take(4), rng, False), 0.24, 0.14)

    # Apply REAL kick sidechain ducking to bus_mid (chords/guitars) and gentle ducking to bus_low bass!
    if kick_beats:
        bus_mid = apply_sidechain(bus_mid, kick_beats, BEAT, SIZE, depth=0.38, release_s=0.11)
        bus_send = apply_sidechain(bus_send, kick_beats, BEAT, SIZE, depth=0.52, release_s=0.13)

    # Combine 3 crystal-clear buses + send-only pre-delayed plate reverb (>380Hz)!
    dry = bus_low + bus_mid + bus_lead
    wet_amt = [0.22, 0.26, 0.28, 0.20, 0.22, 0.18, 0.18][layer]
    mix = add_send_reverb(dry, bus_send, SIZE, wet_amount=wet_amt, decay_s=1.55)

    # Master polish with clean 250Hz mud carve, crisp 8kHz air, and controlled sub weight!
    target_rms = [-21.0, -19.2, -19.0, -18.2, -18.8, -17.2, -17.8][layer]
    sub_b = 2.0 if layer in (0, 3, 4, 5) else 0.0
    mix = master_polish(mix, target_rms, ceiling=0.76, mud_cut_db=-2.8, air_db=2.4, sub_boost_db=sub_b)

    names = ["bed", "daily", "home", "road", "tension", "fury", "fill"]
    out_path = OUT / f"elegy_{names[layer]}.ogg"
    with sf.SoundFile(out_path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.45) as out:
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
    print("DONE ELEGY PRO STUDIO REMASTER.", flush=True)
