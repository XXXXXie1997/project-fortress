"""Render short, original action sounds. Requires numpy; uses no recording or sample library."""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets/runtime/relay/foley"
TAU = 2 * np.pi


class Sound:
    def __init__(self, duration, seed):
        self.rng = np.random.default_rng(seed)
        self.t = np.arange(round(duration * RATE)) / RATE
        self.mix = np.zeros_like(self.t)
        self.hz = np.fft.rfftfreq(len(self.t), 1 / RATE)

    def band(self, lo, hi):
        # A circular noise buffer also gives an exactly periodic bed for charging.
        f = self.hz
        filt = (1 - np.exp(-(f / lo) ** 4)) / (1 + (f / hi) ** 6)
        spectrum = np.fft.rfft(self.rng.standard_normal(len(self.t)))
        noise = np.fft.irfft(spectrum * filt, len(self.t))
        return noise / max(.000001, noise.std())

    def envelope(self, start, decay, rise):
        t = np.maximum(self.t - start, 0)
        return -np.expm1(-t / rise) * np.exp(-t / decay)

    def grit(self, start, low, high, gain, decay, rise=.0007):
        self.mix += self.band(low, high) * gain * self.envelope(start, decay, rise)

    def ring(self, start, frequency, gain, decay, rise=.0006, detune=0):
        t = np.maximum(self.t - start, 0)
        phase = frequency * t + detune * .013 * (1 - np.exp(-t / .013))
        self.mix += np.sin(TAU * phase) * gain * self.envelope(start, decay, rise)

    def spring(self, start, base, gain, decay):
        for i, partial in enumerate((1, 1.52, 2.76, 3.41, 4.13)):
            self.ring(start + i * .0006, base * partial, gain / (i + 1), decay / (i + 1)**.35)

    def write(self, name, level, drive=1.0, loop=False):
        dry = np.tanh(drive * self.mix)
        if not loop:
            dry *= np.clip((self.t[-1] - self.t) / .028, 0, 1)
        signal = dry * level / max(.00001, np.max(np.abs(dry)))
        with wave.open(str(OUT / (name + ".wav")), "wb") as target:
            target.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            target.writeframes(np.rint(signal * 32767).astype("<i2").tobytes())
        print(name, len(signal), round(20 * np.log10(np.sqrt(np.mean(signal**2))), 2),
              round(20 * np.log10(level), 2))


def discharge(name, weight, pitch, density, peak):
    # Short arc, low pressure impulse, ceramic overtones, concrete reflections.
    for i in range(3):
        s = Sound(.31 * weight, 6901 + i + int(pitch))
        k = pitch * (1 + (i - 1) * .027)
        s.grit(.000, 1450, 7900, .62, .006 * weight, .00012)
        s.grit(.001, 420, 2620 + i*305, .36+i*.032, .023 * weight, .00024)
        s.grit(.002, 110, 880, .34, .042 * weight)
        s.ring(.002, k, .85, .034 * weight, .0009, 138)
        s.ring(.002, k * .68, .48, .051 * weight, .004, 16)
        s.spring(.004, 688 * density, .21, .026 * weight)
        s.grit(.019, 3100, 9150, .067, .043 * weight)
        s.grit(.048, 810, 2600, .18, .0068)
        s.spring(.048, 1140 * density, .106, .019)
        for delay, vol in ((.021,.21),(.037,.105),(.069,.073),(.094,.04)):
            n = int(RATE * (delay + s.rng.uniform(-.001,.001)))
            s.mix[n:] += s.mix[:-n] * vol
        s.grit(.048, 120, 1400, .089, .058 * weight, .013)
        s.write(name + "_" + str(i), peak * (.97, 1., .925)[i], 1.26)


def contacts():
    for i in range(3):
        s = Sound(.21, 751 + i)
        pitch = s.rng.uniform(85, 124)
        s.ring(.001, pitch, .54, .036, .002, 105)
        s.grit(0, 152, 1200, .63, .023)
        s.grit(.005, 2400, 5750, .31, .011)
        s.grit(.018, 440, 2790, .23, .028)
        s.grit(.042 + .006*i, 725, 4160, .16, .012)
        s.spring(.012, 1450 + 89*i, .27, .034)
        s.grit(.021, 2800, 7200, .24, .012)
        s.write("hit_enemy_" + str(i), .475, 1.25)

        s = Sound(.19, 8831+i)
        s.grit(0, 70, 450, .56, .024, .003)
        s.grit(.004, 850, 3180, .22, .021)
        s.grit(.044, 184, 1000, .24, .034, .002)
        for _ in range(6):
            s.grit(s.rng.uniform(.013,.095), 1650, 5100, .13, .006)
        s.write("footstep_" + str(i), .152)

    s = Sound(.36, 550)
    s.ring(.002, 65, .84, .061, .006, 131)
    s.grit(0, 100, 1800, .71, .029)
    s.grit(.024, 180, 670, .42, .062)
    s.grit(.043, 1300, 3400, .21, .033)
    s.write("hit_health", .59, 1.58)
    s = Sound(.37, 667)
    s.spring(0, 836, .36, .073)
    s.spring(.003, 1552, .24, .065)
    s.grit(0, 200, 5350, .54, .023)
    s.ring(.006, 158, .87, .041, .001, 99)
    s.grit(.03, 250, 1870, .25, .047)
    s.write("hit_armor", .46, 1.34)
    s = Sound(.29, 605)
    s.grit(0, 185, 727, .31, .041)
    s.ring(.002, 97, .8, .055, .004, 76)
    s.grit(.009, 330, 1860, .51, .028)
    s.grit(.023, 1550, 6810, .28, .023)
    s.grit(.047, 833, 2550, .31, .018)
    s.spring(.01, 421, .2, .027)
    s.write("melee_hit", .56)
    for index, name in enumerate(("melee_swing","dodge")):
        s = Sound(.34, 556+index)
        s.grit(0, 105, 650, .74, .048, .062)
        s.grit(.012, 1190, 4150, .21, .052, .045)
        s.grit(.023, 433, 1480, .39, .033, .031)
        if index:
            s.grit(.11, 103, 889, .273, .036)
            s.grit(.15, 1180, 3530, .105, .031)
        else:
            s.ring(.023, 315, .09, .065, .027, 145)
        s.write(name, .27)
    s = Sound(.97, 349)
    s.grit(0, 620, 5000, .72, .026, .00027)
    s.ring(.003, 52, .84, .156, .002, 117)
    s.grit(.002, 45, 411, .72, .17)
    s.grit(.017, 245, 1710, .24, .156)
    for _ in range(13):
        s.grit(s.rng.uniform(.08,.66), 890, 4700, s.rng.uniform(.04,.14), .016)
    s.write("explosion", .68, 1.7)


def utilities():
    for name, pattern in (("weapon_switch",(0,.055,.134)),("charge_in",(0,.048)),
                          ("charge_out",(0,.082))):
        s = Sound(.29, 777 + len(name))
        for j, t in enumerate(pattern):
            s.grit(t, 335, 2180, .55, .018)
            s.grit(t, 1840, 6560, .25, .012)
            s.spring(t, 580+j*329, .27, .023)
        if name != "weapon_switch":
            base = 368 if name == "charge_in" else 246
            s.spring(.067, base, .28, .075)
            s.spring(.114, base*1.5 if name=="charge_in" else base*.75, .24, .055)
        s.write(name, .31)
    s = Sound(2., 7331)
    env = .68+.2*np.sin(TAU*2*s.t)+.12*np.sin(TAU*5*s.t)
    for f, level in [(73,.68),(147,.26),(294,.24),(735,.08)]:
        s.mix += level*np.sin(TAU*f*s.t)*env
    s.mix += (.17*s.band(140,850)+.056*s.band(1350,3940))*env
    s.write("charge_loop", .31, loop=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    discharge("shot_rifle", 1., 108., 1., .425)
    discharge("shot_smg", .79, 143., 1.38, .37)
    discharge("shot_heavy", 1.58, 83., .71, .54)
    contacts()
    utilities()
