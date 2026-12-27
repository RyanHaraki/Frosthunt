"""Paint the six UV strips for the Manta shell. Green marks carry charge."""
from pathlib import Path
import numpy as np
from PIL import Image

rng = np.random.default_rng(56)
sheet = Image.new('RGB', (512,512))
v,u = np.mgrid[:64,:256]
x = (u-3)/250
y = abs((v-3)/58-.5)
def band(d,r):
    return np.clip(.5+(r-abs(d))*72,0,1)

for i in range(6):
    tone = np.array([(33,55,88),(33,51,79),(27,33,48),(124,75,32),(23,31,42),(56,242,181)][i])
    noise = rng.normal(0,5,x.shape)
    paint = tone*(.72+.44*np.cos(6*y))[:,:,None]+noise[:,:,None]
    def overlay(mask,colour):
        paint[:] += mask[:,:,None]*(colour-paint)
    def groove(d,width):
        overlay(band(d-.014,width+.007),[148,162,178])
        overlay(band(d,width),[16,14,37])
    if i<2:
        # Indigo at the spine, petrol-blue flank with one broken flowing line.
        line=y-.22+.055*np.sin(x*6+i)
        paint += (np.exp(-120*line**2)[:,:,None]*[2,33,26]
                  +np.exp(-180*(y-.08)**2)[:,:,None]*[21,8,36])
        paint += (4*np.sin(77*y+3*np.sin(10*x))+6*np.cos(x*19+44*y))[:,:,None]
        overlay(band(line,.01)*band(x-.37,.29),[62,137,150])
        overlay(band(y-.31,.088)*band(x-.31,.085),[19,22,29])
        overlay(band(y-.31,.027)*band(x-.31,.025),[176,81,30])
    if i==2:
        paint += (7*np.sin(19*y+x*2))[:,:,None]
        overlay(band(y,.033)*band(x-.46,.22),[16,19,23])
        for j in range(3):
            overlay(band(y,.017)*band(x-.34-.11*j,.031),[49,209,153])
    if i==3:
        overlay(band(np.sin(x*12),.62),[27,33,40])
    if i==4:
        groove(np.hypot(x-.5,y)-.34,.04)
    sheet.paste(Image.fromarray(np.clip(paint,0,255).astype('uint8')),(256*(i%2),64*(i//2)))
sheet.save(Path(__file__).resolve().parents[2]/'Frosthunt/weapons/manta.png')
