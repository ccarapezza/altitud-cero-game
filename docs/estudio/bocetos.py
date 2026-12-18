"""Regenerá los bocetos con Python 3, numpy, scipy y ffmpeg con libvorbis."""
from pathlib import Path
import subprocess

import numpy as np
from scipy import signal


SR = 44100
TAU = 2 * np.pi
rng = np.random.default_rng(82)


def render(name, stereo, peak):
    # Cerrar en el límite de la toma sin cortar la cola de los instrumentos.
    stereo = stereo - stereo.mean(axis=0)
    stereo *= peak / np.abs(stereo).max()
    subprocess.run([
        "ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(SR),
        "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
        str(Path(__file__).with_name(name + ".ogg")),
    ], input=stereo.astype("<f4").tobytes(), check=True)


def bruma():
    # 16 compases en 6/8. Negra con puntillo = 60. La anacrusa se envuelve al final.
    mix = np.zeros((32 * SR, 2))

    def note(beat, midi, length, gain, pan=0, pad=False):
        hz = 440 * 2 ** ((midi - 69) / 12)
        t = np.arange(round(length * SR)) / SR
        p = TAU * hz * t
        if pad:
            env = np.sin(np.pi * t / length) ** 1.7
            s = np.sin(p) + .35 * np.sin(2.002*p) + .16 * np.sin(3.003*p)
            s += .42 * np.sin(.997*p + .4*np.sin(3*t))
        else:
            # Púa apagada, armónicos agudos con caída corta.
            env = (1 - np.exp(-120*t)) * np.exp(-4*t / length)
            env *= np.minimum(1, (length-t)*5)
            s = np.sin(p + .09*np.sin(p*2.003)) + .35*np.sin(2.002*p)*np.exp(-t*3)
            s += .19*np.sin(3.009*p)*np.exp(-t*5) + .08*np.sin(5.012*p)*np.exp(-t*12)
        wave = (gain * s * env)[:, None] * np.sqrt([1-pan, 1+pan])
        start = round(beat * SR) % len(mix)
        n = min(len(wave), len(mix)-start)
        mix[start:start+n] += wave[:n]
        mix[:len(wave)-n] += wave[n:]

    chords = [(38,45,53,64), (34,41,53,62), (29,41,57,60), (36,43,52,62),
              (38,45,53,64), (34,41,50,60), (31,43,53,58), (33,45,52,62)]
    for i, chord in enumerate(chords):
        start = i * 4
        for key, pan in zip(chord, [0,-.4,.46,-.26]):
            note(start-1.8, key, 7.6, .115 if pan == 0 else .053, pan, True)
        note(start, chord[0]+12, 4.5, .14, -.3)
        note(start+1/3, chord[1]+12, 3.7, .077, .21)
        if i >= 3:
            for sub in [0, 3, 6, 8, 10]:
                note(start+sub/3, chord[0], 1.05, .103 if sub % 3 == 0 else .062)
    # Re · La · Mi · Fa. Reaparece una octava abajo, con la última nota suspendida.
    for sub, key in [(2,62),(5,69),(7,64),(9,65),(15,62),(19,60),(26,57),
                     (29,60),(31,65),(35,64),(42,60),(47,57),(50,74),(53,81),
                     (55,76),(57,77),(63,76),(66,72),(70,69),(74,62),(77,69),
                     (79,64),(81,65),(87,64),(91,62)]:
        note(sub/3, key, 4.1, .12 if key < 73 else .073, .22)
    t = np.arange(3 * SR)/SR
    for side in (0, 1):
        tail = signal.lfilter([1], [1,-.77], rng.normal(size=len(t))) * np.exp(-2.1*t)
        tail[:round(.028*SR)] = 0
        tail /= np.linalg.norm(tail)
        wet = signal.fftconvolve(mix[:, side], tail)
        wet[:len(tail)-1] += wet[len(mix):]
        mix[:, side] += .18 * wet[:len(mix)]
    render("bruma", mix, .53)


def aire():
    t = np.arange(16 * SR) / SR

    def band(lo, hi):
        sos = signal.butter(3, [lo, hi], btype="bandpass", fs=SR, output="sos")
        noise = rng.normal(size=len(t))
        x = signal.sosfilt(sos, np.r_[noise[-SR:], noise])[SR:]
        return x / x.std()

    phase = TAU * (101*t + 4*np.sin(TAU*t/16) + .4*np.sin(TAU*t/4))
    engine = .36*np.sin(phase) + .21*np.sin(phase*2) + .1*np.sin(phase*7)
    engine += .45 * band(46, 145)
    gust = .33 + .13*np.sin(TAU*t/8) + .07*np.sin(TAU*t*5/16)
    stereo = [engine + gust*(band(130, 660) + .26*band(1400, 4600)) for _ in range(2)]
    render("aire", np.array(stereo).T, .28)


if __name__ == "__main__":
    bruma()
    aire()
