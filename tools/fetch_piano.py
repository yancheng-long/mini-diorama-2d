"""Cache CC0 upright piano strikes for the offline score renderer."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.request import urlopen
import soundfile as sf
from io import BytesIO

ROOT = "https://cdn.jsdelivr.net/gh/sgossner/VSCO-2-CE@master/Keys/Upright%20Piano/"
CACHE = Path(__file__).resolve().parents[1] / "audit/piano"
KEYS = list(range(29, 86, 4))


def fetch(key):
    out = CACHE / f"{key}.wav"
    if out.is_file():
        return
    url = ROOT + f"Player_dyn1_rr1_{(key-21)//2:03d}.wav"
    for retry in range(3):
        try:
            with urlopen(url, timeout=45) as response:
                audio = response.read()
            assert sf.info(BytesIO(audio)).duration > 1
            out.write_bytes(audio)
            print(key, len(audio), flush=True)
            return
        except OSError as exc:
            if retry == 2:
                raise exc


if __name__ == "__main__":
    CACHE.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=6) as pool:
        list(pool.map(fetch, KEYS))
