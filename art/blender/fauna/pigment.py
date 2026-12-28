"""Bake bilateral flank, limb and flight-surface markings into a diffuse atlas."""
import numpy as np

def pigment(species):
    rng=np.random.default_rng(['Runner','Frog','Fish','Glider','Skimmer','Lizard','Shorebird'].index(species)+74)
    y,x=np.mgrid[:512,:512]/511.
    def noise(w,h):
        grid=rng.standard_normal((h+1,w+1))
        u,v=x*w*.999,y*h*.999
        i,j=u.astype(int),v.astype(int)
        a,b=u-i,v-j
        return ((grid[j,i]*(1-a)+grid[j,i+1]*a)*(1-b)
                +(grid[j+1,i]*(1-a)+grid[j+1,i+1]*a)*b)
    def fade(v):return np.clip(v,0,1)
    def color(hexcode):return np.array(list(bytes.fromhex(hexcode)),float)
    def wash(base,shade,alpha):
        return base+(color(shade)-base)*fade(alpha)[...,None]
    grain=noise(490,490)
    scales=noise(175,210)
    cloud=noise(22,20)
    broken=noise(68,82)
    ripple=.018*cloud+.012*broken+.005*grain
    # Top two thirds wrap the animal from belly to back, nose to tail.
    u=(x-.02)/.96
    v=(y-.38)/.60
    t=v+ripple
    def band(mid,w,soft=.02):return fade((w-abs(t-mid))/soft)
    def spot(a,b,w,h):
        return fade((1-((u-a)/w)**2-((v-b)/h)**2)*4)
    back,side,belly={
        'Lizard':('222520','736445','c19958'),
        'Shorebird':('272320','9a8776','e7d7bd'),
        'Runner':('473927','b68d58','e3c798'),
        'Frog':('54532b','8e8645','decda4'),
        'Glider':('39302a','91603e','e2cdab'),
        'Fish':('243932','899781','e0d9b9'),
        'Skimmer':('202826','4b7463','b7a669')}[species]
    hide=wash(color(side),belly,(.41-t)*6)
    hide=wash(hide,back,(t-.51)*2.2)
    if species=='Lizard':
        hide=wash(hide,'302921',fade(np.sin(78*u+3*t+cloud*.47)*3)*fade(4*t-1))
        hide=wash(hide,'ef9d36',band(.63+.046*np.sin(u*36),.052))
        hide=wash(hide,'bb4223',spot(.17,.39,.079,.23))
    elif species=='Shorebird':
        hide=wash(hide,'f5e5bf',band(.71,.14)*fade((.38-u)*20))
        hide=wash(hide,'211a15',band(.57,.078)*fade((.33-u)*28))
    elif species=='Runner':
        # Interrupted ochre bars, buff streaks on the shoulders and a dark eye mask.
        wave=np.sin(80*u+2*np.sin(23*u)+v*2.6+cloud*.29+broken*.18)
        hide=wash(hide,'372f23',(wave-.26)*3*fade((t-.51+.12*np.sin(37*u))*9))
        hide=wash(hide,'e0c593',band(.51+.065*np.sin(9*u),.039)*fade(.48+broken)*fade((u-.11)*12))
        hide=wash(hide,'cdb282',band(.83,.028)*.76)
        hide=wash(hide,'3b2b21',band(.55,.079)*fade((.20-u)*14))
        hide=wash(hide,'e2c597',band(.685,.027)*fade((.16-u)*30))
        hide=wash(hide,'292119',spot(.084,.57,.024,.087)+spot(.024,.565,.007,.032))
        hide=wash(hide,'36251e',fade((.011-abs(v-.398-.045*np.cos(u*36)))*170)*fade((.108-u)*110))
        hide=wash(hide,'544130',(.033-u)*60)
        # Dun flecking and short, swept streaks on the shoulder.
        down=noise(86,240)
        hide=wash(hide,'ebd5aa',fade((down-.48)*1.8)*fade((.19-abs(u-.32))*16)*band(.56,.23,.08))
        hide=wash(hide,'4d3526',fade((-down-.7)*1.7)*band(.61,.185,.11))
        hide=wash(hide,'cf904d',spot(.093,.64,.039,.066)*.55)
    elif species=='Frog':
        hide=wash(hide,'302d1b',(cloud+.32*broken-.12)*3*fade((v-.29)*10))
        hide=wash(hide,'252016',band(.52+.04*np.cos(u*10),.102)*fade((.64-u)*4))
        hide=wash(hide,'d6b260',band(.714+.041*np.sin(u*8),.036))
        hide=wash(hide,'dac792',band(.37,.038)*fade((.52-u)*7))
        hide=wash(hide,'342c21',band(.33,.019,.01)*fade((.43-u)*10))
    elif species=='Fish':
        hide=wash(hide,'26382e',band(.51,.043)*.8)
        hide=wash(hide,'372e1c',fade((np.cos(69*u+2*np.sin(v*18))+.3*broken-.45)*3)*fade((t-.51)*6))
        hide=wash(hide,'c7b873',band(.46,.017,.01))
        hide=wash(hide,'253528',band(.39,.018,.012)*fade((.23-u)*24)+spot(.225,.562,.032,.078))
        hide=wash(hide,'ddd3ab',fade((np.cos(u*290+v*122)+np.cos(u*290-v*122)-1)*.43)*fade((u-.28)*12))
    elif species=='Glider':
        hide=wash(hide,'30251c',band(.57,.085)*fade((.62-u)*9))
        hide=wash(hide,'c69052',band(.68,.035))
        hide=wash(hide,'544531',(.36-u)*40)
        hide=wash(hide,'251d19',band(.42,.019,.009)*fade((.42-u)*30))
        hide=wash(hide,'b38256',fade((broken-.5)*2)*fade((t-.66)*8))
    else:
        hide=wash(hide,'141e19',band(.57,.054)+band(.77,.06))
        hide=wash(hide,'98b99b',band(.69,.035))
    # Lower band for tendons, scaled legs, iris and beak.
    detail=wash(np.full_like(hide,214.),'917558',fade(cloud*.41+broken*.24))
    detail=wash(detail,'544330',fade((np.sin(y*121+x*11+cloud)+broken*.45-.86)*.9))
    # Membranes taper from a dark leading edge to stained translucent-looking tips.
    a=(y-.175)/.175
    vein=np.abs(np.sin(34*x+3*a+2*np.sin(5*x)+broken*.09))
    wing=wash(color('876648'),'d7b883',np.sin(np.pi*fade(a)))
    wing=wash(wing,'443427',fade((.23-vein)*5)*.63+fade((x-.72)*4)+fade((.17-a)*6))
    if species=='Skimmer':
        wing=wash(color('afa98a'),'413826',fade((.19-vein)*6)+fade((.1-np.abs(np.sin(19*a+3*x)))*10))
        wing=wash(wing,'553a23',fade((x-.78)*20)*fade((.3-a)*20))
    atlas=np.where((y>.364)[...,None],hide,np.where((y>.162)[...,None],wing,detail))
    return np.clip(atlas*(1+.14*cloud[...,None]+.145*broken[...,None]+.13*scales[...,None]+.075*grain[...,None]),4,255)/255
