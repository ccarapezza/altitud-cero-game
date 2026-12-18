"""Textura de ruido periódico para las olas y clic mecánico de menú.
Generación offline. Requiere NumPy, SciPy y Pillow.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.io import wavfile

assets = Path(__file__).resolve().parents[1] / 'assets'
rng = np.random.default_rng(1982)
noise = np.zeros((512, 512, 3))
for sigma, weight in ((1, .34), (3, .51), (7, .82), (14, .7)):
    layer = gaussian_filter(rng.normal(size=noise.shape), (sigma*.65, sigma*1.4, 0), mode='wrap')
    noise += layer / layer.std() * weight
Image.fromarray(np.clip(128 + noise*39, 0, 255).astype('uint8')).save(assets/'textures/oleaje.png')
t = np.arange(5000) / 44100
sound = np.zeros_like(t)
for offset, frequency, gain in [(0, 435, 1), (.037, 275, .82)]:
    dt = np.maximum(0, t-offset)
    sound += gain * (dt>0) * np.exp(-dt*150) * (np.sin(dt*frequency*2*np.pi) + .6*rng.normal(size=len(t)))
wavfile.write(assets/'audio/llave.wav', 44100, (sound*10500).astype('<i2'))
