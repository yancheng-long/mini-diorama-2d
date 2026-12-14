"""Render the original default score. Python 3.10+, numpy, scipy, soundfile."""
from pathlib import Path
import numpy as np
from fetch_piano import CACHE, KEYS
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

OUT = Path(__file__).resolve().parents[1] / "assets/audio/score"
HOME_RATE = 24000
TAU = 2 * np.pi
chords = [(40,55,59,64,66,71),(36,55,60,64,67,71),(31,55,59,62,67,69),
          (38,54,57,62,64,69),(33,52,57,60,64,67),(35,54,59,62,66,69)]
form = "01230415 01234135 21430135 40152315 01234125 04132015".replace(" ","")


# Ash: D pedal, flattened second and a falling minor third. Keep the
# previous arrangement and random sequence intact for the Home cassette.
ASH = [(38,50,57,62,65,69),(34,50,53,58,62,65),(39,51,58,63,67,70),
       (36,48,55,60,62,67),(31,50,55,58,62,65),(33,52,57,61,64,70)]
ASH_FORM = "0002 0145 0013 4215 4020 3145 0012 0405 1130 4215 0201 4350".replace(" ","")


def render(layer, ash=False):
    rng = np.random.default_rng((8700 if ash else 4100) + layer)
    if ash:
        from ash_bank import RATE, string, hit
    SR = RATE if ash else HOME_RATE
    beat = 60 / 90
    takes = [0]*8
    def take(i):
        takes[i] += 1
        return takes[i]
    size = round(len(form) * 4 * beat * SR)
    y = np.zeros((size, 2), dtype=np.float32)

    def add(at, signal, gain, pan=0):
        start = round(at * beat * SR) % size
        if ash and layer != 6:
            # Shape whole phrases, not individual PCM blocks.
            gain *= contour * rng.uniform(.96,1.04)
        sound = (signal[:,None] if signal.ndim==1 else signal) * (gain * np.sqrt([1-pan, 1+pan]))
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
            if ash:
                x = string(midi,len(t),take(7),True,rng.uniform(-3,3))
                x = sosfilt(butter(2,5200,fs=SR,output="sos"),x)
                x *= np.exp(-t*.74-np.maximum(t-dur,0)*6)*np.minimum(1,(t[-1]-t)*20)
                add(at+rng.uniform(-.012,.012),x,.58*gain,pan)
                return
            # Short plucked notes above the piano.
            x = np.sin(p +  .17*np.sin(p*1.001)*np.exp(-5*t))
            x += .39*np.sin(2.001*p)*np.exp(-2*t) + .19*np.sin(3.003*p)*np.exp(-4*t)
            x += .09*np.sin(p*4.01)*np.exp(-6*t)
            x *= np.exp(-t*2.4)
        else:
            raise ValueError(voice)
        x *= (1-np.exp(-t/attack))*np.exp(-tail/release)*np.minimum(1,(t[-1]-t)/.12)
        add(at, x, gain*rng.uniform(.89,1.04), pan)

    def drum(at, kind, gain):
        t = np.arange(SR//2)/SR
        noise = rng.normal(size=len(t))
        if ash:
            if kind=="kick":
                body=hit(2,take(2),rng.uniform(1.48,1.55),12)
                click=np.sin(TAU*(54*t+2.6*(1-np.exp(-50*t))))*np.exp(-17*t)
                add(at,click+.37*body[:len(t)],gain)
            else:
                add(at,hit(5,take(5),1.6,31),gain*.55,.37)
            return
        if kind == "kick":
            x = np.sin(TAU*(62*t+2.1*(1-np.exp(-38*t))))*np.exp(-13*t)
            x += .25*np.sin(TAU*118*t)*np.exp(-21*t)
        else:
            band = (3700, 8200)
            x = sosfilt(butter(2, band, 'bandpass', fs=SR, output='sos'), noise)
            x *= np.exp(-t*34)
        add(at, x*(1-np.exp(-t*620))*np.minimum(1,(.5-t)*40), gain,
            rng.uniform(-.37,.37) if kind=="hat" else 0)

    def kit(at, hz, gain, pan, snare=False):
        t = np.arange(SR//2)/SR
        noise = rng.normal(size=len(t))
        if ash:
            if snare:
                kind = int(gain>1.2)
                x=hit(kind,take(kind),rng.uniform(.94,1.02),4.5)
                add(at+rng.uniform(-.008,.008),x,gain*.42,pan)
            elif hz:
                x=hit(3,take(3),hz/192,7)
                add(at,x,.39*gain,pan)
            else:
                crash = gain>.4
                x=hit(4 if crash else 5,take(4),rng.uniform(.96,1.09) if crash else 1.49,2.45 if crash else 17)
                add(at,x,gain*.41,pan)
            return
        if hz:
            p = TAU * (hz*t + .67*(1-np.exp(-48*t)))
            x = (np.sin(p)+.31*np.sin(1.54*p))*np.exp(-t*(25 if snare else 15))
            x += noise*np.exp(-t*135)*.19
            if snare:
                x += sosfilt(butter(2,[720,7100],fs=SR,btype="bandpass",output="sos"),noise)*.74*np.exp(-23*t)
        else:
            x = sosfilt(butter(2,[2900,9400],fs=SR,btype="bandpass",output="sos"),noise)*np.exp(-7*t)
        add(at,x*(1-np.exp(-780*t))*np.minimum(1,(.5-t)*40),gain,pan)

    # CC0 VSCO 2 CE upright. Cache transpositions offline, preserve pedal tails.
    strikes = {}

    def piano(at, key, beats, vel=.7):
        if key not in strikes:
            source = min(KEYS, key=lambda n: abs(n-key))
            samples, rate = sf.read(CACHE/f"{source}.wav", always_2d=True)
            if ash:
                from scipy.signal import resample_poly
                from fractions import Fraction
                ratio = Fraction(SR/rate*2**((source-key)/12)).limit_denominator(600)
                first = np.flatnonzero(np.abs(samples).max(axis=1)>.012*np.max(abs(samples)))[0]
                x = resample_poly(samples[max(0,first-int(.008*rate)):],ratio.numerator,ratio.denominator,axis=0)
                x = sosfilt(butter(2,[38,10500],btype="bandpass",fs=SR,output="sos"),x,axis=0)
                strikes[key] = x / np.std(x[:SR//3])
            else:
                x = samples.mean(axis=1)
                start = max(0, np.flatnonzero(abs(x) > .019*max(abs(x)))[0]-int(.006*rate))
                x = x[start:]
                step = rate / SR * 2**((key-source)/12)
                x = np.interp(np.arange(0,len(x)-1,step),np.arange(len(x)),x)
                x = sosfilt(butter(2,[55,7000],btype="bandpass",fs=SR,output="sos"), x)
                strikes[key] = x / np.std(x[:SR//3])
        dur = beats*beat
        x = strikes[key][:round((dur+1.45)*SR)]
        t = np.arange(len(x))/SR
        if ash:
            t = t[:,None]
        x = x * np.minimum(1,t*640)*np.exp(-np.maximum(0,t-dur)*5)*np.minimum(1,(t[-1]-t)*18)
        add(at+rng.uniform(-.012,.012),x,vel, np.clip((key-55)*.016,-.47,.48))

    def guitar(at, key, length, muted):
        # Two takes through separate nonlinear preamps and cabinet filters.
        for side in (-1,1):
            t = np.arange(round(length*beat*SR))/SR
            if ash:
                # Independent DI takes with a staggered pick sweep. Oversample
                # the nonlinear stage before returning to the 48 kHz cabinet.
                from scipy.signal import resample_poly
                x = np.zeros_like(t)
                for i,(shift,level) in enumerate([(0,1),(7,.77),(12,.38)]):
                    delay=int(SR*i*rng.uniform(.002,.005))
                    x[delay:] += string(key+shift,len(t)-delay,take(6)+i,False,side*3)*level
                x *= np.exp(-t*(16 if muted else 1.6))
                x = sosfilt(butter(1,310,btype="highpass",fs=SR,output="sos"),x)
                x = resample_poly(np.tanh(resample_poly(x,3,1)*3.2),1,3)[:len(t)]
                x = sosfilt(butter(3,[76,5200],btype="bandpass",fs=SR,output="sos"),x)
                x += .58*sosfilt(butter(2,[1100,2300],btype="bandpass",fs=SR,output="sos"),x)
                x *= np.minimum(1,t*1100)*np.minimum(1,(t[-1]-t)*90)
                add(at+side*.009+rng.uniform(-.004,.004),x,1.16,side*.91)
                continue
            hz = 440*2**((key-69)/12)*(1+.003*side)
            phase = TAU*hz*(t+.0016*(1-np.exp(-84*t)))
            x = np.zeros_like(t)
            for mult, vol in [(1,1),(1.498,.89),(2.002,.47)]:
                p = mult*phase+rng.uniform(-.19,.19)
                for harmonic in range(1,18):
                    weight = np.sin((.18+side*.023)*harmonic*np.pi)/harmonic
                    x += vol*weight*np.sin(p*harmonic*(1+.00004*harmonic**2))*np.exp(-harmonic*t*1.35)
            x += rng.normal(size=len(t))*(.41*np.exp(-120*t)+.009)
            x *= np.exp(-t*(17 if muted else 3))
            x = sosfilt(butter(1,540,btype='highpass',fs=SR,output='sos'),x)
            x = np.tanh(6*x+.045)-.045
            x = sosfilt(butter(1,220,btype='highpass',fs=SR,output='sos'),x)
            x = np.tanh(3.1*x)
            x = sosfilt(butter(4,[85,4450+side*210],btype='bandpass',fs=SR,output='sos'),x)
            x += .9*sosfilt(butter(2,[1500,2850],btype='bandpass',fs=SR,output='sos'),x)
            x *= np.minimum(1,t*900)*np.minimum(1,(t[-1]-t)*140)
            add(at+side*.008,x,.79,side*.88)

    for bar, chord in enumerate(ASH_FORM if ash else form):
        c = (ASH if ash else chords)[int(chord)]
        b = bar*4
        root = c[0]
        j = bar%8
        section = bar//16
        contour = np.interp(bar,[0,6,8,13,15,16,22,24,30,31,32,38,41,43,46,47],
                            [.72,.91,.74,.96,.69,.94,1.08,.84,1.14,.78,1.09,1.26,1.32,1.05,.81,.67])
        accent = (bar*5+bar//8)%8
        if ash and bar==47 and layer<6:
            # Resolve all five versions onto D, then leave the decay exposed.
            if layer==0:
                piano(b,62,3.2,.71)
            elif layer==1:
                note(b,38,2.8,"pad",.7)
            elif layer==2:
                piano(b,38,3.1,.6)
                piano(b+.09,57,2.9,.4)
            elif layer==3:
                note(b,50,2.8,"pluck",.86)
                drum(b,"kick",.88)
            elif layer==4:
                kit(b,88,1.1,0)
                note(b,38,2.6,"bass",1.1)
            else:
                guitar(b,38,3.1,False)
                drum(b,"kick",2.3)
                kit(b,0,.63,-.42)
            continue
        if ash and layer == 0:
            # A question, an empty bar, then the echo in a different register.
            motif = [[(0,5),(1.75,4),(2.5,3)],[],[(1,2),(2.5,3)],[(0,4)],
                     [(0,5),(1,4),(2.75,2)],[(1.5,3)],[(0,4),(1.5,3)],[]]
            if section and bar < 44:
                piano(b+.5*(1+accent%6),c[2+accent%3]+(12 if section==2 else 0),1.64,.37)
            if section==2 and bar<43:
                piano(b+.08,c[2],3.3,.46)
            for off, k in motif[j]:
                shift = 12 if bar//8 in (1,4) and j in (2,3,6) else 0
                piano(b+off,c[k]+shift,3.6,.51 if off else .66)
            if j in (1,3,5,7):
                piano(b+.04,root+12,3.85,.36)
            if j == 7 and bar//8%2:
                piano(b+3.5,64,1,.29)
        elif ash and layer == 1:
            # Low bowed fifths with a slowly drifting upper partial.
            note(b,root,3.92,"pad",.63,-.21)
            if section and bar<44:
                note(b+.25*accent,c[2],1.8+accent*.23,"pad",.17,.58)
            if section==2 and bar<43:
                note(b+2,c[4],1.9,"pluck",.31,-.47)
            if j not in (3,7):
                note(b+.14,root+7,3.65,"pad",.31,.33)
            if j in (0,4,6):
                note(b+.25,c[3]+12,2.9,"pad",.092,.49)
                note(b+2.5,c[2]+12,1.4,"pluck",.22,-.61)
        elif ash and layer == 2:
            piano(b,root,3.8,.62)
            if section and bar<44:
                piano(b+1.75+accent*.25,c[4],1.6,.35)
            for i,k in enumerate([root+7,root+12,c[2],c[3],c[2]]):
                if (i==accent%5 and not section) or (bar>=44 and i>2):
                    continue
                if j==7 and i>1:
                    break
                piano(b+.5+i*.62,k,2.6,.34+.045*(i%3))
            if j in (1,3,5):
                piano(b+2,c[4],2.45,.43)
        elif ash and layer == 3:
            for i,k in enumerate([1,2,3,2,1,2,4,3]):
                if (not section and i==accent) or (bar>=44 and i%2):
                    continue
                if section==2 and bar<43 and i in (accent,4):
                    note(b+.5*i,c[k]+12,.89,"pluck",.25,.4)
                if i==7 and j%2:
                    continue
                note(b+.5*i,c[k],1.45,"pluck",.54 if i%3==0 else .32,(-1)**i*.54)
                drum(b+.5*i,"hat",.052)
            for off in (0,1.5,2.75):
                note(b+off,root,1.12,"bass",.72)
                drum(b+off,"kick",.84)
            kit(b+2.02,154,.59,-.13,True)
        elif ash and layer == 4:
            for k in sorted({0,3,6,8,11,14,15,accent*2}):
                if (not section and k>11) or (bar>=44 and k>8):
                    continue
                if section==2 and bar<43 and k%2==0:
                    kit(b+k*.25,128,.64,-.4)
                note(b+k*.25,root+12+(1 if k==15 else 0),.24,"bass",.87)
                if k in (0,6,11):
                    kit(b+k*.25,95,.94,.16)
            note(b,root+19,3.9,"pad",.38,-.49)
            note(b+.43,root+20,3.42,"pad",.25,.49)
        elif ash and layer == 5:
            # Drop D pedal against shifting chords, gallops then a half-time break.
            pattern = [[0,1,2,4,6,7,8,10,11,12,14,15],[0,2,3,4,6,8,9,10,12,15],
                       [0,1,2,4,5,6,8,11,12,13,14],[0,3,6,8,11,14]][j%4]
            pattern = sorted(set(pattern+[accent*2+1]))
            if not section:
                pattern=[k for k in pattern if k%2==0 or k==accent*2+1]
            if section==2 and bar<43:
                pattern=sorted(set(pattern+[1,5,9,13]))
                for k in (3,7,11,15):
                    drum(b+.25*k,"kick",1.47)
            if j==7 or bar>=44:
                pattern=[0,3,6,8,12]
            for i,k in enumerate(pattern):
                span=((pattern+[16])[i+1]-k)*.25
                key=(root if root>=36 else root+12) if k in (0,8) else 38
                if k in (6,14):
                    key += (1,3,6,1)[j%4]
                muted=k not in (0,6,8,14)
                guitar(b+k*.25+.012,key,span*(.75 if muted else .99),muted)
                note(b+k*.25+.012,key-12,span*.94,"bass",1.08)
                drum(b+k*.25+.012,"kick",2.35)
            for k in range(8):
                kit(b+.5*k+.013,0,.48 if k==0 else .19,.37)
            for off in ([2] if j==7 or bar>=44 or (not section and j%2) else [.5,1.5,2.5,3.5]):
                kit(b+off+.019,184,1.78,-.11,True)
            if j in (3,7):
                for k in range(6):
                    kit(b+3.125+k*.145,186-19*k,1.17,-.58+.22*k,k<2)
        elif layer == 0:
            # The upper piano voice carries the same four-note question between scenes.
            phrase = [[(0,3),(1.5,5),(2.5,4)],[(.5,3),(2,2)],[(0,2),(1,3),(1.5,4),(3,3)],
                      [(.5,2)],[(0,5),(1.5,4),(2,3)],[(0,4),(2,2),(3.5,3)],
                      [(0,4),(1,3),(2.5,2)],[(0,1),(1,2)]][j]
            for k,(offset,index) in enumerate(phrase):
                high = 12 if bar//8 in (2,4) and j in (2,4,5) else 0
                piano(b+offset,c[index]+high,2.25 if k else 3,.72 if k==0 else .56)
            if j in (0,3,5,7):
                piano(b+.03,root+12,3.7,.39)
        elif layer == 1:
            for i in (1,2,3):
                note(b+.05*i,c[i],3.83,"pad",.34,(i-2)*.52)
            note(b,root,3.8,"pad",.53)
            if j in (1,4,6):
                note(b+2.5,c[4]+12,1,"pluck",.19,-.42)
        elif layer == 2:
            piano(b,root,3.7,.62)
            for i,k in enumerate([root+7,root+12,c[1],c[2],c[1],root+12]):
                if j==7 and i>=3:
                    break
                piano(b+.5+i*.5,k,2.15,.34+.085*(i%3))
            if j%2==0:
                piano(b+2,c[3],1.85,.32)
        elif layer == 3:
            for i in range(8):
                note(b+.5*i,c[[1,2,3,4,2,3,4,3][i]],.8,"pluck",.43,(-1)**i*.58)
                drum(b+.5*i,"hat",.10 if i%2 else .055)
            for off in [0,1.5,2,3.5]:
                note(b+off,root if off in (0,2) else root+7,.62,"bass",.8)
            for off in (0,1.5,2):
                drum(b+off,"kick",1)
            for off in (1,3):
                kit(b+off+.02,163,.46,-.13,True)
        elif layer == 4:
            for i in range(8):
                note(b+i*.5,root+(12 if i%3 else 19),.21,"bass",.48 if i%2 else .84)
            for off in (0,.34,2,2.34):
                drum(b+off,"kick",.97 if off%2==0 else .53)
            note(b,root+19,3.9,"pad",.53,-.37)
            note(b+.25,root+20,3.6,"pad",.18,.43)
        elif layer == 5:
            # Half-time clock, double-time rhythm section.
            key = root if root >= 38 else root+12
            pattern = [[0,3,4,6,8,9,12,14],[0,2,4,5,8,11,12,14,15],
                       [0,1,3,6,8,10,11,14],[0,4,6,7,8,10,12]][j%4]
            for i,k in enumerate(pattern):
                span = ((pattern[i+1] if i+1<len(pattern) else 16)-k)*.25
                delta = (7 if j%2 else 3) if k==14 else (5 if k==11 else 0)
                muted = k not in (0,8,14)
                guitar(b+.25*k+.035,key+delta,span*(.69 if muted else .99),muted)
                note(b+.25*k+.035,key-12+delta,span*.73,"bass",.87)
            for k in range(16):
                if k in pattern or (j%2 and k in (1,3,9,13)):
                    drum(b+.25*k+.04,"kick",1.8)
                if k%2 == 0:
                    kit(b+.25*k+.04,0,.31 if k%4==0 else .13,.34)
            for off in (.5,1.5,2.5,3.5):
                kit(b+off+.048,191,1.55,-.16,True)
            if j%4==3:
                for k in range(4):
                    kit(b+3.25+k*.18,175-24*k,1.15,-.4+.26*k)
        else:
            for pulse in range(4):
                for k,(off,hz) in enumerate([(.05,192),(.17,192),(.3,192),(.45,163),(.63,139),(.82,92)]):
                    kit(b+pulse+off,hz,[.8,.47,.74,.95,1,1.13][k],-.45+.18*k,k<3)
    # Circular convolution folds the final room tail back into the first beat.
    for ch in range(2):
        t = np.arange(SR*2)/SR
        ir = rng.normal(size=len(t))*np.exp(-t*(2.28 if ash and layer<3 else 4.2))*(t>.029)
        ir = sosfilt(butter(2, [310,4200], 'bandpass', fs=SR,output='sos'),ir)
        ir /= np.linalg.norm(ir)
        wet = fftconvolve(y[:,ch], ir)
        wet[:len(ir)-1] += wet[size:]
        y[:,ch] += wet[:size]*((.48 if ash else .32) if layer < 3 else .12)
    y *= 10**([-33,-37,-35,-32,-33,-30,-32][layer]/20) / np.sqrt(np.mean(y*y))
    # Preserve soft piano dynamics while leaving room for the 2x world mix.
    if ash:
        ceiling = [.164,.102,.137,.158,.138,.23,.18][layer]
        y = ceiling*np.tanh(y/ceiling)
    elif layer == 0:
        y = np.sign(y) * (np.minimum(abs(y), .156) + .043*np.tanh(np.maximum(abs(y)-.156, 0)/.043))
    assert np.max(abs(y)) < .86
    path = OUT / (("ash" if ash else "base") + "_" +
                  ["bed","daily","home","road","tension","fury","fill"][layer]+".ogg")
    options = {"compression_level":.26} if ash else {}
    with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", **options) as out:
        for i in range(0, size, 4096):
            out.write(y[i:i+4096])
    print(path.name, size, round(float(np.max(abs(y))),3), flush=True)


if __name__ == "__main__":
    import sys
    OUT.mkdir(parents=True, exist_ok=True)
    for track in range(7):
        render(track, ash="--ash" in sys.argv)
