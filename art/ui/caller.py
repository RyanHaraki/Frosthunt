"""Bake the handheld caller's 2:1 front casing with Pillow and NumPy."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

w, h = 768, 384
y, x = np.mgrid[:h, :w] + .5
rng = np.random.default_rng(724)
pixels = np.zeros((h, w, 3))
metal = np.zeros((h, w), bool)
edges = np.zeros((h, w))


def field(scale):
    vals = rng.normal(size=(h // scale, w // scale)).astype('float32')
    return np.asarray(Image.fromarray(vals).resize((w, h), Image.Resampling.BICUBIC))


def octagon(cx, cy, rx, ry, cut):
    dx, dy = rx - abs(x - cx), ry - abs(y - cy)
    return np.minimum(np.minimum(dx, dy), (dx + dy - cut) * .7071)


def layer(distance, color, bevel=0, orange=False):
    # Recesses reverse the baked light along their rims.
    mask = distance >= 0
    pixels[mask] = color
    metal[mask] = orange
    edges[mask] = 0
    if bevel:
        dy, dx = np.gradient(distance)
        light = (dy * .84 + dx * .52) * np.sign(bevel)
        rim = mask & (distance < abs(bevel))
        pixels[rim] += (light[rim] * (48 if orange else 26))[:, None]
        edges[rim] = 1


layer(octagon(384, 192, 400, 208, 80), (39, 34, 33))
layer(octagon(384, 192, 384, 192, 69), (51, 46, 45), 8)
layer(octagon(384, 192, 370, 178, 61), (19, 13, 12), -3)
layer(octagon(384, 192, 366, 174, 59), (188, 82, 30), 7, True)

# LCD, dark rubber frame and drop shadow.
frame = octagon(384, 205.44, 198, 125, 32)
pixels *= (1 - .52 * np.exp(-np.maximum(0, np.roll(frame, 6, axis=0) * -1) / 7))[:, :, None]
layer(frame + 2, (35, 19, 13))
layer(frame, (55, 47, 41), 9)
layer(frame - 12, (25, 21, 18), -2)
layer(frame - 15, (41, 31, 23), -9)
layer(frame - 24, (18, 12, 7))
layer(octagon(384, 205.44, 169, 96, 0), (236, 143, 32))

for distance in [octagon(.15*w, cy*h, .07*w, .1075*h, 17) for cy in (.4, .65)] + [
        .104*w - np.hypot(x - .85*w, y - .525*h)]:
    layer(distance + 6, (135, 55, 23), -4, True)
    layer(distance + 3, (43, 37, 34), -7)
    layer(distance - 6, (13, 10, 8))

for index in range(3):
    slot = octagon(384, 34 + index * 16, 89 - abs(index - 1) * 5, 6, 2)
    layer(slot + 1, (168, 65, 21), -3, True)
    layer(slot - 2, (14, 10, 8))

for cx in (96, 672):
    for cy in (57, 327):
        layer(18 - np.hypot(x-cx, y-cy), (140, 58, 24), -4, True)
        layer(14 - np.hypot(x-cx, y-cy), (18, 12, 11))
        angle = rng.uniform(0, 1.04)
        hexagon = np.maximum.reduce([abs((x-cx)*np.cos(t) + (y-cy)*np.sin(t))
                                    for t in angle + np.arange(3)*np.pi/3])
        layer(11 - hexagon, (86, 80, 69), 3)
        layer(5 - hexagon, (18, 15, 12), -2)

# Broken paint, edge wear and fine scratches.
roughness = field(2)*.44 + field(4)*.53 + field(8)*.39 + field(1)*.23
wear = roughness + edges*.72
scratches = Image.new("L", (w, h))
draw = ImageDraw.Draw(scratches)
for _ in range(270):
    start = rng.uniform((0, 0), (w, h))
    draw.line([tuple(start), tuple(start + rng.normal(size=2)*8)], int(rng.uniform(50, 220)))
wear += np.asarray(scratches) / 168
pixels[metal & (wear > 1.51)] = (97, 62, 42)
pixels[metal & (wear > 1.79)] = (139, 126, 107)
pixels[(~metal) & (wear > 1.99)] += 34
pixels *= np.clip(1 + (field(48)*.065 + field(16)*.043 + field(4)*.05 + field(2)*.04
                       + field(1)*.075 - .16*(y/h)**2), .5, 1.45)[:, :, None]
pixels += (field(1)*4 + np.asarray(scratches)/9)[:, :, None]
target = Path(__file__).resolve().parents[2] / "Frosthunt/art_caller.png"
Image.fromarray(pixels.clip(0, 255).astype('uint8')).save(target)
