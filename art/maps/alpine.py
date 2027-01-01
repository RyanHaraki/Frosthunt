"""Bake one continuous ring of layered, painted peaks for the lake and sky."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

W,H=3072,448
rng=np.random.default_rng(361)
x=np.arange(W)/W
y=np.arange(H)[:,None]

def field(u,v,n,m):
    a,b=np.broadcast_arrays(u*n,v*m)
    return map_coordinates(rng.standard_normal((m,n)),[b,a],mode='grid-wrap',order=1)

def blend(a,b,t):
    return a+np.clip(t,0,1)[...,None]*(np.array(b)-a)

# Soft cloud streaks around the whole circumference.
h=y/H
cloud=field(x,h+.052*np.sin(10*np.pi*x),18,20)+.36*field(x,h,54,45)
image=blend(np.array([117,144,192]),[253,190,163],h*2.25+.08*cloud)
image=blend(image,[245,204,195],(cloud-.15)*.24*np.sin(h*5.))
# Walk from the back ridge to the near foothills. The angular coordinate
# wraps before interpolation so both sides of the panorama share slopes.
# Alpha is the fraction of open sky, independent of the snow colour.
skyline=np.full(W,H)
def ridge(line,relief,dark,snow,haze):
    t=np.arange(160)[:,None]/160
    heights=np.zeros((len(t),W))
    for scale,weight in [(8,.37),(23,.31),(43,.21),(97,.09),(168,.033)]:
        heights+=weight*field(x+.026*t+.002*np.sin(t*16+x*132*np.pi),t*.24+.007*np.sin(122*np.pi*x),scale,scale//3+2)
    peaks=line+relief*(heights*1.27-2.85*(t-.3)**2)
    np.minimum(skyline,H*.75-peaks.max(axis=0),out=skyline,casting="unsafe")
    across=(np.roll(peaks,1,1)-np.roll(peaks,-1,1))*.5
    slope=-np.gradient(peaks,axis=0)*1.6
    lit=(.65*across+.76)/(1+across**2+slope**2)**.5
    sun=np.round(np.clip(lit,0,1)*5)/5
    shade=blend(np.array(dark),snow,sun*.36)
    cap=(peaks-line)/relief+.25-.34*abs(across)+lit*.35
    paint=blend(shade,blend(np.array(haze),snow,sun),np.round(np.clip(cap,0,1)*3)/3)
    paint=blend(paint,haze,(-peaks+line+relief)*.006)
    # Rasterize the visible strips with a wash of haze at the foot.
    columns=np.arange(W)
    # Cover the largest vertical gap between samples.
    step=1+int(np.ceil(abs(np.diff(peaks,axis=0)).max()))
    for row,color in zip(peaks,paint):
        top=np.clip((H*.75-row).astype(int),0,H-1)
        for dy in range(step):
            image[np.minimum(top+dy,H-1),columns]=color
    floor=(H*.75-peaks[-1]).astype(int)
    image[:]=blend(image,haze,(y-floor+8)/8)

ridge(141,83,[100,112,149],[246,208,195],[163,165,194])
ridge(115,88,[65,82,119],[231,199,185],[139,151,180])
ridge(69,49,[64,80,106],[152,157,178],[140,150,178])
image=blend(image,[141,151,176],(h-.56)*6)
image=gaussian_filter(image,(.72,.72,0),mode='wrap')
sky=gaussian_filter((y<skyline).astype(float),(.72,.72),mode=('nearest','wrap'))
Image.fromarray(np.dstack((image,255*sky)).astype('uint8')).save(Path(__file__).resolve().parents[2]/'Frosthunt/textures/maps/frontier/alpine.png')
