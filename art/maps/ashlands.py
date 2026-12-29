"""Ashlands island, 3000 metres across. Water datum is 20 metres."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, zoom
out=Path(__file__).resolve().parents[2]/'Frosthunt/textures/maps/ashlands'
out.mkdir(exist_ok=True)
rng=np.random.default_rng(481)
cell=3000/1024
z,x=np.mgrid[-512:513,-512:513]*cell
def smooth(v):
    t=np.clip(v,0,1)
    return t*t*(3-2*t)
def noise(n):
    return zoom(rng.normal(size=(n,n)),1025/n)
def dist(a,b):
    return np.hypot(x-a,z-b)
wide,rock,grit=noise(12),noise(42),noise(245)
r=dist(0,-390)
coast=1380-dist(0,0)+wide*72+rock*18
cone=np.exp(-(r/448)**2)
y=49+14*wide+6*rock+1.2*grit+166*cone+18*np.cos(np.arctan2(x,z+390)*13)*cone*smooth((r-40)/120)
y-=116*smooth((208-r+rock*16)/113)
y=np.maximum(24+grit,y)
y+=(19.35+.101*np.maximum(0,coast)+.22*grit-y)*smooth((290-coast)/188)
y-=smooth(-coast/45)*5
basin=dist(-662,639)
steps=dist(657,-545)
y+=(34+grit*.1-y)*smooth((365-basin+rock*15)/130)
y+=(21+grit*.65-y)*smooth((280-steps)/185)
for a,b in [(657,-545),(685,-508),(611,-532),(685,-596)]:
    y+=(19.47-y)*smooth((22+grit*2-dist(a,b))/9)
y+=(21.4+grit*.34-y)*smooth((228-dist(740,557))/157)
y+=(19.27-y)*smooth((32+grit*2-dist(740,557))/9)
# A coastal inlet faces the ship's lowered bow ramp.
y+=(19.4+np.clip((1105-z)*.086,0,8)-y)*smooth((184-abs(x+340))/108)*smooth((z-960)/102)
chart=Image.new('L',(1025,1025))
for path in [[(-340,1090),(-441,884),(-662,639),(-784,326),(-889,-180),(-669,-454),(-580,-771),(-191,-908),(96,-845),(384,-683),(657,-545),(778,-282),(637,43),(830,300),(740,557),(447,690),(40,701),(-340,1090)],
 [(-662,639),(-420,447),(-125,365),(243,321),(637,43)],[(-889,-180),(-488,131),(-125,365)],[(740,557),(452,401),(243,321),(182,57),(96,-24),(0,-99)]]:
    ImageDraw.Draw(chart).line([(round(512+a/cell),round(512+b/cell)) for a,b in path],fill=1)
road=distance_transform_edt(np.array(chart)==0)*cell
y+=(gaussian_filter(y,4)-y)*smooth((14-road)/10)
clear=smooth((9-road)/6)*.8
def pad(a,b,h,w,d,fade=30):
    global y,clear
    delta=np.maximum(abs(x-a)-w,abs(z-b)-d)
    y+=(h-y)*smooth(1-delta/fade)
    clear=np.maximum(clear,smooth(1-delta/10))
pad(-340,1090,20.38,32,29,18)
y+=(19.43-y)*smooth((z-1100)/12)*smooth((47-abs(x+340))/12)
pad(-889,-180,54,34,38)
pad(-662,639,34,34,36)
pad(657,-545,20.92,34,27)
y+=(19.35-y)*smooth((14-abs(z+545))/5)*smooth((32-abs(x-657))/8)
pad(740,529,20.78,30,6)
y+=(19.36-y)*smooth((17-abs(x-736))/5)*smooth((z-526)/4)*smooth((554-z)/7)
# A perched spring feeds a winding creek above the two waterfall ledges.
# Match the 2.93 m grid at the crest and toe. The bed is walkable upstream.
up=521.15-z
axis=734+7*np.sin(up*.087)*smooth(up/22)
width=3.35+1.5*smooth(up/23)+7.5*np.exp(-((up-83)/12)**2)
edge=np.maximum(abs(x-axis)-width,np.maximum(0,up-91)*1.25-1.5)
level=33.76+.034*np.maximum(0,up)
bank=smooth((edge+1.2)/5)
bed=level-.68+bank*(2.6+1.1*grit)+smooth((edge-6)/9)*(2.3+rock*1.7)
# Erosion cuts two uneven spurs into the pool. Preserve both spill lips.
flank=smooth((abs(x-735)-6)/9)*smooth((z-509)/11)
reach=flank*(4+4.7*np.sin(x*.29)+1.6*np.sin(x*.73)+2.3*grit)
bed+=flank*(2.4*np.sin(x*.46+z*.19)+1.1*np.cos(z*.71+x*.62))
shelf=smooth((z-521.48-reach*.43)/(2.93+flank*4))
bed+=shelf*(28.54-.11*(x-736)-bed)
slope=1-smooth((z-524.41-reach)/(2.93+flank*5))
ridge=slope*smooth((66-abs(x-axis)+rock*7+flank*grit*4)/45)*smooth((116-up)/18)
y+=(bed-y)*ridge
clear=np.maximum(clear,smooth((edge*-1+6)/4)*smooth((105-up)/8)*smooth((up+6)/4))
creek=(edge<0)&(up>0)&(up<93)&(y<level)
pad(637,43,52,36,34,74)
pad(-580,-771,70,32,50,68)
# A continuous crest above the inner scarp. Match Valley.crater_radius.
angle=np.arctan2(z+390,x)
rim=r-(192+7*np.sin(3*angle)+4*np.sin(7*angle))
crest=186+6*np.sin(5*angle)+3*np.cos(11*angle)+1.2*grit
crest-=.26*np.maximum(0,rim)+47*smooth((-rim-1)/22)
y+=(crest-y)*smooth((rim+48)/23)*smooth((61-rim)/44)
# Leave the lip and an approach from the west side of Rim Station clear.
clear=np.maximum(clear,smooth((17-abs(rim-6))/6))
clear=np.maximum(clear,smooth((14-abs(x+42))/6)*smooth((z+225)/16)*smooth((-78-z)/12))
pad(0,-99,137,27,45,60)
forest=np.clip(.21+wide*.15+.89*smooth((500-dist(740,557))/320)+.35*smooth((420-dist(-889,-180))/254)-cone,.02,1)
dry=np.clip(.81-forest*.88+rock*.1,.025,.99)
wet=smooth(1-distance_transform_edt((y>=20)&~creek)/9)
alt=np.uint16(np.clip(y,11,310)*200)
Image.fromarray(np.uint8(np.dstack([alt>>8,alt%256,wet*255]))).save(out/'altitude.png')
Image.fromarray(np.uint8(np.dstack([forest,dry,0*x,clear])*255)).save(out/'zones.png')
dz,dx=np.gradient(gaussian_filter(y,1.6),cell)
color=np.array([158,91,63])+forest[:,:,None]*[-101,17,-12]
for mask,tint in [(cone,[61,47,44]),(smooth((221-steps)/144),[198,157,61]),(smooth((326-basin)/114),[191,127,85]),(smooth((8-road)/6),[234,179,105]),((y<20)|creek,[47,90,99])]:
    color+=(tint-color)*mask[:,:,None]
color[rim<0]*=[.64,.43,.38]
color*=np.clip(.99+.74*dx+.64*dz+.032*grit-.21*(y%10<.81),.48,1.42)[:,:,None]
Image.fromarray(np.uint8(color.clip(0,255))).resize((768,768),Image.Resampling.LANCZOS).save(out/'atlas.png')
