"""Bake four low-detail multiplayer skins. Metres, +Y up, -Z forward."""
from math import sin, cos, pi
from pathlib import Path
from mesh import Skin
from paint import names,paint
out=Path(__file__).resolve().parents[2]/'Frosthunt/models/hunter'
for index,name in enumerate(names):
    m=Skin()
    J,T=m.joint,m.tube
    J('Hips',None,(0,.955,0))
    J('Spine','Hips',(0,1.04,0))
    J('Head','Spine',(0,1.49,0))
    w=[1,.91,1.09,.96][index]
    hip,body,head='Hips','Spine','Head'
    for s,k in [(-1,'L'),(1,'R')]:
        x=s*.103
        J('Thigh'+k,hip,(x,.93,0))
        J('Shin'+k,'Thigh'+k,(x,.51,0))
        J('Foot'+k,'Shin'+k,(x,.09,0))
        x=s*.215*w
        J('Arm'+k,body,(x,1.395,0))
        J('Fore'+k,'Arm'+k,(x,1.095,0))
        J('Hand'+k,'Fore'+k,(x,.815,0))
    T(hip,'pants',[(.835,0,0,.163*w,.091),(.94,0,0,.196*w,.117),(1.03,0,0,.175*w,.113)],8,cap=False)
    T(body,'coat',[(.965,0,0,.194*w,.136,hip),(1.075,0,0,.18*w,.115,(hip,body,.62)),(1.35,0,0,.228*w,.145),(1.432,0,.006,.207*w,.11),(1.49,0,.005,.084,.078)],10)
    T(body,'skin',[(1.428,0,0,.071,.065),(1.585,0,-.019,.069,.068)],6,cap=False)
    # The texture wraps from the nape around to the front of the face.
    f=.94 if index==1 else 1.
    T(head,'face',[(1.505,0,-.064,.052,.052),(1.553,0,-.031,.087*f,.097),(1.663,0,-.011,.107*f,.12),(1.746,0,.003,.094,.099),(1.772,0,0,.052,.056)],12)
    m.face([((-.017,1.595,-.124),head),((0,1.649,-.13),head),((0,1.596,-.154),head)],'skin')
    m.face([((0,1.596,-.154),head),((0,1.649,-.13),head),((.017,1.595,-.124),head)],'skin')
    m.face([((-.017,1.595,-.124),head),((0,1.596,-.154),head),((.017,1.595,-.124),head)],'skin')
    for s,k in [(-1,'L'),(1,'R')]:
        x=s*.103
        thigh,shin,foot='Thigh'+k,'Shin'+k,'Foot'+k
        elbow,arm,hand='Fore'+k,'Arm'+k,'Hand'+k
        knee=(thigh,shin,.5)
        T(thigh,'trousers',[(.506,x,-.004,.081,.087,knee),(.69,x,0,.097*w,.108),(.852,x,0,.101*w,.118),(.951,x,0,.087,.09,(thigh,hip,.66))],6,cap=False)
        T(shin,'calf',[(.102,x,0,.067,.075),(.255,x,.009,.08,.086),(.372,x,.012,.083,.087),(.506,x,-.004,.081,.087,knee)],6,cap=False)
        T(foot,'boots',[(.005,x,-.052,.084,.155),(.084,x,-.048,.083,.146),(.155,x,0,.072,.08)],6)
        x=s*.215*w
        T(arm,'sleeve',[(1.08,x,0,.064*w,.068,(arm,elbow,.5)),(1.21,x,0,.08*w,.083),(1.375,x,0,.091*w,.09),(1.454,x*.81,0,.054,.054)],6)
        T(elbow,'skin' if index==0 else 'cuff',[(.793,x,0,.046,.048),(.982,x,0,.069*w,.071),(1.104,x,0,.065*w,.07,(elbow,arm,.61))],6)
        T(hand,'glove',[(.685,x,-.012,.032,.044),(.739,x,-.005,.05,.061),(.822,x,0,.043,.049)],5)
    if index==0:
        T(head,'hat',[(1.688,0,0,.187,.187),(1.703,0,0,.19,.19),(1.719,0,0,.123,.134),(1.794,0,0,.102,.114)],10)
    elif index==1:
        T(head,'hat',[(1.678,0,0,.119,.13),(1.747,0,.004,.112,.121),(1.792,0,.003,.061,.071)],8)
        T(head,'hat',[(1.692,0,-.128,.113,.108),(1.707,0,-.127,.113,.108)],6)
        T(head,'hair',[(1.525,0,.142,.052,.05),(1.6,0,.154,.098,.094),(1.695,0,.128,.054,.04)],6)
    elif index==2:
        T(head,'hat',[(1.673,0,0,.12,.135),(1.726,0,0,.127,.14),(1.799,0,0,.098,.11),(1.816,0,0,.053,.07)],10)
        T(body,'fur',[(1.434,0,.01,.171,.126),(1.526,0,.017,.109,.097)],8)
    else:
        T(body,'scarf',[(1.425,0,0,.164,.144),(1.53,0,0,.11,.12)],8)
        # Recessed ring closes the gap between the painted face and hood.
        rings=[]
        for z,rx,ry in [(-.058,.069,.103),(-.14,.115,.15),(-.109,.15,.177),(.054,.147,.195),(.16,.084,.114)]:
            rings.append([((rx*sin(i*pi/5),1.626+ry*cos(i*pi/5),z),head) for i in range(10)])
        for j,(a,b) in enumerate(zip(rings,rings[1:])):
            for i in range(10):
                k=(i+1)%10
                m.face([a[i],b[i],b[k],a[k]],'hat' if j else 'hair',[(i/10,j/4),(i/10,(j+1)/4),((i+1)/10,(j+1)/4),((i+1)/10,j/4)])
        m.face(rings[-1][::-1],'hat',[(.5+.4*sin(i*pi/5),.5+.4*cos(i*pi/5)) for i in range(10)])
    m.export(out/(name+'.glb'),paint(index))
