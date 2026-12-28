import numpy as np,random
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import gaussian_filter as blur,distance_transform_edt as edt
rng=np.random.default_rng(875)
random.seed(411)
from pathlib import Path
out=Path(__file__).resolve().parents[2]/'Frosthunt/textures/ui'
def metal(size,col):
 w,h=size;y,x=np.mgrid[:h,:w]
 a=rng.normal(size=(h,w))
 n=a*8+blur(a,1)*18+blur(a,6)*94+blur(a,16)*195
 n+=8*np.sin(y*.7)+np.where(y<h*.51,8,-6)-9*y/h
 return Image.fromarray(np.uint8(np.clip(np.array(col)+n[...,None],0,255))).convert('RGBA')
def letter(word,font,size,colors,stretch=1.0,space=0):
 f=ImageFont.truetype('/System/Library/Fonts/Supplemental/'+font,size*2)
 w=round(sum(f.getlength(c)+2*space for c in word))+40
 can=Image.new('L',(w,size*3));d=ImageDraw.Draw(can)
 x=20
 for c in word:
  d.text((x,0),c,font=f,fill=255);x+=f.getlength(c)+2*space
 bbox=can.getbbox()
 mask=np.array(can)/255
 z=edt(mask>.4);light=blur(np.minimum(z,size*.04),1.3)
 gy,gx=np.gradient(light)
 v=rng.normal(size=z.shape)
 grain=v*9+blur(v,1.2)*41+blur(v,5)*125
 t=np.clip((np.arange(z.shape[0])-bbox[1])/(bbox[3]-bbox[1]),0.,1.)[:,None,None]
 rgb=(1-t)*np.array(colors[0])+t*np.array(colors[1])+(gy*68+gx*43+grain)[...,None]
 bg=Image.new('RGBA',can.size)
 for r,off,col in [(8,8,(1,1,1)),(4,6,(35,20,11)),(2,3,(97,63,35)),(1,1,(24,18,11))]:
  a=Image.new('RGBA',can.size,col)
  a.putalpha(Image.fromarray(np.uint8(255*np.clip(blur(np.roll(mask,off,axis=0),r)*2.2,0,1))))
  bg.alpha_composite(a)
 fg=Image.fromarray(np.uint8(np.clip(rgb,0,255))).convert('RGBA');fg.putalpha(can);bg.alpha_composite(fg)
 bg=bg.crop((bbox[0]-15,bbox[1]-11,bbox[2]+15,bbox[3]+22))
 return bg.resize((int(bg.width*stretch/2),bg.height//2),Image.Resampling.LANCZOS)
def line(d,p,w=3,c='#d8bc83'):d.line(p,c,w,joint="curve")
def plate(n,word):
 size=(780,132)
 art=metal(size,[71,61,42])
 d=ImageDraw.Draw(art)
 for i,c in [(0,'#130f0b'),(3,'#917b52'),(5,'#382a19'),(9,'#bc9e67'),(11,'#211a11'),(15,'#655439')]:
  d.rectangle((i,i,779-i,131-i),outline=c,width=3)
 for i in range(62):
  x=random.randint(22,748);y=random.randint(20,109)
  line(d,[(x,y),(x+random.randint(2,23),y+random.randint(-6,6))],1,random.choice(['#8c7b54','#231c13']))
 for y in (27,104):
  for x in [26,753]:
   d.ellipse((x-7,y-7,x+7,y+7),fill='#171410',outline='#ad9467',width=2)
   line(d,[(x-3,y-2),(x+4,y+2)],2,'#695034')
 for r,col in [(48,'#a0814a'),(45,'#22180f'),(41,'#615039'),(39,'#292518')]:d.ellipse((94-r,66-r,94+r,66+r),fill=col)
 c='#ddbf7d'

 if n=="multiplayer":
  for x,y,r in [(77,59,7),(111,59,7),(94,51,10)]:
   d.ellipse((x-r,y-r,x+r,y+r),outline=c,width=3)
   d.arc((x-r-5,y+r+4,x+r+5,y+r+28),180,360,fill=c,width=4)
 elif n=="hunt_again":
  d.arc((70,42,118,90),-48,252,fill=c,width=6)
  d.polygon([(80,35),(98,44),(81,55)],fill=c)
 elif n=="resume":
  d.polygon([(82,43),(119,66),(82,89)],fill=c)
 elif n=="main_menu":
  line(d,[(66,63),(94,40),(122,63)],5,c)
  line(d,[(74,58),(74,87),(87,87),(87,69),(101,69),(101,87),(114,87),(114,58)],4,c)
 elif n=="back":
  line(d,[(96,44),(73,66),(96,88)],5,c)
  line(d,[(75,66),(119,66)],5,c)
 elif n=="connect":
  line(d,[(90,44),(113,66),(90,88)],5,c)
  line(d,[(70,66),(113,66)],5,c)
 text=letter(word,'Times New Roman Bold.ttf',49,([255,239,192],[224,179,116]),1,4)
 art.alpha_composite(text,(172,(132-text.height)//2))
 art.resize((390,66),Image.Resampling.LANCZOS).save(out/(n+'.png'))

for key in ["multiplayer","resume","main_menu","back","connect","hunt_again"]:
 plate(key,key.replace("_"," ").upper())
