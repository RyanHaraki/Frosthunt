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

func clearance(dir:Vector3,reach:float,origin:Vector3)->float:
	var free=reach
	for tree in trees:
		var offset=Vector3(tree.x+start.x-origin.x,0.,tree.z+start.z-origin.z)
		var ahead=offset.dot(dir)
		if ahead<=0.:continue
		var across=offset.x*dir.z-offset.z*dir.x
		var chord=tree.y*tree.y-across*across
		if chord>0.:free=minf(free,maxf(0.,ahead-sqrt(chord)))
	for rock in rocks:
		free=rock.clearance(origin,dir,free,radius)
	return free

# Plan a bow around the obstruction. Check every chord, including the
# return to the original course, before committing to either side.
const HORIZON=32.
const LEGS=6

func clear_leg(land,a:Vector3,b:Vector3,herd:bool)->bool:
	var delta=Vector3(b.x-a.x,0.,b.z-a.z)
	var length=delta.length()
	if length<.01:return true
	if clearance(delta/length,length,a)<length-.001:return false
	if herd and (b.y<19.7 or land.gradient(b).length_squared()>.42):return false
	return not land.district or not land.district.blocked(a+Vector3.UP,b+Vector3.UP)

func arc(land,d,end:Vector3,herd:bool)->PackedVector3Array:
	var delta=end-start
	var partial_path=PackedVector3Array()
	var lateral=delta.cross(Vector3.UP).normalized()*d.get("pass_side",d.side)
	for width in [1.6,2.5,3.6,5.,7.,9.]:
		for sign_ in [1.,-1.]:
			var points=PackedVector3Array()
			var prev=start
			for i in range(1,LEGS+1):
				var t=float(i)/LEGS
				var p=land.floor_at(start+delta*t+lateral*(sign_*width*4.*t*(1.-t)))
				if not clear_leg(land,prev,p,herd):break
				points.append(p)
				prev=p
			if points.size()==LEGS:
				d.pass_side=int(sign_)*d.get("pass_side",d.side)
				return points
			# A second obstruction may block the return leg. Follow only
			# the verified portion, then plan again from the far side.
			if points.size()>=3 and points.size()>partial_path.size():
				partial_path=points
	return partial_path

func course(land,d,goal:Vector3,desired:Vector3,reach:float,pad:float,herd=false)->Vector3:
	var delta=Vector3(goal.x-d.p.x,0.,goal.z-d.p.z)
	var distance=delta.length()
	if distance<.01:
		d.waypoint=d.p
		return Vector3.ZERO
	var direct=delta/distance
	var length=minf(distance,HORIZON)
	# Include the widest lateral offset even on a short approach.
	collect(land,d.p,sqrt(length*length+81.),pad)
	var plan=d.get("path_plan")
	if plan!=null:
		if plan.goal.distance_to(goal)>1.5 or plan.origin.distance_to(start)>HORIZON+4.:
			plan=null
		else:
			# Start turning before reaching the next corner, but never cut
			# across a rock to skip it.
			var near=clampf(d.speed*.16+.45,.65,2.6)
			while plan.points.size()>1 and start.distance_to(plan.points[0])<near:
				if not clear_leg(land,start,plan.points[1],herd):break
				plan.points.remove_at(0)
			if start.distance_to(plan.points[0])<near or not clear_leg(land,start,plan.points[0],herd):
				plan=null
	var end=land.floor_at(start+direct*length)
	var free=clearance(direct,length,start)
	if plan==null and free<length-.01 and length>2.:
		var points=arc(land,d,end,herd)
		if not points.is_empty():plan={goal=goal,origin=start,points=points}
	d.path_plan=plan
	if plan!=null:
		var next=plan.points[0]
		var heading=d.hunt.flat(next-start)
		# Preserve herd spacing without letting it cancel the detour.
		var spacing=(desired-direct).limit_length(.45) if herd else Vector3.ZERO
		var adjusted=(heading+spacing).normalized()
		var step=minf(reach,start.distance_to(next))
		d.waypoint=next
		return adjusted if clearance(adjusted,step,start)>=step else heading
	var heading=steer(land,d,desired,reach,herd)
	d.waypoint=end
	if free<length-.01 or heading.dot(direct)<.995:
		d.waypoint=land.floor_at(start+heading*clearance(heading,reach,start))
	return heading

func steer(land,d,desired:Vector3,reach:float,herd:bool)->Vector3:
	desired=Vector3(desired.x,0.,desired.z).normalized()
	if reach<.01 or desired==Vector3.ZERO:return desired
	var best=-INF
	var result=desired
	var preferred=d.get("pass_side",d.side)
	var side=0
	# Prefer the direct route. Keep the chosen side until the body clears
	# the obstacle, but allow a switch if another object closes that gap.
	for angle in [0.,.24,-.24,.48,-.48,.75,-.75,1.05,-1.05,1.38,-1.38,1.7,-1.7,2.15,-2.15,2.65,-2.65]:
		var candidate=desired.rotated(Vector3.UP,angle*preferred)
		var free=clearance(candidate,reach,start)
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
