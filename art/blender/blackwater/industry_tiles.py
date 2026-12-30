"""Rolled steel, stamped lids and pulley guards. The atlas has a 22 px gutter."""
def industry_tiles(atlas):
    import numpy as np
    from PIL import Image, ImageDraw
    rng=np.random.default_rng(519)
    y,x=np.indices((512,512))
    def noise(w,h):
        a=rng.standard_normal((h,w)).astype('float32')
        return np.asarray(Image.fromarray(a).resize((512,512),Image.Resampling.BICUBIC))
    def save(index,paint,wear):
        coarse=noise(27,31)
        grain=noise(512,512)
        patina=.68*coarse+.47*noise(153,130)+.26*grain
        rust=np.array([102,53,30])+patina[...,None]*16
        chips=np.clip((patina+wear-1.68)*5,0,1)[...,None]
        pixels=np.array(paint)*(1.-chips)+rust*chips
        pixels+=(grain*8+coarse*6+noise(93,91)*6)[...,None]
        atlas.paste(Image.fromarray(np.uint8(np.clip(pixels,0,255))),(index%4*512,index//4*512))
    for index,colour in [(11,'#9d4c30'),(12,'#456368')]:
        image=Image.new('RGB',(512,512),colour)
        d=ImageDraw.Draw(image)
        d.rectangle((0,102,511,143),'#c4af86')
        d.rectangle((0,94,511,98),'#bdab86')
        d.rectangle((26,0,30,511),'#392f26')
        d.line((31,0,31,511),'#bc9a6a',2)
        # The two pressed ribs match the peaks in the side profile.
        for band in [34,174,334,476]:
            for offset,width,shade in [(-7,6,'#4f382b'),(-3,5,'#99866b'),(0,3,'#e0c8a4'),(4,7,'#645443'),(11,5,'#302821')]:
                d.line((0,band+offset,511,band+offset),shade,width)
        for _ in range(75):
            u,v=rng.integers(18,490,2)
            d.line((u,v,u+rng.integers(-10,10),v+rng.integers(1,28)),'#68432f',1)
        wear=.34*noise(192,7)+.55*noise(16,5)+np.clip((y-404)/90,0,1)
        for band in [34,174,334,476]:wear+=.95*np.exp(-abs(y-band)/12)
        save(index,image,wear)
    lid=Image.new('RGB',(512,512),'#787060')
    d=ImageDraw.Draw(lid)
    def circle(u,v,r,colour):d.ellipse((u-r,v-r,u+r,v+r),colour)
    for r,col in [(230,'#c2b79f'),(224,'#332d25'),(217,'#544b41'),(205,'#897b6a'),(182,'#b2a082'),(177,'#4b4339'),(168,'#716758')]:
        circle(256,256,r,col)
    for u,v,r in [(129,243,36),(399,273,21)]:
        circle(u+2,v+6,r+8,'#38332b')
        circle(u,v,r+5,'#c1ad89')
        circle(u,v,r,'#272421')
        d.regular_polygon((u,v,r-3),8,fill='#827461',outline='#c3b198',width=2)
        d.rectangle((u-r//2,v-3,u+r//2,v+4),'#2c2926')
    save(14,lid,np.clip((np.hypot(x-256,y-256)-132)/76,0,1.1))
    guard=Image.new('RGB',(512,512),'#c18a25')
    d=ImageDraw.Draw(guard)
    for i in range(-2,6):
        u=i*112
        d.polygon([(u,348),(u+51,348),(u-77,505),(u-128,505)],'#312d24')
    for r,col in [(155,'#594124'),(148,'#e0ad41'),(138,'#8f5c1e'),(123,'#342f26'),(113,'#7c6f55'),(93,'#252420'),(85,'#575041')]:
        circle(256,203,r,col)
    for u,v in [(112,100),(400,100),(113,309),(399,309),(204,445),(308,445)]:
        circle(u,v+2,15,'#2b2923')
        d.regular_polygon((u,v,11),6,fill='#7b7363',outline='#cec2ac',width=2)
    save(15,guard,.18+noise(29,25)*.34)
