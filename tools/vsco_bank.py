"""Real CC0 VSCO 2 CE studio sample bank (Strings, Brass, Woodwinds, Harp, Organ, Industrial Percussion).
Reads local audit/vscotree.json and caches a compact multi-sampled pitch set in audit/vsco-orch/.
"""
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import json
from pathlib import Path
import re
from urllib.parse import quote
from urllib.request import urlopen
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly

ROOT = Path(__file__).resolve().parents[1] / "audit"
CACHE = ROOT / "vsco-orch"
TREE = ROOT / "vscotree.json"
CDN = "https://cdn.jsdelivr.net/gh/sgossner/VSCO-2-CE@master/"
SR = 48000

NOTE_MAP = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
            "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
NOTE_RE = re.compile(r"[_\-\s]([A-G]#?)(-?\d)(?:[_\.\-\s]|$)")

GROUPS = {
    "solo_violin":  ("Strings/Solo Violin/Arco Vib/", 8),
    "cello_sus":    ("Strings/Cello Section/susvib/", 8),
    "cello_trem":   ("Strings/Cello Section/trem/", 6),
    "violin_ens":   ("Strings/Violin Section/susVib/", 8),
    "violin_trem":  ("Strings/Violin Section/Trem/", 6),
    "harp":         ("Strings/Harp/", 9),
    "bass_pizz":    ("Strings/Solo Contrabass/Pizz/", 8),
    "horn_sus":     ("Brass/F Horn/sus/", 8),
    "trumpet_mute": ("Brass/Trumpet/harmonM-sus/", 8),
    "flute":        ("Woodwinds/Flute/expvib/", 8),
}

EXTRA_PERC = {
    "anvil":   "Percussion/Anvil_Hit1_v2_Sum.wav",
    "brake":   "Percussion/BrakeDrum1_Hammer_v2_Sum.wav",
    "bowcym":  "Percussion/susCymb1-bow-3.wav",
    "timp_f":  "Percussion/timp-snare_f.wav",
    "timp_mf": "Percussion/timpsnare_mf.wav",
}


def _parse_midi(path: str) -> int | None:
    name = Path(path).name
    m = NOTE_RE.search(name)
    if not m:
        return None
    note, octv = m.group(1), int(m.group(2))
    # VSCO 2 octave convention: C3 ≈ MIDI 60 in some patches, C4 = 60 in standard;
    # normalize so Solo Violin / Flute / Trumpet sit in natural playable MIDI range.
    midi = (octv + 1) * 12 + NOTE_MAP[note]
    return midi


@lru_cache(None)
def _catalog() -> dict[str, list[tuple[int, str]]]:
    data = json.loads(TREE.read_text(encoding="utf-8"))
    all_wavs = [x["path"] for x in data["tree"] if x["path"].endswith(".wav")]
    cat: dict[str, list[tuple[int, str]]] = {}
    for key, (prefix, max_n) in GROUPS.items():
        by_midi: dict[int, str] = {}
        for p in all_wavs:
            if not p.startswith(prefix):
                continue
            m = _parse_midi(p)
            if m is None:
                continue
            # Prefer v1 / mf / rr1 for consistent studio timbre
            if m not in by_midi or any(tok in p.lower() for tok in ("_v1", "_mf", "_rr1")):
                by_midi[m] = p
        items = sorted(by_midi.items())
        if len(items) > max_n:
            idx = np.linspace(0, len(items) - 1, max_n).round().astype(int)
            items = [items[i] for i in idx]
        # Shift octave if VSCO folder uses C3=middle-C convention (median < expected)
        if items:
            med = items[len(items) // 2][0]
            expected = {
                "solo_violin": 69, "violin_ens": 69, "violin_trem": 69,
                "cello_sus": 48, "cello_trem": 48, "bass_pizz": 36,
                "horn_sus": 55, "trumpet_mute": 64, "flute": 72, "harp": 60,
            }[key]
            shift = round((expected - med) / 12.0) * 12
            if shift != 0:
                items = [(m + shift, p) for m, p in items]
        cat[key] = items
    return cat


def _local_path(repo_path: str) -> Path:
    safe = repo_path.replace("/", "__").replace(" ", "_")
    return CACHE / safe


def _download_one(repo_path: str) -> None:
    out = _local_path(repo_path)
    if out.is_file() and out.stat().st_size > 1024:
        return
    url = CDN + quote(repo_path)
    for retry in range(3):
        try:
            with urlopen(url, timeout=45) as resp:
                raw = resp.read()
            out.write_bytes(raw)
            return
        except Exception:
            if retry == 2:
                raise


def fetch_all() -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    cat = _catalog()
    targets = [p for items in cat.values() for _, p in items] + list(EXTRA_PERC.values())
    missing = [p for p in targets if not _local_path(p).is_file()]
    if missing:
        print(f"Downloading {len(missing)} real VSCO 2 CE samples into audit/vsco-orch/ ...", flush=True)
        with ThreadPoolExecutor(max_workers=8) as pool:
            list(pool.map(_download_one, missing))
    print(f"VSCO 2 CE studio bank ready: {len(targets)} samples across {len(cat)} instruments + {len(EXTRA_PERC)} perc.", flush=True)


@lru_cache(None)
def _load_wav(repo_path: str) -> np.ndarray:
    p = _local_path(repo_path)
    if not p.is_file():
        _download_one(repo_path)
    x, sr = sf.read(p, always_2d=True)
    mono = x.mean(axis=1).astype(np.float32)
    if sr != SR:
        mono = resample_poly(mono, SR, sr).astype(np.float32)
    mono = sosfilt(butter(2, 32.0, btype="highpass", fs=SR, output="sos"), mono).astype(np.float32)
    nz = np.flatnonzero(np.abs(mono) > 0.012 * max(1e-5, float(np.max(np.abs(mono)))))
    if len(nz):
        mono = mono[max(0, int(nz[0]) - 80):]
    rms = max(1e-5, float(np.sqrt(np.mean(mono[:min(len(mono), SR)] ** 2))))
    return (mono / rms * 0.18).astype(np.float32)


def play_inst(inst: str, midi: int, dur_sec: float, attack: float = 0.06,
              release: float = 0.32, bright_hz: float = 6800.0, cents: float = 0.0) -> np.ndarray:
    """Render a pitch-shifted real studio sample with smooth sustain & envelope."""
    items = _catalog()[inst]
    base_midi, repo_path = min(items, key=lambda it: abs(it[0] - midi))
    raw = _load_wav(repo_path)
    ratio = 2.0 ** (((midi - base_midi) + cents / 100.0) / 12.0)
    n = int((dur_sec + release + 0.12) * SR)
    idx = np.arange(n, dtype=np.float64) * ratio
    # If requested note is longer than sample, crossfade-loop the sustain middle gently
    max_i = len(raw) - 2
    if idx[-1] >= max_i and max_i > SR // 2:
        loop_a = int(max_i * 0.35)
        loop_b = int(max_i * 0.78)
        span = max(1, loop_b - loop_a)
        idx = np.where(idx < loop_b, idx, loop_a + np.mod(idx - loop_a, span))
    x = np.interp(idx, np.arange(len(raw), dtype=np.float64), raw, right=0.0).astype(np.float32)
    if bright_hz < 14000.0:
        x = sosfilt(butter(2, bright_hz, btype="lowpass", fs=SR, output="sos"), x).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    env_a = 1.0 - np.exp(-t / max(0.004, attack))
    env_r = np.exp(-np.maximum(t - dur_sec, 0.0) / max(0.04, release))
    fade_end = np.minimum(1.0, (t[-1] - t) / 0.08)
    return (x * env_a * env_r * fade_end).astype(np.float32)


def play_perc(name: str, speed: float = 1.0, damp: float = 3.5) -> np.ndarray:
    raw = _load_wav(EXTRA_PERC[name])
    n = min(int(SR * 2.5), int(len(raw) / max(0.25, speed)))
    idx = np.arange(n, dtype=np.float64) * speed
    x = np.interp(idx, np.arange(len(raw), dtype=np.float64), raw, right=0.0).astype(np.float32)
    t = np.arange(n, dtype=np.float32) / SR
    return (x * np.exp(-t * damp) * np.minimum(1.0, (t[-1] - t) / 0.05)).astype(np.float32)


if __name__ == "__main__":
    fetch_all()
