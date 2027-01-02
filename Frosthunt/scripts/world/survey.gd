extends RefCounted
# Reconstruct one walk before the hunt. Only the host selects routes.
# The shared survey is never updated from a moving animal.
var points=PackedVector3Array()
var prints=PackedFloat32Array()
var rng=RandomNumberGenerator.new()

func build(pack,land,reader,feeding):
	rng.randomize()
	for d in pack:
		var path=route(d,land)
		# A spawn on an isolated ledge has no usable back trail. Start
		# that animal at its validated feeding site and reconstruct there.
		if path.size()<7:
			d.p=feeding[d.id]
			d.home=d.p
			d.goal=d.p
			d.waypoint=d.p
			path=route(d,land)
		# A second isolated site can still have no trail. Keep the bones at
		# the feeding site instead of indexing an empty route.
		if path.is_empty():path.append(d.p)
		points.append(path[-1])
		if d.kind.feeding_bones:prints.append_array(PackedFloat32Array([path[-1].x,path[-1].z,d.id*2.4,2.5,2.,rng.randf(),-INF,d.id]))
		# The last point holds the ribs. Alternate feet heading away from them.
		for i in range(path.size()-2,0,-1):
			var p=path[i]
			var dir=path[i-1]-p
			var yaw=atan2(-dir.x,-dir.z)
			var side=i%2
			d.kind.survey_feet(self,reader,land,d,p,yaw,side)

func impression(reader,land,d,p,yaw,foot_flags,size):
	var flags=d.kind.print_flags|foot_flags|(reader.soil(land,p)<<4)
	prints.append_array(PackedFloat32Array([p.x,p.z,yaw,size,0.,flags,-INF,d.id]))

func route(d,land):
	var best=[]
	var score=-INF
	var spin=rng.randf()*TAU
	for attempt in 36:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,spin+attempt*2.4)
		var side=dir.cross(Vector3.UP)
		var path=[d.p]
		var bend=rng.randf_range(-4.,4.)
		var offset=0.
		for i in range(1,35):
			offset+=d.kind.survey_step if d.kind.survey_step>0. else rng.randf_range(2.6,3.6)
			var shift=0. if d.kind.survey_step>0. else (.19 if i%2 else -.19)
			var p=d.p+dir*offset+side*(bend*sin(offset*.067)+shift)
			if maxf(absf(p.x),absf(p.z))>land.extent-60.:break
			p=land.walk(p)
			# Prints are projected onto soil and cannot follow a deck above it.
			if absf(p.y-land.h(p.x,p.z))>.05:break
			if p.y<20.3 or not land.accessible(p) or p.distance_to(path[-1])>5.5:break
			path.append(p)
			if i<6:continue
			var gap=110.
			for other in points:gap=minf(gap,p.distance_to(other))
			var value=minf(85.,offset)+gap*.6-minf(20.,land.gradient(p).length()*45.)
			if value<=score:continue
			if land.hidden(p) or land.hidden(path[-2]):value-=34.
			if value>score:
				# Leave a clear approach behind the ribs. A valid point can still
				# have a tree or boulder between the viewer and the first clue.
				var approach=p+(p-path[-2]).normalized()*1.4
				if not land.clear_line(approach+Vector3.UP*1.67,p+Vector3.UP*.22):continue
				best=path.duplicate()
				score=value
			if score>142.:return best
	return best
