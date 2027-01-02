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
        # Dark eye mask running from the nasal opening across the jaw joint.
        u = z+3.
        row = 2.766 + .274*u-.29*u*u
        v = y-row+.18*wear
        c = blend(color("dfc388"), "b57037", smooth(-.22, -.08, v))
        c = blend(c, "242b29", smooth(-.133, -.066, v)*smooth(.125, .073, v))
        c = blend(c, "141919", oval(-3.006, 2.795, .15, .079))
        c = blend(c, "f4da97", smooth(.028, .006, abs(v-.108))*smooth(-3.54,-3.18,z))
        c = blend(c, "fbe0a0", smooth(.019,.006,abs(v+.127))*.8)
        c = blend(c, "3c3627", smooth(.24, .10, abs(z+3.62)))
        c = blend(c, "824027", smooth(2.87, 2.974, y+wear*.4))
        # Small break-up scales below the eyes, tapered toward the muzzle.
        c = blend(c, "ffda8c", smooth(.84,.98,np.sin(114*z+medium)+.45*bits)*oval(-3.,2.643,.268,.038))
        texture += -.56*oval(-3.44,2.616,.116,.048)+.23*oval(-3.42,2.678,.123,.032)
        texture += .21*oval(-2.945,2.907,.173,.043)-.24*oval(-3.24,2.688,.137,.06,.38)
        for i in range(6):
            texture += fold(u+.19*(y-2.66)-.205-.025*i+.038*np.sin(y*23.),.005)*oval(-2.765,2.633,.12,.147)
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
