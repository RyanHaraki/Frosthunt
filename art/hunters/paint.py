"""Diffuse-only 512 px outfit sheets. All stitching, face details and trim are paint."""
from PIL import Image,ImageDraw
import numpy as np
from scipy.ndimage import gaussian_filter

names=['ranger','scout','veteran','tracker']
palette=[
 '574331 595b41 51513d a87150 34271e 382b20 54432c',
 'a4602d a4602d 464643 77442e 251914 342524 9b441d',
 '566778 576577 43454b c0896b a49b8e 392e25 36363a',
 '4c5641 4b5036 897752 b57c52 251f19 39302a 485033']
keys='coat sleeve pants face hair boots hat trousers calf cuff fur skin scarf glove'.split()
def rgb(c):
    return np.array(list(bytes.fromhex(c)),float)
def paint(index):
    rng=np.random.default_rng(975+index)
    colors=palette[index].split()
    sheet=Image.new('RGB',(512,512))
    y,x=np.mgrid[:128,:128]
    def noise(size):
        n=gaussian_filter(rng.normal(size=x.shape),size)
        return n/n.std()
    for j,key in enumerate(keys):
        c=rgb((colors+colors[2:3]*2+[colors[1],'c2b596',colors[3],'334b4b',('604432','65391f','343940','414330')[index]])[j])
        tex=3*noise(.3)+4*noise(2)+5*noise(6)
        tex+=7*np.cos((x-64)*.098)+5*np.sin(y*.09)
        if key in ('coat','sleeve','pants','hat','calf','trousers','cuff'):
            tex+=4*np.sin(y*.3+noise(7))+8*np.sin(x*.18+noise(12))
            if index in (0,3):
                tex+=np.where(noise(5)>.55,14,-6)+np.where(noise(3)<-.9,-13,0)
            if index==2:tex+=5*np.sin(y*.26)-11*(y%26<1)
        if key=='hair':tex+=8*noise((4,1))
        if key=='fur':tex+=13*noise(.8)
        if key=='face':
            tex=2*noise(.6)+3*noise(4)+6*np.cos((x-64)*.09)
            tex-=26*np.exp(-((y-49)/9)**2)+22*np.maximum(0,(y-86)/42)
            tex+=10*np.exp(-((y-66)/9)**2)
        a=c+tex[:,:,None]
        img=Image.fromarray(a.clip(0,255).astype('uint8'))
        d=ImageDraw.Draw(img)
        def shade(t):return tuple(np.clip(c*t,0,255).astype(int))
        def seam(p,q):
            d.line([p,q],shade(.42),3)
            d.line([(p[0]+1,p[1]+1),(q[0]+1,q[1]+1)],shade(1.45))
        if key=='face':
            hair=tuple(rgb(colors[4]).astype(int))
            d.polygon([(0,0),(128,0),(128,128),(91,128),(85,77),(84,49),(78,24),(50,24),(44,49),(43,77),(37,128),(0,128)],hair)
            for s in (-1,1):
                def poly(coords,color):d.polygon([(64+s*u,v) for u,v in coords],color)
                u=64+28*s
                d.ellipse((u-4,51,u+4,76),shade(.78),shade(.42),2)
                d.ellipse((u-2,55,u+2,69),shade(.62))
                poly([(4,52),(7,48),(14,49),(16,53),(10,56)],shade(.47))
                poly([(5,52),(9,50),(14,51),(12,54),(7,54)],'#c4ac8d')
                d.ellipse((62+s*9,49,66+s*9,54),'#241810')
                d.point((64+s*9,51),'#e3cfaa')
                poly([(3,44),(12,39),(18,43),(13,43),(5,48)],'#38251b' if index!=2 else '#65503e')
                poly([(5,56),(13,58),(16,55),(11,61)],shade(.74))
                poly([(1,71),(3,70),(4,72),(3,72)],shade(.54))
                poly([(1,66),(3,53),(4,69)],shade(.85))
                if index in (0,2):
                    beard=rgb(colors[4])
                    poly([(20,53),(26,76),(21,116),(0,127),(0,98),(10,93),(13,82),(17,76)],tuple(beard.astype(int)))
                    poly([(0,76),(7,77),(12,84),(11,88),(6,83),(0,82)],tuple((beard*.87).astype(int)))
                else:
                    poly([(19,5),(24,35),(22,53),(30,58),(38,12)],'#231812')
            d.polygon([(58,86),(63,84),(70,86),(65,90),(61,89)],shade(.71))
            d.line([(57,87),(61,86),(67,86),(71,87)],'#391e16',2)
            d.line((61,90,67,90),shade(1.07))
            d.line((63,56,63,68),shade(1.17),2)
        def band(lo,hi,fill):
            d.rectangle((0,lo,128,hi),fill)
            d.line((0,lo,128,lo),'#1b1915',3)
            d.line((0,lo+2,128,lo+2),'#897960')
            d.line((0,hi,128,hi),'#241f17',3)
        def pocket(x,y,w,h):
            d.rectangle((x,y,x+w,y+h),shade(.88),shade(.44),1)
            d.polygon([(x,y),(x+w,y),(x+w,y+h*.27),(x+w/2,y+h*.4),(x,y+h*.27)],shade(1.2),shade(.48))
            d.point((x+w/2,y+h*.3),'#c2a86f')
        if key=='coat':
            band(0,28,shade(.62))
            d.polygon([(50,1),(78,1),(64,43)],'#2b2a21')
            seam((64,42),(64,125))
            if index in [0,2]:
                for u in (16,46,82,112):
                    d.rectangle((u-2,0,u+2,94),'#382f25','#211d17')
                    d.rectangle((u-2,52,u+2,59),'#635b49','#988067')
            for u in [50,68]:
                pocket(u,55,10,24)
            for i in range(3):d.line((69+2*i,47,71+2*i,40),'#c5a471',1)
            band(105,125,'#392b20')
            for u in (11,33,85,107):pocket(u,98,10,26)
            d.rectangle((59,107,69,123),'#493827','#bca376',2)
        if key=='sleeve':
            if index in [1,3]:band(0,42,shade(.57))
            if index==0:band(84,94,'#3e3e2b')
            seam((0,95),(127,95))
            seam((0,99),(127,99))
        if key=='trousers':
            for u in [23,87]:pocket(u,43,18,39)
            seam((16,0),(16,127))
            seam((110,0),(110,127))
        if key=='calf':
            band(74 if index==0 else 91,127,'#3b3025')
            seam((0,105),(127,105))
        if key=='cuff':band(105,127,'#302b22')
        if key=='hat':
            if index==2:
                band(44,90,'#2e2c26')
                for u in [45,65]:
                    d.rounded_rectangle((u,37,u+18,89),4,'#9a6535','#161818',3)
                    d.line((u+3,56,u+14,45),'#ebbf70',4)
            elif index==0:band(56,83,'#403021')
            elif index==1:seam((0,105),(127,105))
        if key=='glove':
            for i in (53,62,71,80):seam((i,58),(i,127))
            band(0,33,'#231f19')
            d.rectangle((52,9,72,23),'#917853','#1c1710',2)
        if key=='boots':
            for i in range(12,110,14):
                d.line((56,i,72,i+8),shade(1.77),2)
                d.line((72,i,56,i+8),shade(1.55),2)
        if key=='skin':
            img=Image.fromarray(np.uint8(np.clip(c+tex[:,:,None]*.43,0,255)))
        if key!='skin':
            a=np.asarray(img,dtype=float)
            # Small diffuse texture with the shadows already baked in.
            a*=np.clip(.95+.08*np.cos(x*.092)+.037*noise(4)+.022*noise(.7),.68,1.13)[:,:,None]
            img=Image.fromarray(np.uint8(a.clip(0,255)))
        a=np.asarray(img).astype(float)+noise(.42)[:,:,None]*2.4
        sheet.paste(Image.fromarray(a.clip(0,255).astype('uint8')),((j%4)*128,(j//4)*128))
    return sheet
