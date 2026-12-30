"""Two bone cells. The cheek uses the same profile coordinates as the skull."""
from PIL import Image, ImageDraw
import numpy as np
import random


def skull_tiles(atlas):
    rng=random.Random(430)
    samples=np.random.default_rng(159)
    y,x=np.mgrid[:512,:512]
    for cell in (9,10):
        light=np.zeros((512,512))
        for size,weight in [(6,16),(18,11),(53,9),(128,9),(512,8)]:
            patch=samples.normal(0,weight,(size,size)).astype('f')
            light+=np.array(Image.fromarray(patch).resize((512,512),Image.Resampling.BICUBIC))
        light-=np.clip((y-330)/165,0,1)*46
        if cell==9:
            for u,v,w,h in [(70,277,44,110),(151,222,45,99),(266,254,97,76),(405,274,56,45)]:
                d=np.hypot((x-u)/w,(y-v)/h)
                light-=np.clip(1.35-d,0,1)*85
                light+=np.exp(-((d-1.17)*9)**2)*16
        rgb=np.array([202,176,136])+light[:,:,None]*[1,1.04,1.1]
        tile=Image.fromarray(rgb.clip(0,255).astype('uint8'))
        ink=ImageDraw.Draw(tile,'RGBA')
        for i in range(1600):
            u,v=rng.randrange(512),rng.randrange(512)
            r=rng.choice([1,1,1,2,3])
            ink.ellipse((u,v,u+r,v+r),fill=(75,44,22,rng.randrange(18,84)))
        for i in range(34):
            u,v=rng.randrange(512),rng.randrange(512)
            du=rng.uniform(-2,2)
            for j in range(rng.randrange(6,32)):
                a,b=u+du+rng.uniform(-3,3),v+rng.uniform(.6,3)
                ink.line((u+1,v,a+1,b),(251,230,181,85))
                ink.line((u,v,a,b),(66,43,30,119))
                u,v=a,b
        if cell==9:
            for u in range(245,486,17):
                v=346+int((u-245)*.12)+rng.randrange(-6,7)
                ink.ellipse((u,v,u+4,v+7),(247,223,171,147))
                ink.ellipse((u,v,u+4,v+5),(67,42,26,137))
        atlas.paste(tile,(cell%4*512,cell//4*512))
