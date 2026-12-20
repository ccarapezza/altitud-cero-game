"""Golpe sintético breve para las ráfagas de Trueno. Sólo biblioteca estándar."""
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
from struct import pack
import wave


def build():
    rate = 44100
    rng = Random(1982)
    samples = bytearray()
    low = 0
    for i in range(int(.155*rate)):
        t = i/rate
        noise = rng.uniform(-1, 1)
        low += .12*(noise-low)
        crack = noise*exp(-110*t) + low*3.4*exp(-29*t)
        body = sin(2*pi*(104*t-196*t*t))*exp(-26*t)
        tail = .24*sin(2*pi*414*t)*exp(-55*t)
        samples.extend(pack('<h', int(28000*tanh(crack+body+tail)*min(1, (.155-t)*300))))
    with wave.open(str(Path(__file__).resolve().parents[1]/'assets/audio/canon.wav'), 'wb') as f:
        f.setparams((1, 2, rate, 0, 'NONE', 'NONE'))
        f.writeframes(samples)


if __name__ == '__main__':
    build()
