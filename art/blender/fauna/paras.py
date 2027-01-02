"""Bake bilateral Parasaurolophus pigment and wrinkle fields in bind space."""
from pathlib import Path

import numpy as np
from PIL import Image

rng = np.random.default_rng(26291)
out = Path(__file__).resolve().parents[3] / "Frosthunt/models/paras"
out.mkdir(exist_ok=True, parents=True)


def color(code):
    return np.array(list(bytes.fromhex(code)), np.float32)


def blend(c, paint, m):
    return c + (color(paint) - c) * np.clip(m, 0, 1)[..., None]


def smooth(lo, hi, v):
    f = np.clip((v-lo)/(hi-lo), 0, 1)
    return f*f*(3.-2.*f)


def sheet(section, width, left, right, bottom, top):
    y, z = np.mgrid[:512, :width].astype(np.float32)
    z = left+(right-left)*(z+.5)/width
    y = bottom+(top-bottom)*(y+.5)/512

    def noise(n):
        field = rng.standard_normal((n, n*width//512)).astype(np.float32)
        return np.asarray(Image.fromarray(field).resize((width, 512), Image.Resampling.BICUBIC))

    broad, medium, bits, grit = [noise(n) for n in (13, 39, 139, 410)]
    wear = .024*broad + .015*medium + .008*bits + .003*grit
    texture = .066*broad+.071*medium+.067*bits+.052*grit

    def oval(cz, cy, rz, ry, slope=0.):
        return np.exp(-((z-cz)/rz)**2-((y-cy-(z-cz)*slope)/ry)**2)

    def fold(d, w):
        return .13*np.exp(-((d+w)/w)**2)-.24*np.exp(-(d/w)**2)

    if section == "face":
        # A smoky cheek stripe sweeps from the nostril to the back of the head.
        u = z+3.006
        v = y-(2.78+.23*u-.26*u*u)+.11*wear
        c = blend(color("d9bd87"), "b7773f", smooth(-.225, -.11, v))
        c = blend(c, "303329", smooth(-.143, -.054, v)*smooth(.136, .061, v))
        c = blend(c, "202823", oval(-3.006,2.795,.21,.09))
        eyebrow = smooth(-3.55,-3.18,z)*smooth(-2.56,-2.97,z)
        c = blend(c, "e9c887", smooth(.043,.008,abs(v-.098))*eyebrow)
        c = blend(c, "332619", smooth(.20, .10, abs(z+3.65)))
        c = blend(c, "8f3c22", smooth(2.844, 3.02, y+wear*.31))
        # Taper the pale dashes on the cheek to pinpoints at the muzzle.
        spots = np.sin(117*z+.57*medium)+.31*bits+.19*grit
        c = blend(c, "edc579", smooth(.66,1.26,spots)*oval(-3.,2.663,.236,.022,.22))
        texture *= .63
        texture += .079*oval(-2.945,2.897,.173,.043)-.21*oval(-3.24,2.688,.137,.06,.38)
        for i in range(6):
            texture += fold(u+.19*(y-2.66)-.205-.025*i+.038*np.sin(y*23.),.005)*oval(-2.765,2.633,.12,.147)
        # Orbital folds around a warm lid. The iris covers the crease until it closes.
        h = y-2.795
        orbit = np.hypot(u/.086,h/.064)
        c = blend(c,"171715",smooth(1.53,.8,orbit))
        c = blend(c,"62523a",smooth(1.28,.57,orbit))
        crease = h-3.2*u*u
        for d in [.85,1.08,1.29]:
            texture += fold(orbit-d,.072)*.85
        taper = smooth(.078,.045,abs(u))
        texture += fold(crease,.005)*taper
        c = blend(c,"150f0b",smooth(.008,.002,abs(crease))*taper)
        # The keratin margin becomes darker toward the lower edge of the bill.
        lip = y-(2.456+.125*(z+3.54))
        c = blend(c,"65472d",smooth(.048,.0,abs(lip))*smooth(-2.88,-3.36,z))
        horn = smooth(-3.57,-3.69,z+.14*wear)
        c = blend(c,"292220",horn)
        c = blend(c,"927d62",horn*smooth(.002,.101,lip-.23*(z+3.67)))
        texture += horn*(.066*np.sin(312*z-73*y+.7*bits)+.037*np.cos(618*z-102*y+.9*grit))
        # A soft ochre rim follows the recessed nasal aperture.
        nose = np.hypot((z+3.49)/.060,(y-2.60-.20*(z+3.49))/.023)
        c = blend(c,"875531",smooth(2.34,1.06,nose))
        texture += fold(nose-1.63,.18)*.84
        c = blend(c,"140f0e",smooth(1.24,.72,nose))
    elif section == "leg":
        t = y+wear
        c = blend(color("47392e"),"ad7440",smooth(.03,1.05,t))
        c = blend(c,"85582d",smooth(.97,1.87,t))
        c = blend(c,"3d3929",smooth(1.76,2.37,t))
        # Wrapped rings of the lower leg and folds behind the knee.
        lines = y*22.+np.sin(5*z)+.4*medium
        c = blend(c,"392e24",smooth(.27,.86,np.cos(lines))*smooth(.98,.38,y)*.62)
        texture += .089*np.sin(y*131.+2.*np.cos(4.*z)+medium)*smooth(1.25,.58,y)
        for center in (-1.,.55):
            side = z-center
            t = side+.34*np.cos(2.53*y-1.95)+.35*wear
            texture += fold(t+.185,.049)*smooth(1.12,1.72,y)
            texture += -.16*oval(center+.13,1.54,.162,.4,.4)
            texture += .1*oval(center-.23,1.6,.16,.5,-.32)
            c = blend(c,"d5a35d",smooth(.079,.02,abs(t-.05))*smooth(1.32,1.71,y)*.58)
            c = blend(c,"252821",smooth(.135,.03,abs(t-.25))*smooth(1.44,2.31,y)*.89)
    else:
        # Follow the spine and the belly independently so the tail tapers.
        keys = [-3.1,-2.7,-2.15,-1.60,-.84,0,.64,1.,1.45,2.,2.9,3.5,4.3,5.25]
        mid = np.interp(z,keys,[2.72,2.63,2.29,1.96,1.76,1.79,1.97,2.05,2.09,1.96,1.78,1.66,1.59,1.61])
        radius = np.interp(z,keys,[.23,.27,.40,.57,.85,.91,.92,.86,.66,.51,.35,.25,.14,.03])
        t = (y-mid)/radius
        w = t + wear
        c = blend(color("e0c38a"), "b87c3f",smooth(-.57,-.22,w))
        c = blend(c, "8c5528",smooth(-.09,.32,w))
        c = blend(c,"44442d",smooth(.15,.56,w))
        # Primary dark saddles and their thinner, ochre leading edges.
        phase = z*8.4 + .85*np.sin(3.1*z) + .29*np.sin(13*z+2.*t)
        phase += .93*t + .61*np.cos(4.*t+3.*z)+.16*medium+.08*bits
        yoke = .28+.21*np.sin(2.48*z-.8)+.077*np.cos(11.*z)-.32*np.cos(phase)+wear
        edge = t-yoke
        c = blend(c, "d1a453", .73*smooth(-.115,-.03,edge))
        c = blend(c, "2f3225", smooth(-.045,.04,edge))
        c = blend(c, "222622", smooth(.71,.95,w))
        c = blend(c, "a0552a", smooth(.90,1.01,w))
        # A broken lateral cream stripe and a second row of isolated flecks.
        flank = w+.195+.069*np.sin(2.05*z)+.037*np.sin(8.13*z+t)
        c = blend(c, "f1d28d",smooth(.065,.009,abs(flank))*.89*smooth(-.9,.23,medium+.3*bits))
        for center in np.arange(-2.64,4.96,.22):
            vertical = rng.uniform(.11,.46)
            dist = ((z-center)/rng.uniform(.029,.075))**2+((w-vertical)/rng.uniform(.033,.084))**2
            c = blend(c, "161a1a", smooth(3.4,1.,dist)*.76)
            c = blend(c, "e0b55c", smooth(1.24,.32,dist))
        # Shade muscle insertions and fine neck folds.
        neck = smooth(-1.27,-1.98,z)
        texture += neck*(.079*np.cos(60.*(z+.43*y+.035*np.sin(8.*y))+medium))
        texture += .14*oval(-1.47,2.08,.19,.42,.44)
        texture -= .25*oval(-1.,1.44,.34,.59)
        texture -= .22*oval(.55,1.47,.59,.65)
        texture += .056*np.cos(29.*z+1.28*np.sin(y*3.)+.5*medium)*oval(-.17,1.93,.57,.6)
        texture += .074*np.sin(67.*z+.53*medium)*smooth(1.74,3.,z)
        c = blend(c, "302f23", neck*smooth(.34,.0,abs(w-.07))*.54)
    return np.clip(c*(1.+texture[...,None]),4.,248.).astype(np.uint8)


body = sheet("body",2048,-3.15,5.35,.74,3.34)
face = sheet("face",1024,-3.95,-2.45,2.29,3.11)
leg = sheet("leg",1024,-1.75,1.55,-.1,2.68)
Image.fromarray(np.vstack((body,np.hstack((face,leg))))).save(out/"hide.png")
