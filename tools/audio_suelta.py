"""Recrear el golpe del soporte de campaña con python3 tools/audio_suelta.py."""
import numpy as np

from audio_rev import SR, band, save


def release():
    time = np.arange(round(SR * .48)) / SR
    sound = np.zeros_like(time)
    # Dos golpes de metal, resonancia del fuselaje y cola de aire.
    for delay, level in ((.006, .72), (.047, .52)):
        t = np.maximum(time - delay, 0.)
        snap = band(len(t), 940, 5200) * np.exp(-112 * t)
        body = np.sin(2*np.pi*(114 - t*80)*t) * np.exp(-20*t)
        ring = np.sin(2*np.pi*434*t) * np.exp(-29*t)
        sound += level * (1-np.exp(-1600*t)) * (snap*.58 + body + ring*.28)
    breeze = band(len(time), 74, 370) * (1-np.exp(-24*time)) * np.exp(-11*time)
    save("suelta", sound + .34*breeze)


if __name__ == "__main__":
    release()
