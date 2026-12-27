"""Generate the Frosthunt field equipment atlas with NumPy and Pillow.

Run with Python 3 from any directory. No input photographs or light maps.
Each strip is 256 × 64. Texture U runs towards the muzzle. On cylinders
V wraps from underside to underside, passing the top at V=0.5.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

rng = np.random.default_rng(4628)
W, H = 256, 64
y, x = np.mgrid[:H, :W] + .5
atlas = Image.new("RGB", (512, 512))


def noise(w, h):
    pixels = rng.normal(size=(h, w)).astype("f")
    return np.asarray(Image.fromarray(pixels).resize((W, H), Image.Resampling.BICUBIC))


def band(d, width=1):
    return np.exp(-((d / width)**2))


def fill(d):
    return np.clip(.5 - d, 0, 1)


def box(x1, y1, x2, y2, r=0):
    u = np.maximum(x1 - x, x - x2) + r
    v = np.maximum(y1 - y, y - y2) + r
    return np.hypot(u.clip(min=0), v.clip(min=0)) + np.minimum(0, np.maximum(u, v)) - r


def stamp(label, u, v, size=10):
    mask = Image.new('L', (W, H))
    ImageDraw.Draw(mask).text((u, v), label, fill=255, font=ImageFont.load_default(size))
    return np.asarray(mask) / 255.


def bevel(d, depth=1., shade=0):
    # Fixed upper-left key, rubbed edges, contact shading in the recesses.
    dy, dx = np.gradient(d)
    normal = -(.75 * dx + dy)
    edge = normal * band(d, 1.4) * wear
    rim = 20 * band(d, .82) * wear
    return depth * (54 * edge + 9 * normal * band(d, 4)) + rim - 22 * band(d + 1.8) + shade * fill(d)


def screw(u, v, radius=5, angle=0):
    d = np.hypot(x-u, y-v)-radius
    a = np.cos(angle)*(x-u)+np.sin(angle)*(y-v)
    return bevel(d-.8, -.6, -10) + bevel(d+1, 1, 11) - 40*band(a, .86)*fill(d+1.7)


def rgb(g, tint):
    return g[..., None] * tint


def mix(a, b, mask):
    return a + (b-a)*mask[..., None]


def save(i, val, tint=(.93, .97, 1.07)):
    pixels = rgb(val, tint) if val.ndim == 2 else val
    pixels = np.clip(pixels, 6, 227).astype('uint8')
    # Extend border texels into the padding to prevent dark seams.
    pixels = np.pad(pixels[2:-2, 2:-2], ((2, 2), (2, 2), (0, 0)), mode='edge')
    atlas.paste(Image.fromarray(pixels), ((i % 2)*W, (i // 2)*H))


def weather():
    global wear, grain, steel, tube
    mottle = noise(12, 4)*4 + noise(32, 12)*4
    wear = np.clip(.83 + noise(64, 14)*.32 + noise(W, H)*.17, .12, 1.46)
    scratch = Image.new("L", (W, H))
    pen = ImageDraw.Draw(scratch)
    for _ in range(65):
        u, v = rng.uniform(-15, W), rng.uniform(0, H)
        pen.line((u, v, u+rng.uniform(2, 19), v+rng.uniform(-4, 4)), int(rng.uniform(7, 40)))
    grain = mottle + noise(18, 64)*3 + noise(W, H)*4 + np.array(scratch)*wear
    steel = 44 + grain + 16*(.6-y/H) + 67*band(y-5, 1.5)*wear + 35*band(y-59, 1.2)*wear
    steel += 18*band(y-7, 5) - 22*band(y-55, 3)
    tube = 26 + 30*band(y-32, 16) + 64*band(y-25, 3.1) + 32*band(y-47, 1.7)
    tube += 16*band(y-15, 5) - 14*band(y-39, 4) + grain


def wood():
    # Swirling dark winter grain and broken pores.
    warp = y + 1.7*np.sin(x/46 + y/19) + .75*noise(6, 4)
    warp += 3.6*band(np.hypot((x-76)*.24, y-36)-9, 6)
    veins = np.sin(3.4*warp + 1.2*np.sin(warp*.58) + .5*noise(20, 13))
    return 62 + 10*np.sin(warp*.78) + 9*veins + 6*noise(10, 48) + grain*.85


weather()
save(0, tube)
walnut = (1.29, .715, .425)
weather()
save(1, wood() - 22 + 40*band(y-29, 13) + 20*band(y-22, 3) - 25*band(y-43, 6), walnut)

weather()
action = steel + bevel(box(9, 13, 246, 39, 6), 1, 8)
action += bevel(box(29, 19, 223, 32, 6), -.85, -25)
action += bevel(box(70, 43, 190, 53, 4), .65, 4)
for u in (19, 236):
    action += screw(u, 26, 6, u*.27)
for u in (42, 214):
    action += screw(u, 48, 4, u*.17)
save(2, action)

weather()
serial = stamp("F H   •   0 7  2 4", 82, 24, 13)
cover = steel + 21*band(y-18, 9) + bevel(box(8, 10, 248, 53, 5), .67, 0)
save(3, cover + 23*np.roll(serial, 1, axis=0) - 41*serial)

weather()
save(4, 1.42*tube + 9 + 15*band(y-20, 6) + noise(7, 64)*6, (.985, .992, 1.01))
weather()
knurl = np.cos(y*2.4+x*.55) + np.cos(y*2.4-x*.55)
collar = .78*tube + (10*knurl+8*np.cos(y*2.5))*fill(28-abs(x-128))*.5
collar += 11*knurl
for u in (12, 25, 228, 243):
    collar += bevel(abs(x-u)-2, 1, -8)
save(5, collar)
weather()
scope = .88*tube
for u in (22, 154, 211):
    scope += bevel(abs(x-u)-2, -.7, -18)
for k in range(6):
    scope += fill(box(197 if k%2 else 190, 17+k*6, 206, 18+k*6))*104*wear
scope += 86*stamp("4 ×  3 2", 38, 22, 12)
save(6, scope)
weather()
vents = steel + bevel(box(8, 10, 248, 52, 6), .7)
for u in range(15, 235, 38):
    for v in (17, 35):
        d = box(u, v, u+28, v+11, 4)
        vents += bevel(d, -1., -11)
        vents = vents*(1-fill(d+2)) + 9*fill(d+2)
save(7, vents)

weather()
body = steel + bevel(box(28, 10, 228, 32, 5), .96, 7)
body += bevel(box(36, 16, 221, 26, 4), -.72, -15)
body += bevel(box(57, 37, 165, 50, 5), -.8, -10)
body += 44*stamp("M-82", 179, 37)
for u in (16, 239):
    for v in (18, 44):
        body += screw(u, v, 5, .4)
save(8, body)
weather()
ribs = steel - 8
for u in range(17, 250, 33):
    ribs += bevel(box(u, 9, u+19, 55, 5), .92, 8)
save(9, ribs)
weather()
checked = wood()
pattern = (fill(box(15, 8, 241, 56, 10)))
checked += pattern*(13*np.sin((x+y)*1.2)+14*np.sin((x-y)*1.2)-15)
checked += bevel(box(12, 6, 244, 58, 11), -.65)
save(10, checked, walnut)
weather()
lock = steel + bevel(box(12, 10, 244, 53, 10), .7)
for u in (27, 229):
    lock += screw(u, 32, 10, .66)
engrave = band(box(8, 7, 248, 56, 14), .9)
for side in (-1, 1):
    engrave += band(y-32+side*(10+5*np.sin((x-49)*.125)), 1)*fill(abs(x-128)-79)
    for u in range(61, 204, 26):
        engrave += band(np.hypot(x-u, y-32+side*8)-4, .9)
save(11, rgb(lock, (1.07, .94, .81)) + rgb(engrave*wear, (127, 86, 42)))
weather()
save(12, .8*steel + 38*band(x-6, 2)*wear + 38*band(x-250, 2)*wear)
weather()
rail = steel - 5
for u in range(6, 244, 16):
    rail += bevel(box(u, 5, u+11, 59, 2), .88, 6)
save(13, rail)
weather()
save(14, steel + 9*band(y-29, 12), (.98, .99, 1.01))

weather()
end = rgb(steel, (1., 1., 1.))
for k, tint in enumerate(((.8,.91,1.), (1.,1.,1.04), (1.65,1.18,.6), (1.75,.32,.2))):
    u = 32 + 64*k
    r = np.hypot(x-u, y-32)
    cap = 47+grain + 21*(32-y)/32 + bevel(r-26, .9)
    cap += bevel(r-28, -.75)
    if k==1:
        cap += bevel(r-18, .8) + bevel(r-10, -.7, -8) + screw(u, 32, 6, .9)
    if k==2:
        cap += 62 + bevel(r-21, .75) + bevel(r-9, -.7, -16) + bevel(r-6, .7)
        cap -= stamp('12',u-6,12)*72
    tile = rgb(cap, tint)
    if k==0:
        glass = rgb(1+band(y-21,12)*3,(3.,7.,9.))
        glass += rgb(band(np.hypot(x-u+10,y-18)-19,2)*.25,(38.,54.,70.))
        glass += rgb(band((x-u+7)*.6,6)*band(y-19,3),(34.,48.,57.))
        tile = mix(tile, glass, fill(r-23))
    end = mix(end, tile, fill(abs(x-u)-32))
save(15, end)
atlas.save(Path(__file__).resolve().parents[2]/'Frosthunt/weapons/field46.png')
