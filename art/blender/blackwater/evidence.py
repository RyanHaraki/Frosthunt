"""Original CRT displays, coated optics and field notebook for Blackwater."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import math
out=Path(__file__).resolve().parents[3]/'Frosthunt/models/blackwater'
atlas=Image.new('RGB',(2048,2048))
def tile(i,paper):
    global img,d
    img=Image.new('RGB',(512,512),paper)
    d=ImageDraw.Draw(img)
def save(i):
    atlas.paste(img,(i%4*512,i//4*512))
for i,lines in [(0,('LAB 01   08:47','MB-417','06 EGGS RECEIVED','01 HATCHED','TRANSFER ON HOLD')),
                (3,('POST 03    CH 04','FLIGHT 09','10:12  DEPARTED','10:17  SIGNAL LOST','10:21  NO REPLY'))]:
    tile(i,'#031514')
    mono=ImageFont.truetype('/System/Library/Fonts/SFNSMono.ttf',39)
    d.rectangle((48,52,464,116),fill='#8bc7a2')
    for j,t in enumerate(lines):
        d.text((57,[62,143,232,300,368][j]),t,font=mono,fill='#102721' if not j else '#b8fad3')
    d.line((53,207,458,207),fill='#619678',width=3)
    d.rectangle((56,439,86,445),fill='#8bc7a2')
    save(i)
tile(13,'#060e14')
for r in range(256,0,-1):
    k=(1-r/256)**.6
    d.ellipse((256-r,256-r,256+r,256+r),fill=(int(4+17*k),int(11+52*k),int(19+62*k)))
d.arc((70,59,445,434),201,305,fill='#52899d',width=16)
d.ellipse((130,100,204,144),fill='#a3cfcd')
d.arc((42,51,461,466),38,115,fill='#3d6687',width=12)
save(13)
tile(8,'#bbae8c')
for j in range(36,480,20):
    d.line((j,34,j,480),fill='#a59878')
    d.line((34,j,480,j),fill='#a59878')
for j in range(11):
    x=85+30*j
    h=105+115*math.sin(j*.27)
    d.ellipse((x-10,125,x+16,150),outline='#594d36',width=3)
    for k in range(3):d.arc((x-48,137,x+9+k*4,137+h+k*3),269,460,fill='#564931',width=2)
d.ellipse((209,251,289,304),outline='#8d3921',width=4)
d.line((242,299,187,389,81,389),fill='#8d3921',width=3)
for j in range(10):d.rectangle((315+j*13,411,327+j*13,425),fill='#413c2b' if j%2 else '#dfd5aa')
save(8)
from instrument_paint import instruments
instruments(atlas)
from skull_paint import skull_tiles
skull_tiles(atlas)
from industry_tiles import industry_tiles
industry_tiles(atlas)
atlas.save(out/'records.png')
