"""Bake the 4 km reserves. The terrain mesh, navigation and atlas share one height field."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt, zoom

root = Path(__file__).resolve().parents[2] / "Frosthunt/textures/maps"
rng = np.random.default_rng(632)
z,x = np.mgrid[-512:513,-512:513] * (4000/1024)
def noise(n):
    a = zoom(rng.standard_normal((n,n)), 1025/n)
    return a / a.std()

def ramp(t):
    t = np.clip(t,0,1)
    return t*t*(3-2*t)

def hill(x0,z0,w,h):
    return np.exp(-((x-x0)/w)**2-((z-z0)/h)**2)

def causeway(y, offset):
    # A dry, winding ridge crosses the channel without moving the banks.
    return np.maximum(y, 21.35 + .3*small - .21*np.maximum(0,abs(offset)-9))

def bake(key, y, forest, desert, snow, path):
    out = root / key
    out.mkdir(exist_ok=True, parents=True)
    y = np.clip(y, 11, 225)
    water = y < 20
    wet = ramp(1-distance_transform_edt(~water)/12)
    # Keep the hunter's crouched viewpoint above the water when wading.
    alt = np.rint(np.maximum(19.25,y)*200).astype('uint16')
    Image.fromarray(np.dstack([alt>>8,alt%256,wet*255]).astype('uint8')).save(out/'altitude.png')
    channels = np.clip(np.dstack([forest,desert,snow,path]),0,1)
    Image.fromarray(np.uint8(channels*255)).save(out/'zones.png')
    color = np.zeros((*x.shape,3))+[119,133,74]
    for i,tint in enumerate([[30,87,61],[183,112,62],[213,227,223],[229,198,128]]):
        color += (tint-color)*channels[:,:,i,None]
    dy,dx = np.gradient(gaussian_filter(y,1.8),4000/1024)
    shade = (1+.65*dx+.86*dy)/(1+dx*dx+dy*dy)**.5
    color *= np.clip(.52+.43*shade+.001*y+.04*small,.45,1.4)[:,:,None]
    color *= (1-.14*(y%14<1.3))[:,:,None]
    coast = ramp((22-y)/2)[:,:,None]
    color += (np.array([223,192,126])-color)*coast
    color[water] = np.array([26,84,103])+np.array([43,68,63])*np.exp((y[water,None]-20)/3)
    Image.fromarray(np.uint8(np.clip(color,0,255))).resize((768,768),Image.Resampling.LANCZOS).save(out/'atlas.png')
    print(key, "water", water.mean(), "high", (y>165).mean())

large,mid,small,fine = (noise(n) for n in [10,32,97,245])
rough = mid*3+small*.93+fine*.28
# Red Crown. A collapsed ring with three passes, a flooded vent and an eastern stair of mesas.
r = np.hypot(x+235,z+100)
a = np.arctan2(z+100,x+235)
rim = r-684-81*np.sin(4*a)-44*np.cos(7*a)-mid*16
passes = ramp((abs(np.sin(1.5*a+.32))-.03)/.31)
y = 43+10*large+rough+np.exp(-(rim/155)**2)*(22+passes*(90+35*np.sin(5*a)))
y -= 37*ramp((495-r+mid*18)/190)
y += 66*hill(-330,-155,93,123)
for cx,cz,w,h in [(925,-1200,345,440),(1450,-690,290,320),(1260,280,430,235),(-1370,1100,440,240),(-1050,-1320,157,205)]:
    y += 78*ramp((hill(cx,cz,w,h)+mid*.024-.29)/.35)
river = abs(z-1050-205*np.sin(x*.003)-60*np.cos(x*.009))
y = np.minimum(y,14+river*.18+rough*.6)
y = causeway(y,x-485-70*np.sin(z*.006))
path = ramp((13-abs(rim-245))/10)
bush = ramp((44-y)/18)
bake('crown',y,.42*bush,.87-.68*bush+.1*mid,0*x,path)
# Fern Delta. The river divides around a raised spine and rejoins in the south.
main = 190*np.sin(z*.0038)+65*np.cos(z*.008)
width = 790*ramp((z+1540)/920)*ramp((1640-z)/810)
channels = np.minimum(abs(x-main-width),abs(x-main+width))
marsh = np.minimum(channels,abs(z-210*np.sin(.004*x)+255)+.12*np.maximum(0,abs(x)-1330))
y = 26+large*2.1+rough*.62 + 46*hill(-1360,-1050,320,620)+39*hill(1500,750,330,510)
y += 55*hill(110,530,245,410)+24*hill(45,-745,210,145)
y = np.minimum(y,12+marsh*.135+rough*.54)
y -= ramp((z-1550+mid*54)/420)*11
for bank in [-860,630]:
    y = causeway(y,z-bank-85*np.sin(.004*x))
y = causeway(y,x+1110+142*np.sin(.004*z))
path = ramp((11-abs(x+1110+142*np.sin(.004*z)))/8)
bake('delta',y,.73+.18*mid+.12*small,0*x,0*x,path)
# White Fang. A forked fjord, a saddle between two horns and a chain of tarns.
arm = 720*ramp((700-z)/1450)
axis = 157*np.sin(z*.0032)+.09*z
inlet = np.minimum(abs(x-axis-arm),abs(x-axis+arm))
y = 51+large*13+rough*1.3+16*np.cos(.006*x+.002*z)
y += 147*hill(-250,-920,251,346)+152*hill(184,-1060,198,316)
y += 96*hill(-1450,470,313,790)+83*hill(1480,-350,312,1050)
y = np.minimum(y,12+np.maximum(0,inlet-75+mid*19)*.32+np.maximum(0,-z-1110)*.38+rough*.56)
for cx,cz in [(-1270,-1320),(1370,580),(1030,1090),(1530,1400)]:
    y=np.minimum(y,11+.086*np.hypot(x-cx,(z-cz)*1.55)+rough)
y = causeway(y,z+650+74*np.sin(.004*x))
path=ramp((14-abs(z+1490+90*np.sin(.005*x)))/11)
bake('fang',y,0*x,0*x,.45+.55*ramp((y+mid*6-24)/33),path)
