"""Faces for field equipment. Paint in instrument proportions before packing."""
from math import cos, sin, pi
from random import Random
from PIL import Image, ImageDraw, ImageFont

def instruments(atlas):
    rng=Random(861)
    black='#151819'
    ivory='#dccca1'
    rim='#978974'
    red='#bc4b31'
    def plate(w,h,c):
        nonlocal img,d
        img=Image.new('RGB',(w,h),c)
        d=ImageDraw.Draw(img)
        d.rectangle((3,3,w-4,h-4),outline=black,width=3)
        d.line((6,h-7,6,6,w-7,6),fill=rim,width=2)
        for i in (14,w-15):
            for j in (14,h-15):
                disk(i,j,7,black)
                disk(i,j-1,5,rim)
                d.line((i-3,j+1,i+3,j-3),black,2)
    def save(k):
        w,h=img.size
        for _ in range(w*h//14):
            x,y=rng.randrange(w),rng.randrange(h)
            delta=rng.randrange(-35,31)
            d.line((x,y,x+rng.randrange(3),y),tuple(a+delta for a in img.getpixel((x,y))))
        tile=img.resize((470,470),Image.Resampling.LANCZOS)
        cell=Image.new('RGB',(512,512),black)
        cell.paste(tile,(21,21))
        atlas.paste(cell,(k%4*512,k//4*512))
    def disk(x,y,r,c):
        d.ellipse((x-r,y-r,x+r,y+r),fill=c)
    def text(x,y,t,h,c=ivory):
        d.text((x,y),t,font=ImageFont.truetype('/System/Library/Fonts/SFNSMono.ttf',h),fill=c,anchor='mm')
    def vent(x,y,w,rows):
        for j in range(y,y+rows*15,15):
            d.rounded_rectangle((x,j+2,x+w,j+11),4,rim)
            d.rounded_rectangle((x,j,x+w,j+9),4,'#101310')
    def gauge(x,y,r,angle,label,day=True):
        ink,face=(black,ivory) if day else (ivory,'#1b2122')
        for scale,color in [(1,black),(.95,rim),(.89,'#31332f'),(.83,black),(.78,face)]:
            disk(x,y,r*scale,color)
        if label=='HORIZON':
            d.pieslice((x-.77*r,y-.77*r,x+.77*r,y+.77*r),191,371,'#5f8a9a')
            d.pieslice((x-.77*r,y-.77*r,x+.77*r,y+.77*r),11,191,'#85593a')
            d.line((x-.5*r,y,x+.5*r,y),ivory,4)
            return
        def at(a,f):return (x+cos(a)*r*f,y+sin(a)*r*f)
        for i in range(41):
            a=(.75+i*1.5/40)*pi
            d.line((at(a,.74),at(a,.55 if i%5==0 else .65)),red if i>33 else ink,3 if i%5==0 else 2)
            if i%10==0:d.text(at(a,.43),str(i//5),font=ImageFont.truetype('/System/Library/Fonts/SFNSMono.ttf',int(.16*r)),fill=ink,anchor='mm')
        text(x,y+.38*r,label,int(.165*r),ink)
        d.line((at(angle,-.18),at(angle,.72)),red if day else ivory,4)
        disk(x,y,r*.09,rim)
        disk(x,y,r*.05,black)
        d.arc((x-.77*r,y-.77*r,x+.77*r,y+.77*r),204,299,'#e6e3cd' if day else '#607070',3)
    img=d=None
    plate(744,214,'#898778')
    for row,keys in enumerate(['ESC 1 2 3 4 5 6 7 8 9 0 - + DEL','TAB Q W E R T Y U I O P [ ]','CAP A S D F G H J K L ; RET','SHIFT Z X C V B N M , . / SHIFT','CTRL ALT _ ALT CTRL']):
        x=20
        y=18+row*36
        for k in keys.split():
            w={'_':386,'SHIFT':81,'RET':92,'CTRL':50,'ALT':55,'TAB':55,'CAP':54,'DEL':51,'ESC':50}.get(k,39)
            d.rectangle((x,y,x+w-1,y+35),black)
            d.rectangle((x+1,y+1,x+w-3,y+31),'#655e50')
            d.rectangle((x+3,y+2,x+w-5,y+27),'#c6bc9e' if len(k)==1 else '#979786')
            d.line((x+3,y+26,x+3,y+2,x+w-5,y+2),'#e4dcc4',2)
            if k!='_':text(x+w/2,y+15,k,15,black)
            x+=w
    for i in range(3):
        for j in range(5):
            x,y=609+38*i,18+36*j
            d.rectangle((x,y,x+37,y+35),black)
            d.rectangle((x+3,y+2,x+33,y+28),'#924329' if i==2 and j==0 else '#b1aa93')
            text(x+18,y+15,['/-*','789','456','123','0.+'][j][i],16,black)
    save(1)
    plate(600,360,'#495046')
    vent(34,34,288,12)
    d.rectangle((346,29,565,112),black)
    d.rectangle((354,37,557,103),'#877947')
    for i in range(27):
        x=362+i*7
        d.line((x,42,x,63 if i%5==0 else 52),black,2)
    text(458,83,'41 42 43 44',22,black)
    d.line((423,37,423,102),red,4)
    for x,name in [(101,'VOL'),(270,'GAIN'),(460,'TUNE')]:
        text(x,234,name,16)
        for i in range(15):
            a=(.7+1.6*i/14)*pi
            d.line((x+41*cos(a),285+41*sin(a),x+47*cos(a),285+47*sin(a)),ivory,3)
        disk(x,285,38,black)
    for x,color in [(389,red),(523,'#86b374')]:
        disk(x,164,18,black)
        disk(x,164,12,color)
        disk(x-3,160,4,ivory)
    save(2)
    plate(296,312,'#41463c')
    vent(39,38,218,7)
    d.rectangle((22,167,273,289),outline=black,width=4)
    d.rectangle((95,173,199,187),fill=black)
    for x in (48,248):disk(x,268,7,rim)
    save(4)
    for k in [5,6]:
        plate(600,260,'#546054' if k==5 else '#665641')
        gauge(130,130,106,4.15 if k==5 else 5.86,'BAR' if k==5 else 'RPM',k==5)
        gauge(318,124,76,5.37 if k==5 else 3.63,'FLOW' if k==5 else 'TEMP')
        for i in range(4):
            x=276+i*30
            disk(x,220,11,black)
            disk(x,220,7,red if i==1 else '#91ad79')
        vent(416,32,141,3)
        d.rounded_rectangle((468,91,504,237),10,black,outline=rim,width=3)
        for i in range(6):
            for a in (438,512):d.rectangle((a,104+i*23,a+19,107+i*23),ivory)
        save(k)
    plate(756,252,'#3f4442')
    # Group flight instruments to the left. Keep the shared radio stack
    # between the seats and the smaller engine instruments to the right.
    for k,name in enumerate(['IAS','HORIZON','ALT','VSI','HDG','TRQ']):
        gauge(78+(k%3)*120,68+(k//3)*116,57,3.9+sin(5*k)*1.81,name,False)
    for i in range(2):
        y=19+i*74
        d.rectangle((386,y,563,y+66),black,outline=rim,width=2)
        d.rectangle((421,y+13,527,y+48),'#27312d',outline='#596156',width=2)
        text(474,y+30,['121.50','118.30'][i],21,'#909474')
        for x in (404,545):
            disk(x,y+30,13,rim)
            disk(x,y+32,12,'#313739')
            d.line((x,y+32,x+5,y+23),ivory,3)
    for j in range(5):
        x=402+j*36
        d.rectangle((x-14,175,x+14,197),red if j==0 else '#afa070',outline=black,width=3)
        disk(x,218,11,black)
        d.line((x,218,x+2,205 if j<3 else 231),rim,7)
    for i,label in enumerate(['RPM','OIL','FUEL','TEMP']):
        gauge(611+i%2*78,61+i//2*84,39,2.78+i*.8,label,i==2)
    vent(590,194,133,3)
    save(7)
