"""Blender 5. Build the three winter mammals. Rig axes follow fauna.gd."""
from pathlib import Path
here=Path(__file__).resolve().parent
tools=here.parent/'fauna'/'rig_tools.py'
__file__=str(tools)
exec(tools.read_text())
out=here.parents[2]/'Frosthunt/models/tundra'
out.mkdir(exist_ok=True,parents=True)

def pigment(name):
    # Upper atlas mirrors over the back. Lower atlas supplies neutral fur for
    # the legs, tufts, ears and horns, tinted with the vertex coat colours.
    v,u=np.mgrid[:512,:512]/511.
    rng=np.random.default_rng(174+len(name))
    def noise(w,h,slant=0):
        x=u*w
        y=(v+u*slant+.004*np.sin(u*15))*h
        i=np.floor(x).astype(int)
        j=np.floor(y).astype(int)
        a=x-i
        b=y-j
        t=rng.normal(size=(h,w))
        return ((1-a)*((1-b)*t[j%h,i%w]+b*t[(j+1)%h,i%w])
                   +a*((1-b)*t[j%h,(i+1)%w]+b*t[(j+1)%h,(i+1)%w]))
    x=(u-.02)/.96
    y=(v-.38)/.60
    d=noise(22,18)
    grain=noise(490,480)
    hairs=noise(63,396,.6)+.48*noise(78,348,.32)
    t=y+d*.026+grain*.008+.024*hairs
    def mix(a,b,f):
        rgb=lambda c:np.array(list(bytes.fromhex(c))) if isinstance(c,str) else c
        return rgb(a)+(rgb(b)-rgb(a))*np.clip(f,0,1)[...,None]
    def mark(x0,y0,w,h):
        return (1-((x-x0)/w)**2-((t-y0)/h)**2)*2.
    base,spine,belly,eye_x={
        'Hare':('d6d1c6','a69986','faf5eb',.161),
        'Fox':('d9dee0','9ca7b4','fef9ec',.147),
        'Saiga':('c89356','815332','ffeac3',.197)
    }[name]
    coat=mix(base,spine,(t-.47)*1.7)
    coat=mix(coat,belly,(.34-t)*7)
    coat=mix(coat,'554032',mark(eye_x,.61,.049,.18)*.76)
    coat=mix(coat,belly,mark(eye_x,.735,.047,.054))
    if name=='Fox':
        coat=mix(coat,'524746',mark(.105,.425+1.6*(x-.08),.065,.054))
        coat=mix(coat,'fffbed',mark(.15,.32,.18,.096))
    if name=='Saiga':
        coat=mix(coat,'56382a',mark(.047,.61,.057,.32)*.65)
        coat=mix(coat,'fff2cd',mark(.117,.76,.031,.078)*.64)
        coat=mix(coat,'fff0ce',mark(1,.47,.108,.41))
        coat=mix(coat,'764633',mark(.58,.32,.315,.049)*.48)
    if name=='Hare':
        coat=mix(coat,'fff9ea',mark(.17,.46,.08,.05))
    atlas=np.where((v>.36)[...,None],coat,226.)
    return np.clip(atlas*(1+.055*d+.111*hairs+.045*grain+.054*noise(86,89))[...,None],5,255)/255

def part(rows,n=8):
    # Ring centers and radii in world axes. Wind upwards for ears and horns,
    # downwards for limbs. Every leg remains continuous at the knee.
    rings=[]
    sign=1 if rows[0][1]>rows[-1][1] else -1
    for j,(x,y,z,w,d,b,c) in enumerate(rows):
        row=[]
        for i in range(n):
            a=tau*i/n
            ix=vertex((x+w*cos(a),y,z+sign*d*sin(a)),b,c)
            coords[ix]=(.3+.24*cos(a),.018+.30*j/(len(rows)-1))
            row.append(ix)
        rings.append(row)
    join(rings)

def ear(s,base,rows,shade,inner):
    e=bone('Ear'+str(s),base,H)
    rings=[]
    for y,x,z,w,d,c in rows:
        row=[]
        for i in range(8):
            a=i*tau/8
            ix=vertex((s*x+w*cos(a),y,z-d*sin(a)),e,inner if i in (1,2,3) and c==shade else c)
            coords[ix]=(.48+.18*cos(a),.03+len(rings)*.05)
            row.append(ix)
        rings.append(row)
    join(rings)

def leg(s,x,rows,paw):
    b=None
    data=[]
    for y,z,w,d,c,joint in rows:
        if joint:b=bone(joint+str(s),(s*x,y,z),b or B)
        data.append((s*x,y,z,w,d,b,c))
    part(data)
    y,z,w,h,d,c=paw
    oval(b,(s*x,y,z),(w,h,d),c,7)

def muzzle(z,y,w,h,c):
    oval(H,(0,y,z),(w,h,w*.64),c,7)
    for s in [-1,1]:
        limb(H,(0,y-h*.66,z),(s*w*1.72,y-h*1.2,z+w*1.78),h*.14,h*.064,'2c211e',4)

def begin(name,neck,head,tail):
    global H,N,T
    start(name)
    N=bone('Neck',(0,*neck))
    H=bone('Head',(0,*head),N)
    T=bone('Tail',(0,*tail))

begin('Hare',(.01,-.10),(.086,-.173),(.06,.182))
loft([(-.311,.065,.014,.012,H),(-.289,.067,.038,.033,H),(-.255,.073,.051,.047,H),
      (-.228,.09,.069,.068,H),(-.194,.099,.066,.071,H),(-.169,.083,.056,.059,H),
      (-.142,.049,.062,.076,N),(-.11,.016,.077,.091,N),(-.082,.002,.08,.093,B),
      (-.029,.013,.082,.092,B),(.033,.026,.09,.096,B),(.107,.04,.107,.11,B),
      (.166,.039,.089,.098,B),(.214,.033,.054,.069,B),(.229,.032,.014,.026,B)])
eye(H,(.066,.105,-.226),.012)
muzzle(-.308,.073,.013,.008,'605052')
oval(T,(0,.065,.225),(.038,.036,.059),'f9f7e7')
for s in [-1,1]:
    ear(s,(s*.033,.144,-.192),[
        (.136,.033,-.195,.014,.013,'c5bdab'),(.17,.038,-.187,.021,.013,'efeeea'),
        (.222,.056,-.164,.024,.012,'efeeea'),(.261,.064,-.15,.019,.01,'efeeea'),
        (.275,.067,-.142,.015,.009,'534841'),(.29,.07,-.134,.003,.003,'29282a')],'efeeea','ad7c73')
    leg(s,.046,[(.026,-.104,.038,.048,'d6cfc3','Arm'),(-.061,-.091,.022,.032,'ddd7c9',None),
        (-.089,-.098,.014,.018,'ede9e3','Wrist'),(-.15,-.139,.012,.015,'fff6ed',None)],
        (-.153,-.156,.022,.017,.044,'fdf9f1'))
    leg(s,.069,[(.092,.115,.013,.036,'bbb09e','Hip'),(.035,.104,.05,.107,'ccc3b3',None),
        (-.023,.073,.052,.089,'e9e4d8',None),(-.067,.048,.034,.043,'d6cabb','Knee'),
        (-.093,.104,.024,.033,'cdc8ba',None),(-.134,.165,.018,.022,'e4dcd4','Foot'),
        (-.15,.159,.019,.021,'fff6ed',None)],(-.148,.086,.029,.022,.095,'fef8ee'))
finish()

begin('Fox',(.019,-.17),(.092,-.29),(.04,.236))
loft([(-.49,.052,.014,.013,H),(-.464,.051,.032,.026,H),(-.418,.068,.044,.04,H),
      (-.384,.091,.066,.071,H),(-.348,.096,.087,.086,H),(-.31,.086,.091,.089,H),
      (-.275,.056,.081,.089,N),(-.233,.027,.103,.115,N),(-.177,.008,.118,.144,B),
      (-.115,.005,.11,.131,B),(-.048,.004,.097,.118,B),(.059,.02,.086,.1,B),
      (.143,.022,.099,.114,B),(.209,.018,.1,.115,B),(.257,.024,.073,.087,B),(.284,.024,.023,.035,B)])
eye(H,(.068,.105,-.381),.0097)
muzzle(-.487,.062,.019,.012,'191921')
tail_start=len(verts)
loft([(.195,.043,.025,.033,T),(.285,.021,.059,.057,T),(.367,-.052,.085,.082,T),
      (.48,-.103,.094,.093,T),(.571,-.132,.073,.082,T),(.66,-.133,.041,.046,T),(.734,-.11,.004,.007,T)],10)
# Keep the facial markings off the brush. The last quarter has a pale tip.
for i in range(tail_start,len(verts)):
    u,v=coords[i]
    coords[i]=(.38+.58*u,.68+(v-.68)*min(1.,2.-1.87*u)-.14*u)
for s in [-1,1]:
    ear(s,(s*.054,.138,-.319),[
        (.125,.052,-.318,.044,.032,'a7aeb4'),(.158,.059,-.317,.039,.026,'eceeee'),
        (.194,.074,-.308,.025,.019,'eceeee'),(.222,.085,-.298,.012,.011,'bbbcc0'),
        (.228,.088,-.294,.004,.004,'a1a2a3')],'eceeee','765d58')
    leg(s,.071,[(.057,-.161,.018,.04,'c1c9cc','Arm'),(-.022,-.166,.051,.063,'d7dce0',None),
        (-.112,-.135,.033,.039,'e3e4e3',None),(-.143,-.146,.023,.027,'e4e2de','Wrist'),
        (-.234,-.179,.018,.017,'bdc0c4',None),(-.266,-.181,.019,.018,'c3c2ba',None)],
        (-.269,-.201,.026,.021,.045,'b6b2ae'))
    leg(s,.077,[(.084,.176,.011,.027,'a0a8b7','Hip'),(.016,.169,.051,.088,'b8bec5',None),
        (-.053,.145,.048,.076,'dbdedb',None),(-.101,.115,.035,.045,'e1e0d9','Knee'),
        (-.147,.166,.025,.037,'c9c9c8',None),(-.19,.228,.019,.023,'b3b2b2','Foot'),
        (-.271,.205,.016,.017,'c9cacc',None)],(-.27,.184,.026,.020,.041,'b9b9b5'))
finish()

begin('Saiga',(.045,-.32),(.298,-.539),(.07,.375))
# Broad overhanging nasal chamber and short, upturned lower jaw.
loft([(-.942,.163,.044,.049,H),(-.932,.184,.076,.105,H),(-.908,.198,.094,.145,H),
      (-.88,.211,.096,.157,H),(-.836,.238,.09,.145,H),(-.804,.288,.081,.098,H),
      (-.748,.30,.08,.088,H),(-.693,.296,.071,.081,H),(-.646,.304,.091,.094,H),
      (-.594,.316,.097,.107,H),(-.546,.299,.076,.092,H),(-.508,.249,.075,.111,N),
      (-.462,.183,.087,.133,N),(-.417,.118,.111,.156,N),(-.362,.067,.131,.171,N),
      (-.29,.018,.152,.207,B),(-.194,-.006,.158,.204,B),(-.054,-.019,.18,.201,B),
      (.107,-.006,.162,.179,B),(.192,.024,.132,.145,B),(.296,.035,.155,.17,B),
      (.37,.025,.124,.144,B),(.413,.026,.055,.094,B),(.425,.043,.015,.025,B)])
eye(H,(.09,.328,-.626),.016)
oval(H,(0,.207,-.751),(.066,.063,.112),'d8b689')
oval(T,(0,.058,.418),(.036,.052,.072),'e4cca2')
for s in [-1,1]:
    # Recessed nares with a projecting, folded outer rim.
    nostril=[]
    for w,h,depth,c in [(.052,.063,.038,'996848'),(.044,.055,.005,'c59670'),
                         (.038,.048,0.,'a37b59'),(.032,.04,.003,'291d19'),(.018,.031,.006,'140f0e')]:
        ring=[]
        for i in range(10):
            a=i*tau/10
            x=.86*w*cos(a)
            y=.87*h*sin(a)
            ring.append(vertex((s*.048+x,.131+y,-.951+s*.44*x-.32*y+depth),H,c))
        nostril.append(ring)
    for one,two in zip(nostril,nostril[1:]):
        for i in range(10):faces.append([one[i],one[i-1],two[i-1],two[i]])
    faces.append(nostril[-1][::-1])
    limb(H,(s*.052,.173,-.813),(s*.063,.193,-.715),.005,.003,'483026',4)
    ear(s,(s*.066,.313,-.553),[
        (.295,.057,-.555,.027,.026,'d4ad79'),(.339,.101,-.52,.045,.028,'ebcf99'),
        (.372,.15,-.503,.036,.025,'ebcf99'),(.39,.183,-.492,.012,.012,'ab8158'),
        (.394,.19,-.489,.002,.002,'825636')],'ebcf99','80634c')
    # The annuli darken with age. Bake ridges into alternating vertex bands.
    horn=[]
    for j in range(20):
        t=j/19.
        r=.032*(1.-t**1.75)+.001
        horn.append((s*(.047+.075*sin(t*2.68)),.394+.318*t,-.582+.085*sin(t*2.99)-.037*t,
                     r,r,H,'704628' if j<2 else ('916539' if j%2 and j<16 else 'ebc684')))
    part(horn,7)
    for fore,x in [(True,.097),(False,.109)]:
        if fore:
            rows=[(.082,-.274,.022,.052,'a77c4b','Arm'),(-.061,-.287,.064,.096,'c7965a',None),
                  (-.166,-.246,.044,.051,'cfab76',None),(-.294,-.284,.024,.026,'d2ab7a','Wrist'),
                  (-.342,-.288,.028,.032,'a88155',None),(-.51,-.305,.015,.02,'e3ceab',None),
                  (-.546,-.303,.019,.023,'b6966e',None),(-.588,-.321,.018,.019,'bda172',None)]
            tip=-.338
        else:
            rows=[(.11,.294,.012,.047,'a67a4b','Hip'),(.028,.302,.071,.119,'c08a4f',None),
                  (-.089,.267,.065,.102,'ca9e66',None),(-.168,.224,.045,.055,'d5af7e','Knee'),
                  (-.257,.304,.036,.059,'c0996f',None),(-.342,.375,.023,.028,'ae865d','Foot'),
                  (-.5,.332,.015,.019,'e6d2b3',None),(-.544,.323,.019,.023,'b59773',None),
                  (-.588,.302,.018,.019,'bda172',None)]
            tip=.29
        leg(s,x,rows,(-.597,tip,.03,.023,.05,'453429'))
finish()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(here/'Tundra.blend'),compress=True)
