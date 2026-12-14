"""Render the original four variations of the relay theme. Requires NumPy and ffmpeg."""
import subprocess
from pathlib import Path
import wave

import numpy as np

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/runtime/music'
WAV=ROOT/'assets/source/music'
SR=44100
SCALE=2**(1/12)
NOTES=[(38,45,53,57,60,64),(34,41,53,57,62,65),(41,48,55,57,60,65),(36,43,52,55,60,62),
       (38,45,53,57,60,64),(31,38,50,53,57,62),(34,41,53,57,60,65),(33,40,52,55,59,64)]
THEME=[[69,72,76,74,69],[65,69,72,69,62],[69,72,79,76,72],[67,72,74,72,64],
       [69,76,77,76,74],[65,69,74,69,67],[65,72,76,74,69],[64,67,71,69,64]]


def render(name,bpm,shift,pace):
    rng=np.random.default_rng(4491+pace)
    beat=60/bpm
    length=round(SR*64*beat)
    mix=np.zeros((length,2),np.float32)

    def add(start, signal, pan=.5):
        i=round(start*beat*SR)%length
        g=np.array([np.sqrt(1-pan),np.sqrt(pan)],np.float32)
        wave=signal[:,None]*g
        first=min(len(signal),length-i)
        mix[i:i+first]+=wave[:first]
        if first<len(signal):mix[:len(signal)-first]+=wave[first:]

    def instrument(n,at,kind,vol,pan=.5):
        duration={'pad':6.65,'keys':3.2,'bass':2.15,'bell':4.2,'pluck':1.1}[kind]
        t=np.arange(round(SR*duration*beat),dtype=np.float32)/SR
        u=t/beat
        phase=2*np.pi*440*SCALE**(n+shift-69)*t
        attack={'pad':.65,'bass':.034,'keys':.012,'bell':.011,'pluck':.006}[kind]
        if kind=='pad':
            mod=.4*np.sin(t*2.8+pan*3.)
            sig=(.47*np.sin(phase+mod)+.42*np.sin(phase*1.004-mod)+.19*np.sin(phase*1.995)+.04*np.sin(phase*3.01))
            sig*=np.clip((duration-u)/2.6,0,1)**1.5
        elif kind=='bass':
            sig=np.tanh(np.sin(phase)+.18*np.sin(phase*2)+.05*np.sin(phase*3))*np.exp(-u*.98)
        else:
            bright={'keys':.36,'bell':.6,'pluck':.85}[kind]
            sig=np.sin(phase+bright*np.exp(-u*6)*np.sin(phase*2.004))
            sig+=.23*np.sin(phase*2.001)*np.exp(-u*2.)
            sig+=.11*np.sin(phase*3.009)*np.exp(-u*3.)
            if kind=='bell':sig+=.22*np.sin(phase*4.13)*np.exp(-u*2.)
            sig*=np.exp(-u*(4. if kind=='pluck' else 1.43))
        env=(1-np.exp(-t/attack))*np.minimum(1,(duration-u)*7.)
        add(at,sig*env*vol,pan)

    def drum(at,kind,amp):
        t=np.arange(int(.49*SR))/SR
        n=rng.normal(size=len(t))
        if kind=='kick':
            a=np.sin(2*np.pi*(51*t+2.2*(1-np.exp(-28*t))))*np.exp(-t*11)
        elif kind=='rim':
            a=(np.sin(2*np.pi*176*t)*.6+np.convolve(n,np.ones(4)/4,mode='same'))*np.exp(-t*20)
        else:
            a=np.diff(n,prepend=0)*np.exp(-t*52)
        add(at,a*amp*(1-np.exp(-t*1300)),.5 if kind=='kick' else .62)

    for bar in range(16):
        j=bar%8
        chord=NOTES[j]
        at=bar*4
        for i,n in enumerate(chord[2:]):
            instrument(n,at+i*.031,'pad',.060 if pace<3 else .044,[.16,.76,.34,.9][i])
        for k in [0.,2.5]:
            instrument(chord[0] if not k else chord[1],at+k,'bass',.125 if not k else .058)
        if pace!=0 or bar%2==0:
            for step,idx in enumerate([1,3,4,5,2,3,5,4]):
                if pace<2 and (step%2==1 or step==4):continue
                instrument(chord[idx],at+.5*step+.012*(step%2),'pluck' if pace==3 else 'keys',
                           rng.uniform(.033,.058),.25+.29*(step%2))
        for i,when in enumerate([0,1.45,2.,2.75,3.5]):
            if (pace==0 and i not in [0,3]) or (bar<8 and i in [1,4]):continue
            if pace==3 and i%2:continue
            n=THEME[j][i]-(12 if pace in [0,3] else 0)
            instrument(n,at+when,'keys',.123 if i==0 else .082,.54)
            if i==0 and bar%2==0:instrument(n+12,at+when+.025,'bell',.027,.71)
        if pace>=2:
            for k in ([0,2.5] if pace==2 else [0,.75,2.,2.5,3.5]):
                drum(at+k,'kick',.154 if pace==2 else .235)
            drum(at+3 if pace==2 else at+1,'rim',.079)
            if pace==3:drum(at+3,'rim',.103)
            for k in range(4):drum(at+k+.5,'hat',.012)
    if pace<3:
        dry=mix.copy()
        for delay,gain in [(.375,.15),(.75,.09),(1.5,.056)]:
            mix+=np.roll(dry[:,::-1],round(SR*beat*delay),axis=0)*gain
    for dt,g in [(.033,.14),(.053,.15),(.083,.115),(.135,.09),(.211,.07)]:
        mix+=np.roll(mix[:,::-1],round(SR*dt),axis=0)*g
    mix=np.tanh(mix*1.6)
    mix*=.68/np.max(np.abs(mix))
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
    for args in [('menu',78,0,1),('base',88,2,2),('field',73,-2,0),('battle',132,0,3)]:
        render(*args)
    switch()
