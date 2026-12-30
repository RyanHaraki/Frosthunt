"""Rebuild the feeding-site atlas with Python, NumPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

rng = np.random.default_rng(1429)
width, height = 128, 256


def noise(w, h):
    img = Image.fromarray(rng.normal(size=(h, w)).astype('f'))
    return np.asarray(img.resize((width, height), Image.Resampling.BICUBIC))


def strip(tissue):
    y, x = np.mgrid[0:1:256j, 0:1:128j]
    worn = noise(6, 11)
    pore = noise(64, 80)
    grain = noise(128, 256)
    strand = noise(68, 13)
    joint = np.abs(y - .5) * 2
    stain = np.clip(joint ** 4 + .12 * worn + .07 * pore, 0, 1)
    shade = 10 * worn + 8 * strand + 7 * pore + 7 * grain
    if tissue:
        colors = (103, 43, 29) - stain[:, :, None] * (58, 29, 18)
        shade += 26 * np.maximum(0, noise(44, 7) - .65)
    else:
        colors = (195, 171, 131) - stain[:, :, None] * (99, 111, 95)
        shade -= 30 * (pore + grain * .6 > 1.75) * (.35 + joint)
    pixels = np.clip(colors + shade[:, :, None], 10, 245).astype('uint8')
    image = Image.fromarray(pixels)
    draw = ImageDraw.Draw(image, 'RGBA')
    for _ in range(110):
        x, y = rng.integers((width, height))
        end = x + rng.integers(-3, 4), y + rng.integers(6, 37)
        draw.line([(x + 1, y), (end[0] + 1, end[1])], (250, 222, 174, 56))
        draw.line([(x, y), end], (52, 27, 13, 79))
    return image


def skull(image):
    # The UV seam runs underneath the skull. Recess the orbits and the
    # forward nasal openings with a stained rim and a pale upper brow.
    draw = ImageDraw.Draw(image, 'RGBA')
    for x in [34, 94]:
        sign = 1 if x == 34 else -1
        for y, w, h in [(113, 8, 25), (210, 5, 15)]:
            for extra, tint in [(4, (96, 61, 32, 94)), (2, (242, 218, 168, 136)),
                                (0, (92, 65, 41, 235)), (-2, (40, 28, 17, 234))]:
                dx, dy = w + extra, h + 2 * extra
                draw.ellipse((x - dx, y - dy, x + dx, y + dy), tint)
        draw.line([(x - 12 * sign, 86), (x - 9 * sign, 129), (x - 8 * sign, 171)],
                  fill=(94, 57, 33, 160), width=2)
        for y in range(151, 231, 10):
            draw.line([(x - 12 * sign, y), (x - 16 * sign, y - 2)], (55, 31, 18, 205))
    return image


atlas = Image.new('RGB', (512, height))
for i in range(4):
    tile = strip(i == 3)
    atlas.paste(skull(tile) if i == 2 else tile, (i * width, 0))
atlas.save(Path(__file__).resolve().parents[2] / 'Frosthunt/textures/terrain/remains.png')
