"""Genera los datos de la rompiente y el audio de la pasada y del impacto.
Usa NumPy, SciPy, Pillow y FFmpeg. No se ejecuta durante el juego.
"""
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

ASSETS = Path(__file__).resolve().parents[1] / "assets"


def sea_tile():
    rng = np.random.default_rng(1982)
    size = 512
    y, x = np.mgrid[0:size, 0:size]

    def noise(width, length):
        h = gaussian_filter(rng.standard_normal(x.shape), (length, width), mode="wrap")
        return (h - h.mean()) / h.std()

    # Pendientes de las ondas cortas, de longitud mayor en el frente de viento.
    h = 1.5*noise(8, 19) + .66*noise(3.7, 8) + .28*noise(1.65, 3.8) + .08*noise(.7, 1.4)
    slopes = []
    for axis in (1, 0):
        slope = np.roll(h, -1, axis) - np.roll(h, 1, axis)
        slopes.append(.5 + .174 * slope / slope.std())

    # Burbujas de distintos tamaños y contornos rotos por las corrientes.
    cells = np.zeros_like(h)
    u = x + 5*noise(6, 9) + 1.2*noise(1, 2)
    v = y + 8*noise(7, 14) + 1.4*noise(2, 2)
    for count, weight in ((495, .57), (2400, .30), (15000, .13)):
        centers = rng.uniform(0., size, (count, 2))
        distance = cKDTree(centers, boxsize=size).query(np.stack((u, v), axis=2), k=2)[0]
        cells += weight * np.exp((distance[..., 0] - distance[..., 1])*np.sqrt(count)/100)
    foam = cells + .19*noise(3, 7) + .11*noise(1, 1) + .15
    data = np.stack((*slopes, foam, .5 + .18*h/h.std()), axis=2)
    Image.fromarray(np.rint(np.clip(data, 0, 1)*255).astype("uint8")).save(ASSETS/"textures/rompiente.png")


RATE = 44100


def noise_source(rng, count):
    freq = np.fft.rfftfreq(count, 1/RATE)

    def band(lo, hi):
        spectrum = rng.standard_normal(freq.size) + 1j*rng.standard_normal(freq.size)
        spectrum *= (1 - np.exp(-(freq/lo)**2)) / (1 + (freq/hi)**3)
        samples = np.fft.irfft(spectrum, n=count)
        return samples / samples.std()
    return band


def encode(name, pcm):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(RATE),
                    "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    str(ASSETS/"audio"/name)], input=pcm.astype("<f4").tobytes(), check=True)


def salt_spray():
    band = noise_source(np.random.default_rng(520), RATE * 6)

    # Golpe grave común y gotas de distribución independiente en cada canal.
    surge = 1 + .17*band(1, 4)
    bass = .65*band(68, 210)*surge
    stereo = []
    for _ in range(2):
        foam = band(560, 2800) * (.45 + .09*band(6, 21))
        drops = np.maximum(0, band(26, 185) - .8) ** 2
        spray = band(2600, 7700)*(.14 + .33*drops)
        stereo.append(bass + (foam + spray) * surge)
    pcm = np.stack(stereo, axis=1)
    encode("rociones.ogg", np.tanh(.094*pcm/pcm.std()))


def impact_sound():
    rng = np.random.default_rng(198205)
    t = np.arange(round(RATE * 2.8)) / RATE
    band = noise_source(rng, t.size)
    # Compresión inicial, desgarros escalonados y resonancias cortas de chapa.
    hit = .74*band(46, 138)*np.exp(-7*t) + .21*band(120, 490)*np.exp(-2.3*t)
    for start in [0., .034, .084, .126, .22, .34, .47]:
        age = np.maximum(0, t-start)
        crack = band(330, 4600)*np.exp(-69*age)
        ring = np.sin(2*np.pi*rng.uniform(270, 900)*age)*np.exp(-17*age)
        hit += (crack + .27*ring)*np.minimum(1, age*1400)*.52*np.exp(-3*start)
    # Cortina de agua en estéreo y rociones al volver a caer.
    stereo = []
    swell = (1-np.exp(-7*t))*np.exp(-1.45*t)
    for _ in range(2):
        wash = band(180, 1350) + .52*band(1500, 6300)
        spray = np.maximum(0, band(30, 145)-.4)**2*band(2300, 7500)
        channel = hit + swell*(.32*wash + .13*spray)*(.86 + .14*band(5, 19))
        stereo.append(.83*np.tanh(channel)*np.clip(t*660, 0, 1)*np.clip((2.8-t)*3, 0, 1))
    encode("impacto.ogg", np.stack(stereo, axis=1))


if __name__ == "__main__":
    sea_tile()
    salt_spray()
    impact_sound()
