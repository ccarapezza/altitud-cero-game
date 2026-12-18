"""Volumen periódico para el Atlántico Sur. Se genera fuera del juego."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, shift

N, LAYERS = 192, 24
TILE_M, DEPTH_M = 6144, 460
OUTPUT = Path(__file__).resolve().parents[1] / "assets/textures/estratos.png"


def density():
    rng = np.random.default_rng(1982)

    def noise(sigma):
        shape = (N, N) if len(sigma) == 2 else (LAYERS, N, N)
        values = gaussian_filter(rng.standard_normal(shape), sigma, mode="wrap")
        return (values - values.mean()) / values.std()

    # Grupos alargados por el viento, con huecos, bases horizontales y torres.
    cover = .65*noise((10, 17)) + .53*noise((5, 6.5)) + .38*noise((2.2, 3.4))
    h = (np.arange(LAYERS)[:, None, None] + .5) / LAYERS
    rolls = .44*noise((3., 2., 2.9)) + .32*noise((1.55, 1.1, 1.25))
    edges = .30*(.8 - np.abs(noise((.92, .75, .75))))
    profile = .14 + 2.5*(h-.18)**2 + 1.2*np.maximum(0., h-.54)
    layer = np.clip(.5 + .28*(cover + rolls + edges - profile), 0., 1.)
    # Dejar aire en las caras superior e inferior al repetir en los otros ejes.
    cap = np.clip(np.minimum(h-.025, .975-h)*9., 0., 1.)
    # El canal A cubre las huellas anchas de los rayos oblicuos. Suavizar
    # antes de recortar el techo y la base conserva aire en ambos extremos.
    smooth = gaussian_filter(layer, (1., 1.38, 1.38), mode="wrap")
    return layer*cap, smooth*cap


def illumination(field):
    dz = DEPTH_M / LAYERS
    extinction = np.clip((field - .4)*3.3, 0., 1.)
    above = np.cumsum(extinction[::-1], axis=0)[::-1] - .5*extinction
    skylight = np.exp(-.012*dz*above)
    # Desde cada corte, seguir la misma dirección solar que el reflejo del mar.
    # La última muestra en la base también proyecta sombra sobre el agua.
    sun = np.array([.75, .213, -.61])
    slope = sun[[2, 0]] / sun[1] * dz / (TILE_M/N)
    distance = dz * np.linalg.norm(sun) / sun[1]
    optical = np.zeros_like(field)
    for i in range(LAYERS-2, -1, -1):
        optical[i] = .5*extinction[i] + shift(optical[i+1] + .5*extinction[i+1],
                                              -slope, mode="grid-wrap", order=1)
    sunlight = np.exp(-.009*distance*optical)
    return skylight, gaussian_filter(sunlight, (0, .6, .6), mode="wrap")


def main():
    field, smooth = density()
    rgba = np.stack((field, *illumination(field), smooth), axis=-1)
    # Godot importa ocho columnas por tres filas como una sola textura 3D.
    atlas = rgba.reshape(3, 8, N, N, 4).transpose(0, 2, 1, 3, 4).reshape(3*N, 8*N, 4)
    Image.fromarray(np.rint(atlas*255).astype("uint8")).save(OUTPUT)


if __name__ == "__main__":
    main()
