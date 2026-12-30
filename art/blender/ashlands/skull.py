"""Ossuary. Distances run from the back of the skull towards the nose."""
def skull():
    cheek,bone=41,42
    # Rear temple, orbit, antorbital opening and nostril share their borders.
    # Each panel has a brow, a cheek and a recessed, open rim.
    sections=[(0,1.78,3.44,1.32),(1.6,1.46,4.03,2.05),
              (3.27,1.81,3.93,1.88),(6.45,1.14,2.88,1.26),(8.52,1.04,2.18,.65)]
    openings=[
        [(.24,2.14),(.68,1.88),(1.21,1.95),(1.28,2.68),(1.33,3.41),(.89,3.54),(.38,3.22),(.21,2.74)],
        [(1.93,2.33),(2.25,1.99),(2.52,2.08),(2.9,2.93),(2.84,3.48),(2.43,3.71),(1.98,3.47),(1.84,2.96)],
        [(3.62,2.25),(4.41,1.79),(5.98,1.67),(6.11,2.03),(5.82,2.31),(4.65,2.86),(3.97,3.19),(3.57,2.94)],
        [(6.77,1.97),(7.38,1.75),(8.02,1.72),(8.21,1.89),(8.01,2.07),(7.54,2.29),(6.97,2.44),(6.74,2.28)]]
    def point(d,h,s=1,inset=0):
        for a,b in zip(sections,sections[1:]):
            if d<=b[0]+.001:
                w=a[3]+(b[3]-a[3])*(d-a[0])/(b[0]-a[0])
                return V((1+s*(w-inset),h,-19.6-d))
    def patch(points,shade=1):
        tints[len(faces)]=(shade,shade,shade)
        face(points,cheek,[((-p.z-19.6)/8.6,1-p.y/4.45) for p in points])
    for k,(a,b) in enumerate(zip(sections,sections[1:])):
        d,lo,hi,_=a
        e,low,high,_=b
        mid=(d+e)*.5
        outer=[(d,lo),(mid,(lo+low)*.5-.08),(e,low),(e,(low+high)*.5),
               (e,high),(mid,(hi+high)*.5+(.23 if k==1 else .05)),(d,hi),(d,(lo+hi)*.5)]
        for s in signs:
            border=[point(u,v,s,.19 if i in (0,1,2,4,5,6) else 0) for i,(u,v) in enumerate(outer)]
            lip=[point(u,v,s,-.12 if i>=4 else 0) for i,(u,v) in enumerate(openings[k])]
            centre=sum(lip,V())/8
            inner=[p.lerp(centre,.14)-X*s*.24 for p in lip]
            for i in range(8):
                j=(i+1)%8
                patch([border[i],border[j],lip[j],lip[i]])
                patch([lip[i],lip[j],inner[j],inner[i]],.65)
                # The inner table leaves a hollow cavity between the cheeks.
                face([inner[i],inner[j],border[j]-X*s*.24,border[i]-X*s*.24],bone)
            for i,j in [(0,1),(1,2),(4,5),(5,6)]:
                def ridge(p):
                    return V((1,p.y+(.23 if i>=4 else -.09),p.z))
                face([border[i],border[j],ridge(border[j]),ridge(border[i])],bone)
            if k in (0,3):
                for i,j in ([(6,7),(7,0)] if k==0 else [(2,3),(3,4)]):
                    p,q=border[i],border[j]
                    face([p,q,V((1,q.y,q.z)),V((1,p.y,p.z))],bone)
        solid((1,(hi+high)*.25,-19.6-mid),(a[3]+b[3]-.28,(hi+high)*.5,e-d))
    # Paired mandibles fuse at the chin. Vary socket depth and leave broken teeth.
    for s in signs:
        jaw=[(0,.88,1.12,.94),(1.1,.83,1.71,.89),(2.4,.52,1.82,.58),
             (4.1,.36,1.59,.46),(6.3,.21,1.22,.32),(7.8,.22,.77,.29),(8.54,.29,.17,.34)]
        rings=[]
        for d,y,w,r in jaw:
            centre=V((1+s*w,y,-19.6-d))
            rings.append([centre+V((cos(i*tau/7)*r*.77,sin(i*tau/7)*r,0)) for i in range(7)])
        skin(rings,bone,4)
        for ring in [rings[0],rings[-1]]:
            face(ring,bone,[(.5+.46*cos(i*tau/7),.5+.46*sin(i*tau/7)) for i in range(7)])
        # Broad quadrate meets the jaw joint below the rear temple.
        rod((1+s*1.54,1.92,-20.66),(1+s*1.61,1.15,-20.45),.29,bone,7,.42)
        for j in range(13):
            d=3.56+j*.385
            h=1.81-.21*min(d-3.27,3.18)-.05*max(0,d-6.45)
            root=point(d,h,s,.31)
            length=.15 if (j+2*s)%7==0 else .42+.135*sin(j*2.2+s)
            rod(root+Y*.09,root-Y*length+Z*.09,.135,bone,6,.023)
            if j%4!=1 and j<12:
                for a,b in zip(jaw,jaw[1:]):
                    if a[0]<=d+.16<b[0]:
                        f=(d+.16-a[0])/(b[0]-a[0])
                        y,w,r=[u+(v-u)*f for u,v in zip(a[1:],b[1:])]
                        p=V((1+s*w,y+r,-19.76-d))
                        rod(p-Y*.13,p+Y*(.24+.08*cos(j)),.085,bone,5,.018)
