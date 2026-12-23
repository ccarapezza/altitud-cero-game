"""Sonido sintético del cisterna, el acople y la separación. python3 tools/audio_rev.py"""
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io import wavfile

OUT=Path(__file__).resolve().parents[1]/'assets/audio'
SR=44100
rng=np.random.default_rng(13070)


def band(n,lo,hi):
    v=sosfilt(butter(3,[lo,hi],fs=SR,output='sos',btype='band'),rng.standard_normal(n))
    return v/np.std(v)


def save(name,wave):
    out=np.tanh(wave)*.88
    wavfile.write(OUT/(name+'.wav'),SR,np.int16(out*32767))


def engine():
    # Batido de las cuatro hélices. Frecuencias periódicas en un bucle de seis segundos.
    t=np.arange(6*SR)/SR
    a=2*np.pi*t
    wave=0
    for i in range(4):
        turn=a*(17.17+(i-2)/24)+i*2.21+.012*np.sin(a*.5+i)
        for k,amp in [(1,.058),(4,.135),(8,.082),(12,.041),(16,.016),(24,.012)]:
            wave+=amp*np.sin(k*turn)
    wind=.064*band(len(t),80,680)+.013*band(len(t),1200,4200)
    wave+=wind*(.8+.15*np.cos(70*a))+.014*np.sin(957*a)
    out=np.repeat(wave[:,None],2,axis=1)
    out[:,1]=np.roll(wave,8)
    fade=np.linspace(0,1,4096)[:,None]
    out[:4096]=out[:4096]*fade+out[-4096:]*(1-fade)
    save('helices',out[:-4096])


def latch(release):
    t=np.arange(SR)/SR
    wave=band(len(t),520,3800)*(.19 if release else .09)*(1-np.exp(-t*18))*np.exp(-4.8*t)
    for delay,amp,f in [(.01,.8,535),(.064,.4,360),(.159,.25,830)]:
        z=np.maximum(t-delay,0.)
        clang=np.sin(2*np.pi*f*z)+.46*np.sin(2*np.pi*2.36*f*z)
        wave+=amp*(t>delay)*(.37*clang*np.exp(-24*z)+(.4*band(len(t),140,2000)+
                   .85*np.sin(2*np.pi*102*z))*np.exp(-64*z))
    save('desacople' if release else 'acople',wave)


if __name__=='__main__':
    engine()
    latch(False)
    latch(True)
