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
