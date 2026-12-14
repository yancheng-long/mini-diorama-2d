"""Render the two cassette scores. Python 3.10+, numpy, scipy, soundfile."""
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

OUT = Path(__file__).resolve().parents[1] / "assets/audio/score"
SR = 24000
TAU = 2 * np.pi
# Bass and upper voicing. Adjacent chords share one or more notes.
RED = [(38,57,60,64,65,69), (34,53,57,60,62,65), (41,57,60,64,67,69),
       (36,55,60,62,64,67), (31,53,58,62,65,69), (33,55,60,64,67,72)]
BLUE = [(33,55,60,64,71,72), (41,57,60,64,67,72), (36,55,59,62,64,67),
        (31,55,59,62,69,71), (38,53,57,60,64,69), (40,55,59,62,67,71)]
# Six eight-bar phrases, including a quieter bridge and a returning theme.
FORMS = [
    "01230413 01234510 41230513 14235043 01534123 01234013",
    "01432510 01432135 42130513 40154235 01432541 21034135",
]
MELODIES = [
    [[(0,3),(1.5,4),(2,5),(3.5,3)],[(.5,4),(2,2)],[(0,3),(1,2),(2.5,1)],[(1.5,2),(2,3)]],
    [[(.5,5),(1,4),(2.75,3)],[(0,2),(1.75,3),(2.5,1)],[(.5,2),(1.5,3),(3,4)],[(0,3),(2.5,2)]],
]


def render(blue, layer):
    rng = np.random.default_rng(770 + 10 * blue + layer)
    beat = 60 / (96 if blue else 80)
    form = FORMS[blue].replace(" ", "")
    size = round(len(form) * 4 * beat * SR)
    y = np.zeros((size, 2), dtype=np.float32)

    def add(at, signal, gain, pan=0):
        start = round(at * beat * SR) % size
        sound = signal[:, None] * (gain * np.sqrt([1-pan, 1+pan]))
        n = min(len(signal), size - start)
        y[start:start+n] += sound[:n]
        if n < len(signal):
            y[:len(signal)-n] += sound[n:]

    def note(at, midi, length, voice, gain=1, pan=0):
        dur = length * beat
        t = np.arange(round((dur + .85) * SR)) / SR
        hz = 440 * 2 ** ((midi - 69) / 12)
        p = TAU * hz * t + .009 * np.sin(29*t)
        tail = np.maximum(t - dur, 0)
        attack, release = .007, .14
        if voice == "pad":
            attack, release = .46, .30
            x = .48 * (np.sin(p*.997) + np.sin(p*1.003)) + .22*np.sin(p*2.001)
            x *= .85 + .15*np.sin(2*t + midi)
        elif voice == "bass":
            attack = .02
            x = np.sin(p) + .39*np.sin(2*p) + .16*np.sin(3*p) + .07*np.sin(4*p)
            x *= np.exp(-t*.84)
        elif voice == "pluck":
            # Nylon body on red, electric tines on blue.
            x = np.sin(p + (.84 if blue else .17)*np.sin(p*(2.002 if blue else 1.001))*np.exp(-5*t))
            x += .39*np.sin(2.001*p)*np.exp(-2*t) + .19*np.sin(3.003*p)*np.exp(-4*t)
            x += .09*np.sin(p*(5.003 if blue else 4.01))*np.exp(-6*t)
            x *= np.exp(-t*(1.5 if blue else 2.4))
        else:
            attack = .032
            x = np.sin(p) + .45*np.sin(p*1.004) + .16*np.sin(2*p)
            x *= np.exp(-.88*t)
        x *= (1-np.exp(-t/attack))*np.exp(-tail/release)*np.minimum(1,(t[-1]-t)/.12)
        add(at, x, gain*rng.uniform(.89,1.04), pan)

    def drum(at, kind, gain):
        t = np.arange(SR//2)/SR
        noise = rng.normal(size=len(t))
        if kind == "kick":
            x = np.sin(TAU*((54 if blue else 62)*t+2.1*(1-np.exp(-38*t))))*np.exp(-13*t)
            x += .25*np.sin(TAU*118*t)*np.exp(-21*t)
        else:
            band = (3700, 8200) if kind == "hat" else (410, 3600)
            x = sosfilt(butter(2, band, 'bandpass', fs=SR, output='sos'), noise)
            x *= np.exp(-t*(34 if kind == "hat" else 17))
            if kind == "rim":
                x += .8*np.sin(TAU*(182*t+.29*(1-np.exp(-42*t))))*np.exp(-24*t)
        add(at, x*(1-np.exp(-t*620))*np.minimum(1,(.5-t)*40), gain,
            rng.uniform(-.37,.37) if kind=="hat" else 0)

    def kit(at, hz, gain, pan, snare=False):
        t = np.arange(SR//2)/SR
        noise = rng.normal(size=len(t))
        if hz:
            p = TAU * (hz*t + .67*(1-np.exp(-48*t)))
            x = (np.sin(p)+.31*np.sin(1.54*p))*np.exp(-t*(25 if snare else 15))
            x += noise*np.exp(-t*135)*.19
            if snare:
                x += sosfilt(butter(2,[720,7100],fs=SR,btype="bandpass",output="sos"),noise)*.74*np.exp(-23*t)
        else:
            x = sosfilt(butter(2,[2900,9400],fs=SR,btype="bandpass",output="sos"),noise)*np.exp(-7*t)
        add(at,x*(1-np.exp(-780*t))*np.minimum(1,(.5-t)*40),gain,pan)

    for bar, chord in enumerate(form):
        c = (BLUE if blue else RED)[int(chord)]
        b = bar * 4
        phrase, j = divmod(bar, 8)
        bass = c[0]
        if layer == 0:
            for i in (1,2,3):
                note(b+.04*i, c[i], 3.68, "pad", .34, (i-2)*.48)
            note(b, bass, 3.65, "pad", .46)
        elif layer == 1:
            if j != 7 and not (phrase == 3 and j%2):
                for k,(off,idx) in enumerate(MELODIES[blue][j%4]):
                    if (phrase+j)%4 == 0 and k == 1:
                        continue
                    high = 12 if (phrase in (2,4) and j in (2,3,6)) else 0
                    note(b+off, c[idx]+high, 1.6, "pluck", .78 if k else 1, -.18)
            if j in (1,5,7):
                note(b+3, c[2], 1.1, "lead", .4,.4)
        elif layer == 2:
            for k,idx in enumerate(([1,2,3,5,4,3] if not blue else [2,1,3,4,5,3])):
                note(b+k*.5 + (.04 if k%2 else 0), c[idx], 1.6, "pluck", .52, .34*(-1)**k)
            if j%4 != 3:
                note(b+.1, c[4]+(12 if j==4 else 0), 2.9, "lead", .47,.24)
            note(b, bass+12, 3.3, "lead", .55,-.1)
        elif layer == 3:
            for off,step in [(0,0),(1.5,7),(2.5,12),(3.5,7)]:
                note(b+off,bass+step,.62,"bass",.68)
            for off in ([0,1.5,2.5] if blue else [0,2,2.75]):
                drum(b+off,"kick",.88)
            for off in [1,3]:
                drum(b+off+.012,"rim",.48)
            for k in range(8):
                drum(b+k*.5,"hat",.11 if k%2 else .045)
            for k in range(4):
                note(b+k+.5,c[2+k%2],.24,"pluck",.29,.45)
        elif layer == 4:
            for off in (0,.39,2,2.39):
                drum(b+off,"kick",.62 if off%2==0 else .34)
            for k in range(8):
                note(b+k*.5,bass+(12 if k%3 else 19),.24,"bass",.44 if k%2 else .76)
            note(b,bass+19,3.8,"pad",.33,.32)
            note(b+.5,bass+20,3.1,"pad",.14,-.35)
        elif layer == 5:
            # Full kit. The first stroke sits just behind the grid to allow
            # for the Godot mix buffer when opening the stem on a downbeat.
            for off in ([0, .75, 1.5, 2, 2.75, 3.5] if blue else [0, 1.5, 2, 2.75]):
                drum(b+off+.046, "kick", 1.15)
            for off in (1, 3):
                kit(b+off+.046, 191 if blue else 175, .96, -.13, True)
                if j%2:
                    kit(b+off-.19, 183, .23, -.12, True)
            for k in range(8):
                drum(b+k*.5+.046,"hat",.18 if k%2 else .12)
            if j%4 == 0:
                kit(b+.046, 0, .22, .44)
            if j%4 == 3:
                for k in range(3):
                    kit(b+3.25+.25*k, 164-32*k, .62+.1*k, -.35+k*.33)
        else:
            # One-beat pickup at every beat. Only one is unmuted per entry.
            for pulse in range(4):
                start = b+pulse
                for k,(off,hz) in enumerate([(.055,188),(.19,188),(.32,166),(.55,132),(.77,96)]):
                    kit(start+off,hz*(1.085 if blue else 1),[.64,.36,.74,.93,1.12][k],
                        [-.15,-.13,-.38,.06,.48][k], k<2)
    # Circular convolution folds the final room tail back into the first beat.
    for ch in range(2):
        t = np.arange(SR*2)/SR
        ir = rng.normal(size=len(t))*np.exp(-t*(3.4 if blue else 4.2))*(t>.029)
        ir = sosfilt(butter(2, [310,4200], 'bandpass', fs=SR,output='sos'),ir)
        ir /= np.linalg.norm(ir)
        wet = fftconvolve(y[:,ch], ir)
        wet[:len(ir)-1] += wet[size:]
        y[:,ch] += wet[:size]*(.32 if layer < 3 else .12)
    y *= 10**([-37,-33,-33,-32,-33,-32,-33][layer]/20) / np.sqrt(np.mean(y*y))
    assert np.max(abs(y)) < .86
    path = OUT / (("blue" if blue else "red") + "_" +
                  ["bed","daily","home","road","tension","fury","fill"][layer]+".ogg")
    with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS") as out:
        for i in range(0, size, 4096):
            out.write(y[i:i+4096])
    print(path.name, size, round(float(np.max(abs(y))),3), flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for album in range(2):
        for track in range(7):
            render(album, track)
