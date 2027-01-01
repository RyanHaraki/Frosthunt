"""Bake the field caller's dot matrix and rubber key caps."""
from pathlib import Path
from PIL import Image, ImageDraw
import random, math

out = Path(__file__).resolve().parents[1] / 'Frosthunt/textures/caller'
out.mkdir(exist_ok=True)
rng = random.Random(830)
glyphs = dict(R=[30,17,17,30,20,18,17], A=[14,17,17,31,17,17,17],
              P=[30,17,17,30,16,16,16], T=[31,4,4,4,4,4,4],
              O=[14,17,17,17,17,17,14], C=[15,16,16,16,16,16,15],
              L=[16,16,16,16,16,16,31])


def label(draw, word, x, y, ink, scale=1):
    for ch in word:
        for j, row in enumerate(glyphs[ch]):
            for i in range(5):
                if row & (16 >> i):
                    u, v = x + i*scale, y + j*scale
                    draw.rectangle((u,v,u+scale-1,v+scale-1),ink)
        x += 6*scale


lcd = Image.new('L',(96,54))
d = ImageDraw.Draw(lcd)
# Tail, back, raised neck, snout and open jaw.
d.polygon([(16,14),(23,13),(43,17),(51,16),(59,17),(63,15),(68,7),
           (74,6),(79,9),(80,12),(72,11),(77,14),(69,13),(65,23),
           (59,26),(49,26),(43,23),(36,20),(23,15)],255)
d.point((73,8),0)
for path in [[(47,21),(39,28),(39,33),(35,39),(41,39),(38,38),(42,33),(42,29),(50,25)],
             [(49,21),(55,29),(51,34),(54,39),(60,39),(55,37),(54,34),(59,29),(55,23)],
             [(58,24),(62,30),(65,28),(67,31),(66,26),(63,27),(61,23)]]:
    d.polygon(path,255)
d.polygon([(5,25),(10,20),(10,30)],255)
d.polygon([(90,25),(85,20),(85,30)],255)
label(d,'RAPTOR',31,43,255)
img=Image.new('RGB',(384,216))
for y in range(216):
    for x in range(384):
        a = .98-.23*((x-192)/192)**6-.25*((y-108)/108)**6
        a += rng.uniform(-.015,.015)-.055*(x%4==0 or y%4==0)
        rgb=(50,28,8) if lcd.getpixel((x//4,y//4)) else (280,185,51)
        img.putpixel((x,y),tuple(int(c*a) for c in rgb))
img.save(out/'raptor.png')
for call in (True,False):
    img=Image.new('RGB',(192,192))
    d=ImageDraw.Draw(img)
    for y in range(192):
        for x in range(192):
            r=math.hypot(x-96,y-96) if call else max(abs(x-96),abs(y-96))
            value=rng.gauss(0,6)+(.4-y/192)*18+(25 if y<96 else -30)*(r>84)
            base=(190,78,18) if call else (54,51,47)
            img.putpixel((x,y),tuple(int(c+value) for c in base))
    if call:
        label(d,'CALL',27,79,(232,125,58),6)
        label(d,'CALL',27,75,(36,23,15),6)
    else:
        d.polygon([(96,38),(32,144),(160,144)],(22,19,17))
        d.polygon([(96,34),(32,136),(160,136)],(207,184,138))
    img.save(out/('call.png' if call else 'arrow.png'))
