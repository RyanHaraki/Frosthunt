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
    tone = np.array([(173,155,116),(56,59,54),(36,42,40),(152,72,31),(23,31,42),(56,242,181)][i])
    noise = rng.normal(0,5,x.shape)
    paint = tone*(.72+.44*np.cos(6*y))[:,:,None]+noise[:,:,None]
    def overlay(mask,colour):
        paint[:] += mask[:,:,None]*(colour-paint)
    def groove(d,width):
        overlay(band(d-.014,width+.007),[148,162,178])
        overlay(band(d,width),[16,14,37])
    if i==0:
        paint+= (10*np.cos(27*y)+4*np.sin(x*26+y*8))[:,:,None]
        overlay(band(x-.67,.088),[164,67,25])
        overlay(band(x-.54,.012),[82,46,27])
        groove(x-.84,.009)
        groove(y-.19,.012)
        for j in range(3):
            groove(x-.18-j*.04+.24*y,.011*band(y-.137,.036))
        overlay(band(y-.24,.038)*band(x-.4,.11),[36,42,39])
        overlay(band(y-.24,.01)*band(x-.4,.072),[68,221,154])
    if i==1:
        paint += (16*np.sin(y*13)+6*np.cos(15*x))[:,:,None]
        overlay(band(x-.085,.03),[159,144,104])
    if i==2:
        paint += (7*np.sin(19*y+x*2))[:,:,None]
        overlay(band(y,.033)*band(x-.46,.22),[16,19,23])
        for j in range(3):
            overlay(band(y,.017)*band(x-.34-.11*j,.031),[49,209,153])
    if i==3:
        paint += (13*np.cos(20*y)+6*np.sin(9*x))[:,:,None]
    if i==4:
        paint += (5*np.cos(58*y)+3*np.sin(31*x))[:,:,None]
        overlay(band(y-.27,.015),[65,65,55])
    sheet.paste(Image.fromarray(np.clip(paint,0,255).astype('uint8')),(256*(i%2),64*(i//2)))
sheet.save(Path(__file__).resolve().parents[2]/'Frosthunt/weapons/manta.png')
