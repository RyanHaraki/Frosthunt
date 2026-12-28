"""Bake 32 mist density fields for the Hollow. Requires numpy, scipy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

N = 192
rng = np.random.default_rng(606)
y, x = np.mgrid[:N, :N] - N / 2
radius = np.hypot(x, y)
border = np.clip((85 - radius) / 26, 0, 1)
ky, kx = np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N), indexing="ij")
k2 = kx**2 + ky**2
k2[0, 0] = 1


def turbulence():
    field = np.zeros_like(x)
    for scale in (1, 3, 8, 19):
        noise = gaussian_filter(rng.normal(size=x.shape), scale, mode="wrap")
        field += noise / noise.std() * scale**.35
    return field / field.std()


# Advect a turbulent cloud in a divergence-free flow. The sprite moves
# through the world separately, so keep the simulation in its local frame.
u, v = turbulence(), turbulence()
density = np.clip(.52 + turbulence() * .29, 0, 1) * np.exp(-(radius / 54)**2)
tiles = []
for step in range(96):
    v -= .14 * density
    fu, fv = np.fft.fft2(u), np.fft.fft2(v)
    pressure = (kx * fu + ky * fv) / k2
    u = np.fft.ifft2(fu - kx * pressure).real
    v = np.fft.ifft2(fv - ky * pressure).real
    back = (y + N / 2 - v, x + N / 2 - u)
    u, v, density = [map_coordinates(f, back, order=3, mode="grid-wrap")
                     for f in (u, v, density)]
    if step % 3 == 0:
        tiles.append(np.clip(density * border**2, 0, 1))
atlas = np.block([tiles[i:i+8] for i in range(0, 32, 8)])
out = Path(__file__).resolve().parents[2] / "Frosthunt/textures/terrain/mist.png"
Image.fromarray(np.round(atlas * 255).astype(np.uint8)).save(out)
