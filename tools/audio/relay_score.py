"""Original circular score. Render with NumPy and ffmpeg, no external samples."""
from pathlib import Path
import subprocess
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/runtime/music"
WAV = ROOT / "assets/source/music"
SR = 44100
TAU = 2 * np.pi

# Two bars per harmony. The same falling semitone answers the radio motif.
VOICES = {
    'menu': [(38, 45, 53), (38, 46, 52), (34, 41, 50), (33, 40, 48),
             (38, 45, 53), (31, 43, 50), (34, 41, 53), (33, 40, 49)],
    'base': [(38, 45, 53), (38, 43, 52), (34, 41, 50), (36, 43, 48),
             (38, 45, 53), (38, 46, 55), (31, 43, 50), (33, 40, 52),
             (34, 41, 50), (31, 38, 46), (33, 40, 50), (33, 40, 49)],
    'field': [(38, 45, 50), (38, 46, 51), (38, 43, 50), (32, 44, 50),
              (31, 43, 50), (34, 41, 51), (33, 40, 50), (33, 40, 46)],
    'battle': [(38, 45, 50), (38, 45, 51), (38, 46, 53), (36, 43, 51),
               (38, 45, 50), (39, 46, 51), (38, 45, 53), (33, 40, 46),
               (38, 45, 50), (38, 46, 51), (31, 43, 50), (33, 40, 52),
               (34, 41, 50), (31, 43, 51), (33, 40, 50), (33, 40, 49)]
}
CALLS = {
    'menu': [(0, 57), (1.5, 58), (2, 57), (4, 52), (7.5, 50), (12, 45),
             (17, 53), (20, 52), (22.5, 48), (27, 49), (32, 57), (33.5, 58),
             (34, 57), (36, 64), (39.5, 62), (44, 58), (45, 57), (48, 53),
             (53.5, 50), (56, 52), (59, 49), (62.5, 45)],
    'base': [(0, 50), (3, 57), (7, 58), (8, 57), (11.5, 52), (14, 50), (18, 53),
             (21.5, 50), (24, 48), (26.5, 43), (31.5, 45), (36, 50), (40, 53),
             (43, 55), (44.5, 53), (47.5, 50), (52, 46), (58, 45), (61.5, 52),
             (64, 57), (65.5, 58), (66, 57), (68, 53), (71.5, 50), (76, 46),
             (81, 52), (84, 50), (88, 49), (90.5, 45)],
    'field': [(3, 57), (4.5, 58), (5, 57), (11, 51), (19.5, 50), (27, 44),
              (33, 43), (39, 50), (42, 51), (44.5, 50), (53, 45), (60, 46)],
    'battle': [(0, 50), (6, 51), (7, 50), (15.5, 45), (24, 48), (28, 44),
               (32, 57), (33.5, 58), (34, 57), (40, 51), (44, 46), (48, 50),
               (52, 53), (56, 52), (59, 46), (71, 50), (75, 51), (80, 55),
               (84, 51), (88, 52), (90.5, 50), (96, 57), (97.5, 58), (98, 57),
               (100, 53), (104, 50), (107, 51), (112, 52), (117, 50), (120, 49)]
}


def render(name, bpm):
    rng = np.random.default_rng(4491 + bpm)
    beat = 60 / bpm
    length = round(SR * len(VOICES[name]) * 8 * beat)
    mix = np.zeros((length, 2), np.float32)

    def add(start, signal, pan=.5):
        i = round(start * beat * SR) % length
        gain = np.sqrt([1 - pan, pan]).astype(np.float32)
        stereo = signal[:, None] * gain
        first = min(len(signal), length - i)
        mix[i:i + first] += stereo[:first]
        if first < len(signal):
            mix[:len(signal) - first] += stereo[first:]

    def time(seconds):
        return np.arange(round(SR * seconds)) / SR

    def breath(t, low, high):
        # A band of noise following the bow and the resonances of the bare string.
        f = np.fft.rfftfreq(len(t), 1 / SR)
        noise = np.fft.rfft(rng.normal(size=len(t)))
        band = np.minimum(1, f / low) ** 2 / (1 + (f / high) ** 4)
        hiss = np.fft.irfft(noise * band, n=len(t))
        return hiss / hiss.std()

    def bowed(note, at, volume, pan, duration=11):
        t = time(duration * beat)
        u = t / beat
        hz = 440 * 2 ** ((note - 69) / 12)
        angle = TAU * hz * t + .63 * np.sin(t * 2.36 + note)
        signal = np.zeros_like(t)
        for k, amp in enumerate([1, .44, .31, .17, .12, .096, .06, .032], 1):
            phase = rng.uniform(-np.pi, np.pi)
            signal += amp * (np.sin(k * angle + phase) +
                             .54 * np.sin(k * 1.0034 * angle - phase))
        signal += .14 * breath(t, hz, hz * 5)
        env = np.sin(np.pi * np.minimum(1, u / duration)) ** 1.4
        add(at, signal * env * volume, pan)

    def wire(note, at, volume, pan, muted=False):
        t = time(1.3 if muted else 5.4)
        p = TAU * 440 * 2 ** ((note - 69) / 12) * t
        decay = 5.9 if muted else 1.04
        signal = np.zeros_like(t)
        for k, amp in [(1, 1), (1.004, .48), (2.007, .43), (3.021, .26),
                       (4.045, .19), (5.083, .09), (7.16, .048), (9.3, .043)]:
            signal += np.cos(k * p) * amp * np.exp(-t * decay * (.76 + .23 * k))
        signal += .22 * np.diff(rng.normal(size=len(t)), prepend=0) * np.exp(-95*t)
        env = (1 - np.exp(-t * 220)) * np.minimum(1, (t[-1] - t) * 6)
        add(at, signal * env * volume, pan)

    def steel(at, vol, pan):
        t = time(2.87)
        sig = .45 * breath(t, 200, 2400) * np.exp(-48 * t)
        for freq in [153, 215, 387, 559, 866, 1285, 2100]:
            sig += (153 / freq) ** .67 * np.sin(TAU * freq * t) * np.exp(-t*(2+freq/126))
        add(at, sig * (1 - np.exp(-340 * t)) * vol, pan)
        add(at + .272, sig * vol * .17, 1 - pan)

    def drum(at, vol, high=False):
        t = time(1.16)
        p = TAU * ((88 if high else 52) * t + 2.65 * (1 - np.exp(-22*t)))
        signal = np.sin(p) + .32 * np.sin(p * 1.51) + .18 * np.sin(p * 2.07)
        signal += .33 * breath(t, 80, 880) * np.exp(-t * 15)
        env = (1 - np.exp(-240*t)) * np.exp(-t*(8.1 if high else 5.4))
        add(at, signal * vol * env, .39 if high else .5)

    field = name == 'field'
    fight = name == 'battle'
    for j, (bass, fifth, high) in enumerate(VOICES[name]):
        at = j * 8
        # Overlapping swells wrap at the splice as well as between phrases.
        bowed(bass, at - 2.4, .091, .51, 13)
        bowed(fifth, at - .8, .047, .24)
        bowed(high, at + .85, .038, .79)
        if j % 4 == 3 or (fight and j >= 10):
            bowed(high + 12, at + .45, .019, .61, 7)
        if j % 2 == 1:
            t = time(beat * 10)
            air = breath(t, 320, 1250) * np.sin(np.pi*t/t[-1])**3
            add(at - 2, air * (.016 if field else .007), .2 if j % 4 == 1 else .8)
        if name == 'menu':
            if j in (0, 4, 6):
                drum(at, .153)
                steel(at + .05, .032, .24)
        elif name == 'base':
            drum(at, .128)
            if j not in (2, 7, 11):
                drum(at + 4.5, .066, True)
                wire(fifth, at + 5.5, .044, .65, True)
            if j % 3 != 1:
                steel(at + 3, .029, .29)
                steel(at + 3.5, .013, .72)
        elif fight:
            # An uneven low ostinato leaves room above it for game transients.
            thin = j in (7, 8, 15)
            for k in ([0, 1.5, 3] if thin else [0, 1.5, 3, 4, 5.5, 6.5, 7]):
                wire(bass if k not in (3, 6.5) else fifth, at + k, .104, .45, True)
            for k in ([0, 3] if thin else [0, 1.5, 4, 5.5]):
                drum(at + k, .245 if k % 4 == 0 else .127)
            if not thin:
                steel(at + (3 if j % 2 else 6), .067, .64)
                drum(at + 3, .138, True)
                if j in (3, 6, 11, 14):
                    for k in [6.5, 7, 7.5, 7.75]:
                        drum(at + k, rng.uniform(.07, .149), True)
            if 4 <= j < 7 or 10 <= j <= 14:
                for k in range(8):
                    wire(fifth + (12 if k % 4 == 3 else 0), at + k + .5, .033, .77, True)
        elif j in (1, 5):
            steel(at + .71, .023, .15)
    for at, note in CALLS[name]:
        volume = {'menu': .118, 'base': .093, 'field': .054, 'battle': .085}[name]
        wire(note, at, volume * rng.uniform(.76, 1.05), .52)
        if at in (0, 32, 64, 96) and not field:
            wire(note + 12, at + .034, volume * .22, .32)

    # Early reflections and a diffuse tail, circular so the last bar feeds the first.
    dry = mix.copy()
    for delay, gain in [(.042, .17), (.071, .13), (.11, .1), (.175, .085),
                        (.29, .076), (.45, .061), (.8, .038), (1.27, .022)]:
        mix += np.roll(dry[:, ::-1], round(SR * delay), axis=0) * gain
    mix = np.tanh(mix * 2.65)
    mix *= .68 / np.max(np.abs(mix))
    WAV.mkdir(exist_ok=True,parents=True)
    OUT.mkdir(exist_ok=True,parents=True)
    path=WAV/(name+'.wav')
    with wave.open(str(path),'wb') as f:
        f.setparams((2,2,SR,0,'NONE','not compressed'))
        f.writeframes((mix*32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(path),'-c:a','libvorbis','-q:a','4',
                    '-metadata','title=Fortress / '+name,str(OUT/(name+'.ogg'))],check=True)


def switch():
    """A short, damped two-part relay contact, entirely synthesized."""
    t=np.arange(round(SR*.105))/SR
    rng=np.random.default_rng(130)
    signal=np.zeros_like(t)
    for offset,gain,hz in [(0,.18,406),(.027,.082,244)]:
        a=t-offset
        noise=np.convolve(rng.standard_normal(t.size),np.ones(7)/7,mode='same')
        ring=np.sin(2*np.pi*hz*a)+.38*np.sin(2*np.pi*hz*2.31*a)
        signal+=gain*(a>=0)*(noise*np.exp(-480*a)+ring*.42*np.exp(-132*a))
    with wave.open(str(OUT/'switch.wav'),'wb') as f:
        f.setparams((1,2,SR,0,'NONE','not compressed'))
        f.writeframes((signal*32767).astype('<i2').tobytes())


if __name__=='__main__':
    for args in [('menu', 69), ('base', 85), ('field', 59), ('battle', 124)]:
        render(*args)
    switch()
