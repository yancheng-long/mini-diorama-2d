"""Pro Studio DSP, EQ Carving, Multi-Layer Heavy Drums, Elastic Sidechain Bass & Send-Only Reverb.
Designed specifically to eliminate low-mid mud (200-400Hz), give kicks/snares real physical weight,
give bass elastic bounce via kick sidechain ducking, and achieve crystal-clear Low/Mid/High separation.
"""
from functools import lru_cache
import numpy as np
from scipy.signal import butter, sosfilt, oaconvolve
from ash_bank import RATE as SR, hit as vsco_drum_hit

TAU = 2.0 * np.pi


# =============================================================================
# 1. PRECISION STUDIO EQ FILTERS (HPF, LPF, Peaking Bell, High-Shelf Air)
# =============================================================================
def hpf(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, np.clip(hz, 20.0, SR * 0.45), btype="highpass", fs=SR, output="sos"), x, axis=0).astype(np.float32)


def lpf(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, np.clip(hz, 60.0, SR * 0.48), btype="lowpass", fs=SR, output="sos"), x, axis=0).astype(np.float32)


def _biquad_sos(b0, b1, b2, a0, a1, a2) -> np.ndarray:
    return np.array([[b0 / a0, b1 / a0, b2 / a0, 1.0, a1 / a0, a2 / a0]], dtype=np.float64)


def eq_peak(x: np.ndarray, hz: float, gain_db: float, q: float = 1.2) -> np.ndarray:
    """RBJ Peaking EQ filter (carve 250Hz mud or boost 2.5kHz presence)."""
    if abs(gain_db) < 0.05:
        return x
    A = 10.0 ** (gain_db / 40.0)
    w0 = TAU * np.clip(hz, 30.0, SR * 0.45) / SR
    alpha = np.sin(w0) / (2.0 * q)
    cw = np.cos(w0)
    sos = _biquad_sos(1 + alpha * A, -2 * cw, 1 - alpha * A, 1 + alpha / A, -2 * cw, 1 - alpha / A)
    return sosfilt(sos, x, axis=0).astype(np.float32)


def eq_high_shelf(x: np.ndarray, hz: float, gain_db: float, slope: float = 0.8) -> np.ndarray:
    """RBJ High-Shelf EQ for crisp studio air & hi-hat/string sparkle (6-12 kHz)."""
    if abs(gain_db) < 0.05:
        return x
    A = 10.0 ** (gain_db / 40.0)
    w0 = TAU * np.clip(hz, 400.0, SR * 0.45) / SR
    cw, sw = np.cos(w0), np.sin(w0)
    alpha = sw / 2.0 * np.sqrt((A + 1.0 / A) * (1.0 / slope - 1.0) + 2.0)
    sq = 2.0 * np.sqrt(A) * alpha
    b0 = A * ((A + 1) + (A - 1) * cw + sq)
    b1 = -2 * A * ((A - 1) + (A + 1) * cw)
    b2 = A * ((A + 1) + (A - 1) * cw - sq)
    a0 = (A + 1) - (A - 1) * cw + sq
    a1 = 2 * ((A - 1) - (A + 1) * cw)
    a2 = (A + 1) - (A - 1) * cw - sq
    return sosfilt(_biquad_sos(b0, b1, b2, a0, a1, a2), x, axis=0).astype(np.float32)


def eq_low_shelf(x: np.ndarray, hz: float, gain_db: float, slope: float = 0.8) -> np.ndarray:
    """RBJ Low-Shelf EQ for controlled sub-bass weight."""
    if abs(gain_db) < 0.05:
        return x
    A = 10.0 ** (gain_db / 40.0)
    w0 = TAU * np.clip(hz, 30.0, 400.0) / SR
    cw, sw = np.cos(w0), np.sin(w0)
    alpha = sw / 2.0 * np.sqrt((A + 1.0 / A) * (1.0 / slope - 1.0) + 2.0)
    sq = 2.0 * np.sqrt(A) * alpha
    b0 = A * ((A + 1) - (A - 1) * cw + sq)
    b1 = 2 * A * ((A - 1) - (A + 1) * cw)
    b2 = A * ((A + 1) - (A - 1) * cw - sq)
    a0 = (A + 1) + (A - 1) * cw + sq
    a1 = -2 * ((A - 1) + (A + 1) * cw)
    a2 = (A + 1) + (A - 1) * cw - sq
    return sosfilt(_biquad_sos(b0, b1, b2, a0, a1, a2), x, axis=0).astype(np.float32)


# =============================================================================
# 2. MULTI-LAYER HEAVY STUDIO DRUMS (Weight + Punch + Transient Crack)
# =============================================================================
def studio_kick(take: int = 0, sub_hz: float = 49.0, punch: float = 1.0) -> np.ndarray:
    """3-layer heavy studio kick:
      L1: Deep 155->49Hz sine chest-thump (weight!)
      L2: Real VSCO acoustic bass drum body pitched DOWN (0.88x) for organic wood thud
      L3: Crisp 2.6kHz beater click (cuts cleanly through dense mixes)
    """
    n = int(0.42 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    # L1: Sub-drop chest weight
    f_sweep = sub_hz + 115.0 * np.exp(-t * 42.0) + 35.0 * np.exp(-t * 140.0)
    ph = np.cumsum(TAU * f_sweep / SR)
    sub = np.sin(ph) * (1.0 - np.exp(-t / 0.0025)) * np.exp(-t * 7.8)
    # L2: Real VSCO drum body (low-passed 240Hz, pitched down for weight!)
    raw_bd = vsco_drum_hit(2, take, 0.88, 6.5)
    bd = np.zeros(n, dtype=np.float32)
    m = min(n, len(raw_bd))
    bd[:m] = lpf(raw_bd[:m], 260.0) * 0.65
    # L3: Crisp beater click transient
    click = np.sin(TAU * 2650.0 * t) * np.exp(-t * 320.0) * 0.28 * punch
    out = (sub * 0.92 + bd * 0.55 + click) * np.minimum(1.0, (t[-1] - t) / 0.03)
    return (np.tanh(out * 1.25) * 0.85).astype(np.float32)


def studio_snare(take: int = 0, rng: np.random.Generator | None = None, ghost: bool = False) -> np.ndarray:
    """3-layer weighted studio snare:
      L1: 205Hz shell body thump (weight!)
      L2: Real VSCO acoustic snare hit (organic snap)
      L3: Crisp 4.5-10kHz snare-wire crack (cuts through mids)
    """
    n = int((0.18 if ghost else 0.34) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    if rng is None:
        rng = np.random.default_rng(take + 42)
    # L1: Shell body punch
    f_body = 185.0 + 65.0 * np.exp(-t * 65.0)
    body = np.sin(np.cumsum(TAU * f_body / SR)) * np.exp(-t * (28.0 if ghost else 16.5))
    # L2: Real VSCO snare
    raw_sn = vsco_drum_hit(1 if not ghost else 3, take, 0.96 if not ghost else 1.06, 5.2 if not ghost else 11.0)
    sn = np.zeros(n, dtype=np.float32)
    m = min(n, len(raw_sn))
    sn[:m] = hpf(raw_sn[:m], 160.0)
    # L3: Crisp wire sizzle crack
    noise = rng.normal(size=n).astype(np.float32)
    wires = sosfilt(butter(2, [3400.0, 11500.0], btype="bandpass", fs=SR, output="sos"), noise).astype(np.float32)
    wires *= (1.0 - np.exp(-t / 0.002)) * np.exp(-t * (32.0 if ghost else 14.5))
    scale = 0.32 if ghost else 1.0
    out = (body * 0.62 + sn * 0.65 + wires * 0.48) * scale * np.minimum(1.0, (t[-1] - t) / 0.025)
    return (np.tanh(out * 1.22) * 0.85).astype(np.float32)


def studio_hat(take: int = 0, rng: np.random.Generator | None = None, open_hat: bool = False) -> np.ndarray:
    """Crisp sparkling high-frequency hi-hat (strictly > 5.5 kHz so it NEVER muddies the mids!)."""
    n = int((0.36 if open_hat else 0.095) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    if rng is None:
        rng = np.random.default_rng(take + 99)
    raw = vsco_drum_hit(5, take, 1.45 if open_hat else 1.78, 8.0 if open_hat else 34.0)
    h = np.zeros(n, dtype=np.float32)
    m = min(n, len(raw))
    h[:m] = raw[:m]
    shimmer = rng.normal(size=n).astype(np.float32) * np.exp(-t * (9.5 if open_hat else 42.0)) * 0.25
    mix = hpf(h + shimmer, 5800.0, order=2)
    mix = eq_high_shelf(mix, 9500.0, 3.0)
    return (mix * np.minimum(1.0, (t[-1] - t) / 0.012) * 0.72).astype(np.float32)


def studio_rim(take: int = 0) -> np.ndarray:
    """Crisp woody rim-click / cross-stick (clean 800-3500 Hz pocket)."""
    raw = vsco_drum_hit(3, take, 1.28, 18.0)
    out = sosfilt(butter(2, [650.0, 4800.0], btype="bandpass", fs=SR, output="sos"), raw).astype(np.float32)
    return (out * 0.75).astype(np.float32)


# =============================================================================
# 3. ELASTIC BOUNCY BASS + REAL KICK SIDECHAIN DUCKING
# =============================================================================
def elastic_bass(midi: int, dur_sec: float, pluck: float = 0.75, warm: bool = True) -> np.ndarray:
    """Tight, elastic studio bass with:
      - Clean sub sine fundamental (50-110 Hz)
      - Punchy 25ms mid-pluck attack (gives physical string/synth bounce!)
      - Crisp gated release so consecutive notes BREATHE instead of smearing!
    """
    n = int((dur_sec + 0.09) * SR)
    t = np.arange(n, dtype=np.float32) / SR
    hz = 440.0 * (2.0 ** ((midi - 69) / 12.0))
    # Subtle micro pitch-drop on attack for rubbery bass elasticity
    hz_t = hz * (1.0 + 0.045 * np.exp(-t * 60.0))
    p = np.cumsum(TAU * hz_t / SR)
    sub = np.sin(p)
    harm = (0.52 * np.sin(2.0 * p) + 0.28 * np.sin(3.0 * p) + 0.14 * np.sin(4.0 * p)) * (0.28 + pluck * np.exp(-t * 16.0))
    x = (sub * 0.86 + harm * (0.58 if warm else 0.75)).astype(np.float32)
    x = lpf(x, 620.0 if warm else 1150.0)
    x = eq_peak(x, 260.0, -3.5, 1.3)  # Carve low-mid mud so bass stays tight & bouncy!
    env = (1.0 - np.exp(-t / 0.005)) * np.exp(-t * 1.15) * np.exp(-np.maximum(t - dur_sec * 0.92, 0.0) * 28.0)
    return (np.tanh(x * env * 1.25) * 0.78 * np.minimum(1.0, (t[-1] - t) / 0.02)).astype(np.float32)


def apply_sidechain(y: np.ndarray, kick_beats: list[float], beat_sec: float, size: int,
                    depth: float = 0.62, release_s: float = 0.12) -> np.ndarray:
    """Real mathematical sidechain ducking on bass/pads whenever a kick hits -> instant groove bounce!"""
    if not kick_beats:
        return y
    env = np.ones(size, dtype=np.float32)
    rel_n = int(release_s * 3.5 * SR)
    curve = 1.0 - depth * np.exp(-np.arange(rel_n, dtype=np.float32) / (release_s * SR))
    # Fast 4ms attack ramp into duck
    att_n = min(int(0.004 * SR), rel_n)
    curve[:att_n] = np.linspace(1.0, curve[att_n], att_n, dtype=np.float32)
    for kb in kick_beats:
        s0 = round(kb * beat_sec * SR) % size
        n = min(rel_n, size - s0)
        env[s0:s0 + n] = np.minimum(env[s0:s0 + n], curve[:n])
        if n < rel_n:
            rem = rel_n - n
            env[:rem] = np.minimum(env[:rem], curve[n:])
    return (y * env[:, None]).astype(np.float32)


# =============================================================================
# 4. SEND-ONLY HIGH-PASSED REVERB (ZERO MUD ON BASS/KICK!)
# =============================================================================
@lru_cache(None)
def _clean_plate_ir(decay_s: float = 1.65) -> np.ndarray:
    rng = np.random.default_rng(int(decay_s * 1000) + 777)
    n = int(decay_s * SR)
    t = np.arange(n, dtype=np.float32) / SR
    ir = np.zeros((n, 2), dtype=np.float32)
    # 22ms pre-delay keeps dry transients razor-sharp in front of the reverb!
    pre = int(0.022 * SR)
    for ch in range(2):
        noise = rng.normal(size=n).astype(np.float32)
        env = np.exp(-t * (6.2 / decay_s)) * (1.0 - np.exp(-t / 0.015))
        wet = sosfilt(butter(2, [380.0, 5200.0], btype="bandpass", fs=SR, output="sos"), noise * env)
        ir[pre:, ch] = wet[:n - pre]
    ir /= max(1e-5, float(np.sqrt(np.sum(ir ** 2))))
    return ir


def add_send_reverb(dry: np.ndarray, send: np.ndarray, size: int, wet_amount: float = 0.22, decay_s: float = 1.65) -> np.ndarray:
    """Apply clean pre-delayed, high-passed (>380Hz) plate reverb ONLY to the send bus, leaving lows 100% dry & tight!"""
    if wet_amount <= 0.0:
        return dry
    ir = _clean_plate_ir(decay_s)
    out = dry.copy()
    for ch in range(2):
        conv = oaconvolve(send[:, ch], ir[:, ch], mode="full").astype(np.float32)
        tail = conv[size:]
        wrapped = conv[:size].copy()
        wrapped[:len(tail)] += tail
        out[:, ch] += wrapped * wet_amount
    return out


def master_polish(y: np.ndarray, target_rms_db: float, ceiling: float = 0.72,
                  mud_cut_db: float = -2.5, air_db: float = 2.0, sub_boost_db: float = 0.0) -> np.ndarray:
    """Clean 3-band studio master bus polish:
      - High-pass rumble < 28Hz
      - Carve low-mid mud around 250Hz
      - Optional controlled sub weight around 65Hz
      - Add silky high-shelf air above 8kHz
      - Smooth saturation ceiling (zero harsh clipping)
    """
    y = hpf(y, 28.0, order=2)
    y = eq_peak(y, 250.0, mud_cut_db, q=1.1)
    if abs(sub_boost_db) > 0.05:
        y = eq_low_shelf(y, 82.0, sub_boost_db)
    y = eq_high_shelf(y, 7800.0, air_db)
    cur_rms = max(1e-6, float(np.sqrt(np.mean(y ** 2))))
    y *= (10.0 ** (target_rms_db / 20.0)) / cur_rms
    return (ceiling * np.tanh(y / ceiling)).astype(np.float32)
