"""Crea un ciclo estéreo original de aire turbulento. Requiere NumPy y FFmpeg."""
from pathlib import Path
import subprocess
import numpy as np

rate = 44100
count = rate * 9
rng = np.random.default_rng(1982)
freq = np.fft.rfftfreq(count, 1 / rate)

def band(low, high):
    # Los armónicos enteros de la duración conservan la fase en la costura del ciclo.
    spectrum = rng.standard_normal(len(freq)) + 1j * rng.standard_normal(len(freq))
    spectrum *= (1 - np.exp(-(freq / low)**2)) / (1 + (freq / high)**2)
    samples = np.fft.irfft(spectrum)
    return samples / samples.std()

gust = 1 + .10 * band(.4, 1.5)
rumble = .62 * band(55, 180) + .43 * band(280, 880)
stereo = []
for sign in [-1, 1]:
    hiss = .49 * band(390, 2300) + .17 * band(1800, 4800)
    side = np.roll(gust, sign * 4800) * (1 + .09 * band(2, 7))
    stereo.append(rumble * gust + hiss * side)
pcm = np.stack(stereo, axis=1)
pcm = (.077 * pcm / pcm.std()).astype('<f4')
path = Path(__file__).resolve().parents[1] / "assets/audio/viento.ogg"
subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(rate),
                "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(path)],
               input=pcm.tobytes(), check=True)
