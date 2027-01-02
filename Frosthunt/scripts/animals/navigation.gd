extends RefCounted
const Water=preload("res://scripts/animals/water.gd")
var draft:float
var grade_limit:float # Plan with a margin of 10% below the maximum slope.

# Route points need the same vertical support as the moving body.
func surface(land,p):
	return Water.support(land,land.floor_at(p),draft)

# Subdivide lunges as well as ordinary steps so no animal tunnels through
# a solid. Resolve decks first, then apply the species' floating height.
static func step(land,p,kind):
	var feet=land.walk(p,true,kind.body_radius,null,true)
	return Water.support(land,feet,kind.float_depth)

static func travel(land,before:Vector3,target:Vector3,kind):
	var delta=target-before
	delta.y=0.
	var count=maxi(1,ceili(delta.length()/.22))
	var p=before
	for i in count:
		var next=step(land,p+delta/count,kind)
		if Vector2(next.x-p.x,next.z-p.z).length_squared()>.28*.28:break
		if is_finite(kind.max_grade_squared) and next.y>land.water_level(next) and land.gradient(next).length_squared()>kind.max_grade_squared:break
		if land.push_stones(next,kind.body_radius-.01)!=next:break
		if land.district and land.district.crosses_model(p,next):break
		p=next
	return p


# Sweep the animal's width, not a line from its eyes. Gather once per
# decision so all candidate headings use the same nearby obstacles.
var rocks=[]
var discs=[]
var start:Vector3
var radius:float

func collect(land,p:Vector3,reach:float,pad:float):
	discs.clear()
	rocks.clear()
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
				discs.append(Vector3(offset.x,pad+.26*t.w,offset.y))

func clearance(dir:Vector3,reach:float,origin:Vector3)->float:
	var free=reach
	for tree in discs:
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

func clear_leg(land,a:Vector3,b:Vector3)->bool:
	var delta=Vector3(b.x-a.x,0.,b.z-a.z)
	var length=delta.length()
	if length<.01:return true
	if clearance(delta/length,length,a)<length-.001:return false
	if is_finite(grade_limit) and b.y>land.water_level(b) and land.gradient(b).length_squared()>grade_limit:return false
	return not land.district or not land.district.blocked(a+Vector3.UP,b+Vector3.UP)

func arc(land,d,end:Vector3)->PackedVector3Array:
	var delta=end-start
	var partial_path=PackedVector3Array()
	var lateral=delta.cross(Vector3.UP).normalized()*d.get("pass_side",d.side)
	for width in [1.6,2.5,3.6,5.,7.,9.]:
		for sign_ in [1.,-1.]:
			var points=PackedVector3Array()
			var prev=start
			for i in range(1,LEGS+1):
				var t=float(i)/LEGS
				var p=surface(land,start+delta*t+lateral*(sign_*width*4.*t*(1.-t)))
				if not clear_leg(land,prev,p):break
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

# Each animal owns its own planner. Time accrues only during locomotion,
# so resting, feeding and listening cannot trigger recovery.
var last_goal=Vector3.INF
var best_distance=INF
var stalled=0.
var recovery=0.
var blocked=0.

# Shared entry point for ground movement. Species supply their goal and
# turn rate. A tactical heading can override the direct bearing in clear space.
var direction=Vector3.ZERO
var waypoint=Vector3.ZERO
var bearing=Vector3.ZERO

func guide(game,d,goal:Vector3,dt:float,reach=5.5,interval=.28,desired=Vector3.ZERO)->Vector3:
	d.avoid-=dt
	var tactical=desired!=Vector3.ZERO
	var changed=goal.distance_squared_to(last_goal)>2.25
	if monitor(d,goal,dt) or changed or (tactical and desired.dot(bearing)<.94):
		d.avoid=0.
	if d.avoid<=0.:
		bearing=desired if tactical else d.hunt.flat(goal-d.p)
		direction=course(game,d,goal,bearing,minf(reach,d.p.distance_to(goal)))
		waypoint=d.waypoint
		d.avoid=interval
	d.waypoint=waypoint
	d.steering=desired if tactical and direction.dot(bearing)>.99999 else direction
	return d.steering

func monitor(d,goal:Vector3,dt:float)->bool:
	var distance=d.p.distance_to(goal)
	if goal.distance_squared_to(last_goal)>2.25:
		last_goal=goal
		best_distance=INF
		stalled=0.
		blocked=0.
		recovery=0.
	recovery=maxf(0.,recovery-dt)
	if distance<best_distance-.45:
		best_distance=distance
		stalled=0.
	else:stalled+=dt
	if stalled<3. and blocked<.35:return false
	recovery=1.2
	blocked=0.
	stalled=0.
	best_distance=distance
	d.erase("pass_side")
	d.erase("path_plan")
	return true

# Never move into another living animal. Allow animals already too close
# (for example after a spawn) to move apart.
func space_free(pack,d,next:Vector3)->bool:
	for other in pack:
		if other.id==d.id or other.hp<=0.:continue
		var gap=other.p.distance_squared_to(next)
		var minimum=d.kind.body_radius+other.kind.body_radius
		if gap<minimum*minimum and gap<other.p.distance_squared_to(d.p):return false
	return true

# Stamp nearby footprints into a bounded A* grid. Shorten the path with
# exact sweeps so a diagonal shortcut cannot cut a corner.
const CELL=.8
func cell(v:Vector3)->Vector2i:
	return Vector2i(roundi(v.x/CELL),roundi(v.z/CELL))

func search(land,end:Vector3)->PackedVector3Array:
	var grid=AStarGrid2D.new()
	var target=cell(end-start)
	grid.region=Rect2i(Vector2i.ZERO,Vector2i.ONE).expand(target).grow(11)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for t in discs:
		var c=cell(t)
		var r=ceili((t.y+.25)/CELL)
		for x in range(c.x-r,c.x+r+1):
			for z in range(c.y-r,c.y+r+1):
				var id=Vector2i(x,z)
				if grid.region.has_point(id) and Vector2(x*CELL-t.x,z*CELL-t.z).length_squared()<pow(t.y+.22,2):
					grid.set_point_solid(id)
	for rock in rocks:
		var bounds=rock.bounds.grow(radius+.3)
		var lo=cell(bounds.position-start).max(grid.region.position)
		var hi=cell(bounds.end-start).min(grid.region.end-Vector2i.ONE)
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var p=start+Vector3(x*CELL,0,z*CELL)
				if rock.push(p,radius+.24)!=p:grid.set_point_solid(Vector2i(x,z))
	grid.set_point_solid(Vector2i.ZERO,false)
	var raw=grid.get_id_path(Vector2i.ZERO,target,true)
	var result=PackedVector3Array()
	var prev=start
	var i=0
	while i<raw.size()-1:
		var next=i
		for j in range(raw.size()-1,i,-1):
			var id=raw[j]
			var p=end if id==target else surface(land,start+Vector3(id.x*CELL,0,id.y*CELL))
			if not clear_leg(land,prev,p):continue
			result.append(p)
			prev=p
			next=j
			break
		if next==i:break
		i=next
	return result

func course(game,d,goal:Vector3,desired:Vector3,reach:float)->Vector3:
	var land=game.valley
	var pad=d.kind.body_radius+.32
	draft=d.kind.float_depth
	grade_limit=d.kind.max_grade_squared*.81
	var delta=Vector3(goal.x-d.p.x,0.,goal.z-d.p.z)
	var distance=delta.length()
	if distance<.01:
		d.waypoint=d.p
		return Vector3.ZERO
	var direct=delta/distance
	var length=minf(distance,HORIZON)
	# Include the widest lateral offset even on a short approach.
	collect(land,d.p,sqrt(length*length+81.),pad)
	# Give neighbours room before they converge on the same gap.
	var repel=Vector3.ZERO
	for other in game.pack:
		if other.id==d.id or other.hp<=0.:continue
		var offset=other.p-start
		if absf(offset.y)>3. or offset.length_squared()>100.:continue
		var gap=offset.length()
		var width=d.kind.body_radius+other.kind.body_radius
		if gap<width+5.:
			repel-=d.hunt.flat(offset)*(1.-smoothstep(width,width+5.,gap))
		if recovery<=0. and (offset.dot(direct)<0. or other.speed>.3 or gap>width+2.):continue
		discs.append(Vector3(offset.x,d.kind.body_radius+other.kind.body_radius+.32,offset.z))
	var spacing=repel.limit_length(.4)
	desired=(desired+spacing).normalized()
	var plan=d.get("path_plan")
	if plan!=null:
		if plan.goal.distance_to(goal)>1.5 or plan.origin.distance_to(start)>HORIZON+4.:
			plan=null
		else:
			# Start turning before reaching the next corner, but never cut
			# across a rock to skip it.
			var near=clampf(d.speed*.16+.45,.65,2.6)
			while plan.points.size()>1 and start.distance_to(plan.points[0])<near:
				if not clear_leg(land,start,plan.points[1]):break
				plan.points.remove_at(0)
			if start.distance_to(plan.points[0])<near or not clear_leg(land,start,plan.points[0]):
				plan=null
	var end=surface(land,start+direct*length)
	var free=clearance(direct,length,start)
	if plan==null and free<length-.01 and length>2.:
		# In dense cover a single arc often leads into a second barrier.
		var simple=recovery<=0. and discs.size()+rocks.size()<10
		var points=arc(land,d,end) if simple else PackedVector3Array()
		if points.size()<LEGS:
			var path=search(land,end)
			if not path.is_empty():points=path
		if not points.is_empty():plan={goal=goal,origin=start,points=points}
	d.path_plan=plan
	if plan!=null:
		var next=plan.points[0]
		var heading=d.hunt.flat(next-start)
		# Follow the checked route through narrow gaps.
		d.waypoint=next
		var shifted=(heading+spacing).normalized()
		var step=minf(reach,start.distance_to(next))
		if clearance(shifted,step,start)>=step:return shifted
		return heading
	var heading=steer(land,d,desired,reach)
	d.waypoint=end
	if free<length-.01 or heading.dot(direct)<.995:
		d.waypoint=surface(land,start+heading*clearance(heading,reach,start))
	return heading

func steer(land,d,desired:Vector3,reach:float)->Vector3:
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
		if is_finite(grade_limit):
			var ground=surface(land,start+candidate*minf(free,4.5))
			if ground.y>land.water_level(ground) and land.gradient(ground).length_squared()>grade_limit:continue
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
