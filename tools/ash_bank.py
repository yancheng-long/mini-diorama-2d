"""Offline CC0 FreePats FSBS Direct and VSCO 2 CE percussion."""
from pathlib import Path
from zipfile import ZipFile
from urllib.request import urlopen
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import re
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly

ROOT = Path(__file__).resolve().parents[1]/"audit"
KIT = ROOT/"ash-kit"
RATE = 48000
DIRECT = ROOT/"direct.zip"
DRUMS = ["Snare2-HitSN_v7", "Snare2-HitSN_v9", "BDrumNewhit_v6",
         "Snare2-HitNS_v6", "cymbal-crash1_mf", "cymbal-crash1_pp"]


def fetch(name):
    p = KIT/(name+".wav")
    if not p.exists():
        url = "https://cdn.jsdelivr.net/gh/sgossner/VSCO-2-CE@master/Percussion/"+p.name
        with urlopen(url,timeout=60) as f:
            p.write_bytes(f.read())
    print(p.name, sf.info(p).duration, flush=True)


@lru_cache(None)
def strikes():
    z = ZipFile(DIRECT)
    sfz = next(n for n in z.namelist() if n.endswith(".sfz"))
    bank = {}
    for part in z.read(sfz).decode().split("<group>")[1:]:
        k = int(re.search(r"(?:pitch_keycenter|\bkey)=(\d+)",part)[1])
        paths = re.findall(r"sample=(.*?\.wav)",part)
        if paths:
            bank[k,"soft" in paths[0]] = paths
            for p in paths:
                out = KIT/Path(p).name
                if not out.exists():
                    out.write_bytes(z.read(sfz.split('/')[0]+'/'+p))
    return bank


@lru_cache(None)
def raw(name):
    x,sr = sf.read(KIT/name,always_2d=True)
    x = resample_poly(x.mean(axis=1),RATE,sr)
    x = sosfilt(butter(2,34,fs=RATE,btype="highpass",output="sos"),x)
    t = np.flatnonzero(abs(x) > .034*max(abs(x)))[0]
    x = x[max(0,t-120):]
    return x / np.std(x[:RATE//12])


def sample(x, speed, size):
    return np.interp(np.arange(size)*speed,np.arange(len(x)),x,right=0)


def string(key,size,take,soft=False,cents=0):
    bank = strikes()
    k,quiet = min(bank,key=lambda a:abs(key-a[0])+.5*(a[1]!=soft))
    variants = bank[k,quiet]
    x = raw(Path(variants[take%len(variants)]).name)
    return sample(x,2**((key-k+cents/100)/12),size)


def hit(index,take,speed,damp):
    name = DRUMS[index]+"_rr"+str(1+take%2)+("_Sum" if index<4 else "")+".wav"
    x = sample(raw(name),speed,int(RATE*min(3.5,7/damp)))
    t = np.arange(len(x))/RATE
    return x*np.exp(-damp*t)*np.minimum(1,(t[-1]-t)*60)


if __name__ == "__main__":
    KIT.mkdir(parents=True,exist_ok=True)
    if not DIRECT.exists():
        with urlopen("https://codeload.github.com/freepats/electric-guitar-FSBS-direct/zip/refs/heads/main",timeout=180) as f:
            DIRECT.write_bytes(f.read())
    strikes()
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(fetch,[n+"_rr"+str(i)+("_Sum" if j<4 else "")
                             for j,n in enumerate(DRUMS) for i in (1,2)]))
