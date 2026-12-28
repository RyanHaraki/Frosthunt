"""Typeset original in-world field records. Run with Pillow on macOS."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import random
rng=random.Random(417)
out=Path(__file__).resolve().parents[3]/'Frosthunt/models/blackwater'
atlas=Image.new('RGB',(2048,2048))
records=[
 ('LAB   /   01','MB-417','EGGS   06','HATCHED   01','Seal failed. Hold flight.'),
 ('OPERATIONS','RELEASE','09:12    HOLD DENIED','TRANSFER ALL SIX','Flight leaves at ten.'),
 ('WATER   /   02','BYPASS','INTAKE BLOCKED','GRILLE REMOVED','Leave open until Monday.'),
 ('WATCH   /   03','MAYDAY','10:17   ROTOR STRIKE','SW OF THE RIVER','Something in the cabin.'),
 ('FLIGHT   /   09','MB-417','LIVE CARGO','KEEP UPRIGHT','06   /   SEALED'),
 ('CAMERA   /   14','23:08','PASSAGE   NORTH','COUNT   01','MB-417   /   SIGNAL'),
 ('SURVEY   /   05','SHELL','FOUND IN INTAKE','SAMPLE   C-7','Two different sizes.'),
 ('NEST   /   04','08 + 03','EIGHT INTACT','THREE OPEN','We only shipped six.'),
 ('DIG   /   11','FRESH','SCORE MARKS','DEPTH    18 mm','These were clean at dusk.'),
 ('MEDICAL   /   01','COLD','BELOW   4 C','POWER ISOLATED','Do not thaw.'),
 ('PUMP   /   02','STOP','ZERO PRESSURE','LOCK OUT','Service overdue.'),
 ('STATION   /   01','EXIT','LOWER LAB','STAIRS OUTSIDE','Meridian Biosystems'),
 ('TRANSFER   /   09','AIR','CARGO RESTRAINT','INSPECT DAILY','Latch no. 2 pending.'),
 ('HIDE   /   03','NORTH','CAM 14   OFFLINE','LAST   23:08','Change battery.'),
 ('HOLLOW   /   05','05','WATER SAMPLING','LOWER INTAKE','Meridian Biosystems'),
 ('FIELD   /   11','B-17','CERVICAL RIB','GRID    E4','Meridian Biosystems')]
for i,lines in enumerate(records):
    dark=i in (0,3,5,9,13)
    paper,ink,accent=('#152627','#b2e998','#85d788') if dark else ('#d6c79f','#302d22','#982f17')
    img=Image.new('RGB',(512,512),paper)
    d=ImageDraw.Draw(img)
    def line(y,t,h,c):
        f=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf',h)
        while f.getlength(t)>414:
            h-=1
            f=ImageFont.truetype(f.path,h)
        d.text((46,y),t,font=f,anchor='lt',fill=c)
    d.rectangle((31,31,481,481),outline=ink,width=4)
    line(49,'M  /  '+lines[0],33,ink)
    d.line((43,98,470,98),fill=ink,width=5)
    line(114,lines[1],108,accent)
    for j,t in enumerate(lines[2:4]):line(241+j*52,t,42,ink)
    line(366,lines[4],36,accent)
    for j in range(46,466,7):d.line((j,424,j,460),fill=ink,width=rng.randrange(1,6))
    if dark:
        for y in range(0,512,5):d.line((0,y,511,y),fill=paper)
    for j in range(1600):
        x,y=rng.randrange(512),rng.randrange(512)
        d.line((x,y,x+rng.randrange(1,6),y),fill=paper if j%7 else ink)
    atlas.paste(img,(i%4*512,i//4*512))
atlas.save(out/'records.png')
