"""Build the small transparent HUD sprites with Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

out = Path(__file__).resolve().parents[2]/"Frosthunt/textures/ui"
ink, rim, brass, gold = "#181c19", "#7e8777", "#b48b49", "#ffd883"
panel = Image.new("RGBA", (64,64))
p = ImageDraw.Draw(panel)
p.rounded_rectangle((43,1,48,25),2,ink,brass)
p.rectangle((42,10,49,13),gold)
p.rounded_rectangle((11,11,52,61),5,ink,brass,2)
p.rounded_rectangle((14,14,49,58),3,"#62664b")
for x in (11,46):
    for y in (12,51):
        p.rectangle((x,y,x+6,y+8),ink)
        p.ellipse((x+2,y+2,x+4,y+4),rim)
p.rectangle((15,19,48,48),ink,"#b6ad89",2)
for r in (7,11):
    p.ellipse((32-r,34-r,32+r,34+r),outline=brass)
p.pieslice((21,23,43,45),285,338,"#d39640")
p.line((32,34,41,26),gold,2)
p.ellipse((30,32,34,36),gold)
for x in range(21,33,4):
    p.line((x,51,x-1,55),ink,2)
p.rectangle((37,51,43,54),gold)
p.rectangle((20,15,29,16),gold)
panel.save(out/"lidar.png")

# The cells follow the silhouettes of the six weapons and the field glasses.
sheet = Image.new("RGBA",(96*7,40))
for i,name in enumerate(("carbine","barrett","double","pistol","thompson","plasma","binoculars")):
    cell = Image.new("RGBA",(96,40))
    d = ImageDraw.Draw(cell)
    def rect(x,y,r,b,c="white"):
        d.rectangle((x,y,r,b),c)
    def shape(*coords):
        d.polygon(coords,"white")
    if i<3 or i==4:
        shape(4,28,4,16,21,16,31,13,59,13,59,21,31,21,21,22,8,28)
        rect(52,13,90,15)
        rect(87,10,89,14)
        rect(24,20,34,25)
        rect(26,21,32,23,0)
        if i==0:
            rect(29,10,34,12)
            rect(41,14,42,20,0)
            rect(47,15,56,16,0)
        if i==1:
            rect(4,21,18,26,0)
            rect(23,21,28,31)
            rect(34,21,45,32)
            rect(85,11,93,18)
            rect(27,5,55,8)
            rect(26,3,32,10)
            rect(49,2,57,11)
            for x in (36,44):rect(x,8,x+2,13)
        if i==2:
            rect(33,15,91,19)
            rect(54,19,71,21)
            rect(59,16,91,16,0)
        if i==4:
            rect(38,20,45,36)
            rect(55,14,72,20)
            rect(28,9,34,13)
            shape(24,19,29,19,24,32,18,32)
            for x in range(57,71,4):rect(x,16,x+1,20,0)
    elif i==3:
        shape(26,9,70,9,70,18,44,18,39,34,26,34,31,18,26,17)
        rect(63,6,66,9)
        rect(29,6,34,9)
        rect(40,17,53,24)
        rect(44,18,51,22,0)
        for x in range(30,40,3):rect(x,12,x,15,0)
    elif i==5:
        shape(23,13,47,13,60,21,66,23,64,27,43,23,36,36,25,36,29,22,22,20)
        d.ellipse((51,1,76,26),"white")
        d.ellipse((56,6,71,21),0)
        rect(32,10,43,14)
    else:
        rect(39,13,57,23)
        for x in (35,61):
            rect(x-6,5,x+6,9)
            shape(x-6,11,x+6,11,x+10,29,x-10,29)
            rect(x-10,31,x+10,34)
    sheet.paste(cell,(i*96,0))
sheet.save(out/"equipment.png")
