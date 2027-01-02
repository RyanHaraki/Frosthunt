"""Blackwater Basin. Coordinates in metres east/south, centred on the reserve."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, zoom

out = Path(__file__).resolve().parents[2]/'Frosthunt/textures/maps/blackwater'
out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(6601)
cell=1600/1024
z,x=np.mgrid[-512:513,-512:513]*cell
def smooth(v):
    t=np.clip(v,0,1)
    return t*t*(3-2*t)
def hill(a,b,w,d):
    return np.exp(-((x-a)/w)**2-((z-b)/d)**2)
def noise(n):
    v=zoom(rng.normal(size=(n,n)),1025/n)
    return v/v.std()
def distance(paths):
    im=Image.new('L',(1025,1025))
    for path in paths:
        ImageDraw.Draw(im).line([(round(512+a/cell),round(512+b/cell)) for a,b in path],fill=255)
    return distance_transform_edt(np.array(im)==0)*cell
coarse,knolls,rough,grain=[noise(n) for n in (10,35,100,320)]
# Exposed western ridge, limestone rim and protected eastern nesting shelf.
marsh=smooth((x*.71+z-224+coarse*66+knolls*21)/152)
low=20.22+coarse*.58+knolls*.67+rough*.25+grain*.043
upland=30+7*coarse+3*knolls+rough*.84+grain*.13
upland+=60*hill(-650,-455,440,590)+29*hill(560,-530,350,285)
upland+=52*smooth((-z-568+knolls*21+coarse*58)/204)
upland+=48*smooth((np.maximum(abs(x),abs(z))-727+knolls*13)/81)
upland+=32*hill(-506,364,93,216)+26*hill(290,-240,77,130)
y=np.maximum(low+.86,upland)*(1-marsh)+low*marsh
river=33*np.sin((z+600)*.016)+26*np.sin(z*.008)-8
for b in [-380,80,300]:
    river*=smooth((abs(z-b)-9)/48)
channel=abs(x-river)
# Incised valley widens below the falls. Water plane is at 20 m.
bed=19.32+.115*np.maximum(0,channel-5)+.0018*np.maximum(0,channel-42)**2
y=np.minimum(y,bed+smooth((channel-12)/60)*(rough+knolls*2)+74*smooth((-z-607)/42))
braid=np.minimum(abs(z-384+.62*x+42*np.sin(x*.017)),abs(z-692+.37*x+52*np.sin(x*.025)))
y=np.minimum(y,19.3+.095*np.maximum(0,braid-7)+smooth(-x/130)*90+smooth((z-704)/96)*50)
y+=8*smooth((np.maximum(abs(x),abs(z))-768)/32)
road=distance([[(-570,-55),(-561,-8),(-465,54),(-438,139),(-345,188),(-283,216),(-240,318),(-154,395),(-96,471),(-20,510)]])
flood=distance([[(-20,510),(77,532),(216,511),(340,557),(450,525),(620,575)]])
paths=distance([[(-570,-55),(-588,122),(-655,326),(-632,498),(-485,566),(-337,562),(-239,489),(-125,529),(-20,510)],
    [(-455,92),(-288,40),(-194,61),(0,80),(42,80),(256,-103),(432,-199),(482,-411),(620,-470)],
    [(-194,61),(-238,-249),(-336,-424),(-464,-508)], [(-336,-424),(-192,-519),(0,-580),(202,-439),(362,-375),(482,-411)],
    [(-238,-249),(-87,-380),(0,-380),(202,-439)],[(42,80),(102,171),(0,300),(-60,430),(-20,510)]])
for dist,width in [(road,6),(paths,3)]:
    y+=(gaussian_filter(y,3)-y)*smooth((width+4-dist)/5)*.82
y+=np.maximum(0,20.75-y)*smooth((7-road)/4)
y+=(19.83-y)*smooth((6-flood)/4)
clear=np.zeros_like(y)
def pad(a,b,w,d,height,fade):
    global y,clear
    gap=np.maximum(abs(x-a)-w,abs(z-b)-d)
    y+=(height-y)*smooth(1-gap/fade)
    clear=np.maximum(clear,smooth(1-gap/6))
pad(-570,-55,18,26,60,80)
pad(-632,498,16,12,28,48)
pad(620,-470,23,18,49,44)
pad(42,80,14,17,24,18)
pad(-20,510,13,10,20.65,6)
y+=(19.48-y)*smooth((x-3)/10)*smooth((47-x)/8)*smooth((17-abs(z-516))/8)
# Flood around the pier, leaving landings at both ends of the south jetty.
y+=(19.36-y)*smooth((22-abs(x+20))/5)*smooth((12-abs(z-511))/3)*smooth((z-512)/3)
pad(-20,526,3,1.6,20.65,4)
pad(-29,516,5,2,20.65,4)
# Keep soil beneath the jetty. The boardwalk ends at a dry landing.
y=np.minimum(y,20.51+220*smooth((abs(z-516)-2.6)/4)+220*smooth((abs(x+20)-11)/5))
y=np.minimum(y,20.51+220*smooth((abs(z-524)-3)/5)+220*smooth((abs(x+20)-3)/5))
pad(50,516,4,3,20.31,4)
y+=(20.31+.15*np.clip(x-50,0,10)-y)*smooth((x-41)/4)*smooth((65-x)/8)*smooth((7-abs(z-516))/4)
# Sump below the pump house and clear approaches for both entrances.
y+=(19.35-y)*smooth((4.1-abs(x+19.45))/1.7)*smooth((5.4-abs(z-509.5))/2.1)
pad(-464,-508,23,25,78,35)
y-=.61*smooth((1.-np.hypot((x+464)/6.,(z+525)/6.8))/.43)
pad(620,575,26,13,20.87,18)
for b in [-380,80,300]:
    pad(0,b,21,5,20.31,14)
    y+=(19.32-y)*smooth((11-abs(x))/3)*smooth((12-abs(z-b))/6)
pool=np.hypot(x-3,(z+580)*.78)+rough*1.7
y+=(19.26-y)*smooth((29-pool)/8)
clear=np.maximum(clear,smooth((29-pool)/7))
pad(19,-598,12,9,20.64,5)
# Bring the bank forward into the back of the rock shelf.
ridge=14.8*smooth((46-abs(x))/16)*smooth((-z-610)/8)
y=np.maximum(y,19.25+ridge)
# Ease the approach to the moss cap without raising the cave floor.
crest=smooth((42-abs(x))/14)*smooth((-z-614)/4)*smooth((z+641)/10)
y+=(np.maximum(34.05,gaussian_filter(y,2.3))-y)*crest
# Bed below grade behind the lab and a ramp at its eastern end.
basement=np.maximum(abs(x+571)-9,abs(z+72)-5.8)
y-=3.9*smooth(1-basement/4)
trench=smooth((5-abs(x+571))/2)
y+=(60-3.9*smooth((-z-58)/9)-y)*trench*smooth((z+70)/2)*smooth((-z-53)/3)
clear=np.maximum(clear,smooth((8-abs(x+571))/3)*smooth((z+85)/4)*smooth((-z-53)/3))
# Broad scour pools on the outside bends. Leave the approaches to every
# bridge shallow, including a ford on each side. Anchor the channel to the
# existing river so the two tributaries and the southern marsh stay walkable.
reach=smooth((z+351)/35)*smooth((270-z)/35)*smooth((abs(z-80)-29)/35)
bend=hill(-45,-230,39,50)+hill(6,-100,40,53)+hill(20,190,42,46)
width=10+13*bend+rough*.47
cut=(2.85+1.87*bend)*smooth((width-channel)/(width*.76))
y=np.maximum(y,19.25)-reach*cut
water=y<20
wet=smooth(1-distance_transform_edt(~water)/8)
alt=np.rint(np.clip(y,0,220)*200).astype('uint16')
Image.fromarray(np.dstack([alt>>8,alt%256,wet*255]).astype('uint8')).save(out/'altitude.png')
forest=np.clip(.87+knolls*.13+rough*.07-.62*marsh-.38*hill(200,-125,206,167),.12,1)
path=np.maximum.reduce([smooth((6-road)/3),.54*smooth((3.5-paths)/2.8),.68*smooth((4-flood)/2),clear])
Image.fromarray(np.uint8(np.dstack([forest,.14*marsh,0*x,path])*255)).save(out/'zones.png')
# Survey chart. Hide buildings, dens and side trails.
slope_z,slope_x=np.gradient(gaussian_filter(y,1.7),cell)
color=np.array([141,145,81])+forest[:,:,None]*[-104,-72,-35]
color*=np.clip(.98+.7*slope_x+.63*slope_z+grain*.035,.51,1.35)[:,:,None]
color*=1-.21*(y%10<.72)[:,:,None]
for mask,tint in [(wet*.55,[150,134,78]),(water,[53,109,110]),(smooth((19-y)/3),[28,70,81]),(smooth((4-road)/2),[197,149,79])]:
    color+=(tint-color)*mask[:,:,None]
Image.fromarray(color.clip(0,255).astype('uint8')).resize((768,768),Image.Resampling.LANCZOS).save(out/'atlas.png')
print('water fraction',water.mean())
