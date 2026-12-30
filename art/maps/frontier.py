"""Frozen Frontier. Metres from the centre of the tablet, north is -Z."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import zoom, gaussian_filter, distance_transform_edt

out=Path(__file__).resolve().parents[2]/'Frosthunt/textures/maps/frontier'
out.mkdir(exist_ok=True)
rng=np.random.default_rng(604)
cell=2000/1024
z,x=np.mgrid[-512:513,-512:513]*cell
def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)
def noise(n):return zoom(rng.normal(size=(n,n)),1025/n)
def dist(a,b):return np.hypot(x-a,z-b)
wide,rock,grit=noise(14),noise(54),noise(334)
edge=smooth((np.maximum(abs(x),abs(z))-730)/255)
high=smooth((-z+wide*55)/620)
steppe=smooth((470-dist(530,485)+rock*20)/215)
y=54+wide*11+rock*4+grit*.58+high*(58+rock*7)+edge*(98+wide*27)
y+=(42+wide*4+rock*1.5+grit*.22-y)*steppe
chart=Image.new('L',x.shape)
for trail in [[(0,187),(-190,235),(-310,122),(-605,174),(-579,178),(-567,135),(-550,-245),(-550,-280),(-518,-280),(-210,-365),(-140,-655),(190,-596),(555,-660),(633,-420),(498,-294),(422,-294),(307,-24),(340,280),(530,485),(190,575),(-190,530),(-190,235)],[(0,187),(128,48),(307,-24)],[(128,48),(-210,-365)]]:
    ImageDraw.Draw(chart).line([(round(512+a/cell),round(512+b/cell)) for a,b in trail],fill=1)
road=distance_transform_edt(np.array(chart)==0)*cell
y+=(gaussian_filter(y,5)-y)*smooth((14-road)/10)
clear=smooth((8-road)/6)
def blend(value,weight):
    global y
    y+=(value-y)*weight
def pad(a,b,h,w,d,fade=66):
    global clear
    delta=np.maximum(abs(x-a)-w,abs(z-b)-d)
    blend(h,smooth(1-delta/fade))
    clear=np.maximum(clear,smooth(1-delta/9))
lake=np.hypot(x*.81,z-335)-122+rock*6+grit*1.3
blend(34+np.maximum(lake,0)*.12,smooth((88-lake)/65))
clear=np.maximum(clear,smooth((6-lake)/6))
pad(0,187,36,13,13,26)
pad(-106,417,34,15,10,21)
pad(-550,-280,88,23,37)
pad(-605,166,58,22,17)
# An eroded exposure in a long moraine. The banks curl around the dig.
u,v=x+605,z-166
lip=.016*np.minimum(abs(u),19)**2-.61+.36*np.sin(u*.72)
wrap=smooth((abs(u)-11)/15)
cut=smooth((lip-v-1.45+wrap*(10+2*rock))/(6.1+wrap*15))
mass=smooth((59-abs(u+.23*v+2*rock))/36)*smooth((v+80)/57)*smooth((27-v)/21)
y+=cut*mass*(17+.095*u+2*rock+.42*grit+3*np.sin((v+7)*.11+u*.07))
clear=np.maximum(clear,smooth((6-abs(u))/3)*smooth((v+62)/8))

# Snow shoulders rise on both sides of the glacier. Leave three valley
# floors at 88 m for the main passage and the shorter eastern branch.
u,v=x+550,z+280
span=np.hypot((u+6+4*rock)/76,v/89)
ridge=smooth((1-span)/.67)
exit_flare=smooth((abs(v)-31)/29)
throat=smooth((abs(u)-11.7-exit_flare*(6+2*rock))/(8+18*exit_flare))
branch_flare=smooth((u-23)/24)
branch=smooth((abs(v)-5-branch_flare*(7+2*rock))/(8+17*branch_flare))
mass=ridge*throat*np.where(u>0,branch,1.)
y+=mass*(24+5*smooth((abs(v)-14)/15)+4*np.sin(.18*v+.09*u)+2.7*rock+.54*grit)
clear=np.maximum(clear,smooth((32-abs(u))/9)*smooth((46-abs(v))/10))
clear=np.maximum(clear,smooth((9-abs(v))/4)*smooth((54-u)/8)*smooth(u/8))
pad(555,-660,131,26,21)
pad(530,485,42,34,22,26)
# A flagged shelf with a rising west wall and an exposed east edge.
bend=x+140+14*np.sin((z+655)*.033)
blend(120+smooth((-bend-5)/19)*(51+rock*13)-smooth((bend-6)/26)*44+grit*.28,
      smooth((91-abs(bend))/38)*smooth((124-abs(z+655))/48))
pad(-140,-655,120,7,7,9)
clear=np.maximum(clear,smooth((11-abs(bend))/4)*smooth((100-abs(z+655))/15))
# Perched frozen river, 40 m drop, then a ravine cut through both abutments.
u=x-460
axis=u-7*np.sin((z+326)*.052)*smooth((-326-z)/22)
bank=smooth((abs(axis)-10+grit)/7)
crest=100+bank*(6+rock*2)+np.maximum(0,-326-z)*.055
flank=smooth((abs(z+294)-3)/14)
lower=60+smooth((abs(u)-8+(2*np.sin(z*.27)+grit)*flank)/8)*20
lower+=flank*smooth((abs(u)-11)/8)*(grit*1.22+3*np.sin(u*.41)+2*np.cos(z*.39))
cross=smooth((18-abs(z+294))/9)*smooth((34-abs(u))/10)
lower+=smooth((abs(u)-17)/17)*(rock*3+grit)*(1-cross)
scarp=smooth((abs(u)-9)/9)*(4*np.sin(u*.34)+1.7*grit)
blend(crest+(lower-crest)*smooth((z+326-scarp)/5),smooth((88-abs(u))/46)*smooth((z+442)/41)*smooth((-192-z)/49))
clear=np.maximum(clear,smooth((22-abs(axis))/7)*smooth((z+430)/22)*smooth((-216-z)/24),)
# Keep the approaches clear while allowing stands of spruce above the gorge.
clear*=1-smooth((11-abs(u-23))/4)*smooth((z+318)/6)*smooth((-299-z)/4)
clear=np.maximum(clear,smooth((13-dist(482,-285))/6))
forest=np.clip((.7+.22*wide+.14*rock)*(1-steppe)*(1-smooth((y-84)/40)),0,1)
ice=np.maximum(smooth((2-lake)/5),smooth((11-abs(axis))/3)*smooth((z+426)/20)*smooth((-216-z)/24))
alt=np.uint16(np.clip(y,26,310)*200)
Image.fromarray(np.uint8(np.dstack([alt>>8,alt%256,ice*255]))).save(out/'altitude.png')
Image.fromarray(np.uint8(np.dstack([forest,steppe,1-steppe,clear])*255)).save(out/'zones.png')
dz,dx=np.gradient(gaussian_filter(y,1.6),cell)
color=np.array([206,220,237])+forest[:,:,None]*[-121,-105,-107]
for mask,tint in [(steppe,[198,160,99]),(smooth((6-road)/5),[247,223,179]),(ice,[66,137,181])]:
    color+=(tint-color)*mask[:,:,None]
color*=np.clip(.96+.64*dx+.57*dz+.03*grit-.18*(y%10<.82),.45,1.42)[:,:,None]
Image.fromarray(np.uint8(color.clip(0,255))).resize((768,768),Image.Resampling.LANCZOS).save(out/'atlas.png')
