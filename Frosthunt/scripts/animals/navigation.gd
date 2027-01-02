extends RefCounted

# Sweep the animal's width, not a line from its eyes. Gather once per
# decision so all candidate headings use the same nearby obstacles.
var rocks=[]
var trees=[]
var start:Vector3
var radius:float

func collect(land,p:Vector3,reach:float,pad:float):
	start=p
	radius=pad
	var margin=Vector3.ONE*(reach+pad+6.)
	var lo=land.tile(p-margin)
	var hi=land.tile(p+margin)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var q=Vector2i(x,z)
			for rock in land.stones(q):
				var bounds=rock.bounds
				if absf(bounds.get_center().x-p.x)>bounds.size.x*.5+reach+pad:continue
				if absf(bounds.get_center().z-p.z)>bounds.size.z*.5+reach+pad:continue
				rocks.append(rock)
			for t in land.trees(q):
				var offset=Vector2(t.x-p.x,t.z-p.z)
				if offset.length_squared()>(reach+pad+1.)**2:continue
				trees.append(Vector3(offset.x,pad+.26*t.w,offset.y))

func clearance(dir:Vector3,reach:float)->float:
	var free=reach
	for tree in trees:
		var ahead=tree.dot(dir)
		if ahead<=0.:continue
		var across=tree.x*dir.z-tree.z*dir.x
		var chord=tree.y*tree.y-across*across
		if chord>0.:free=minf(free,maxf(0.,ahead-sqrt(chord)))
	for rock in rocks:
		free=rock.clearance(start,dir,free,radius)
	return free

func steer(land,d,desired:Vector3,reach:float,pad:float,herd=false)->Vector3:
	desired=Vector3(desired.x,0.,desired.z).normalized()
	if reach<.01 or desired==Vector3.ZERO:return desired
	collect(land,d.p,reach,pad)
	var best=-INF
	var result=desired
	var preferred=d.get("pass_side",d.side)
	var side=0
	# Prefer the direct route. Keep the chosen side until the body clears
	# the obstacle, but allow a switch if another object closes that gap.
	for angle in [0.,.24,-.24,.48,-.48,.75,-.75,1.05,-1.05,1.38,-1.38,1.7,-1.7,2.15,-2.15,2.65,-2.65]:
		var candidate=desired.rotated(Vector3.UP,angle*preferred)
		var free=clearance(candidate,reach)
		if free<minf(.35,reach):continue
		if herd:
			var ground=land.floor_at(start+candidate*minf(free,4.5))
			if ground.y<19.7 or land.gradient(ground).length_squared()>.42:continue
			if land.district and land.district.blocked(start+Vector3.UP,ground+Vector3.UP):continue
		var score=free/reach-absf(angle)*.29
		if angle<0. and d.has("pass_side"):score-=.32
		if score>best:
			best=score
			result=candidate
			side=int(signf(angle))*preferred
		if free>=reach and angle>=0.:break
	if side:d.pass_side=side
	else:d.erase("pass_side")
	return result
