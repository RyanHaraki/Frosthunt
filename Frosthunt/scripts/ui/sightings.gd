extends RefCounted
# Local to the hunter. The map gets value copies, never pack references.
var pins={}
var estimates={}
# Create a single survey for the whole hunt. Do not sample moving animals
# when opening the map, travelling, respawning or joining a hunt in progress.
func survey(pack,land):
	var rng=RandomNumberGenerator.new()
	rng.randomize()
	var points=PackedVector3Array()
	for d in pack:
		var best=d.p
		var best_score=-INF
		for attempt in 80:
			var p=d.p+Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(60.,150.)
			if maxf(absf(p.x),absf(p.z))>1940.:continue
			var gap=110.
			for other in points:gap=minf(gap,Vector2(p.x-other.x,p.z-other.z).length())
			var score=gap+(20. if land.h(p.x,p.z)>20.35 else 0.)
			if score>best_score:
				best_score=score
				best=p
			if score>=130.:break
		points.append(land.ground(best.x,best.z))
	return points

func load_survey(points):
	for i in points.size():
		if not pins.has(i):estimates[i]=points[i]

func clear_marker(index):
	pins.erase(index)
	estimates.erase(index)
	dwell.erase(index)

var dwell={}
var next_scan=0.
func in_lens(game,point):
	var cam=game.cam
	if cam.is_position_behind(point):return false
	var half_size=cam.get_viewport().get_visible_rect().size*.5
	var px=(cam.unproject_position(point)-half_size)*360./half_size.y
	if game.optic.visible:return px.length()<296.
	if game.glass.visible:return Vector2(absf(px.x)-211.,px.y).length()<309.
	# A peripheral glimpse is not enough to establish a location.
	return Vector2(px.x/365.,px.y/237.).length_squared()<1.

func clear(game,p):
	return visibility(game,p)>0.

func visibility(game,p):
	if not in_lens(game,p):return 0.
	var origin=game.cam.global_position
	if not game.valley.clear_line(origin,p):return 0.
	return game.valley.foliage_visibility(origin,p)

func observe(game,active):
	if not active:
		dwell.clear()
		return
	if game.elapsed<next_scan:return
	var scan_dt=minf(.15,game.elapsed-next_scan+.066)
	next_scan=game.elapsed+.066
	for i in game.pack.size():
		var r=game.models[i]
		var dist=game.cam.global_position.distance_to(r.global_position)
		if not r.visible or game.pack[i].hp<=0 or dist>=game.valley.spot_limit(game.cam.global_position,r.global_position):
			dwell.erase(i)
			continue
		var chest=r.get_node("Core").global_transform*Vector3(0.,0.,-.39)
		var head=r.get_node("Skull").global_transform*Vector3(0.,.03,-.16)
		var body_visible=visibility(game,chest)
		var head_visible=visibility(game,head)
		var zoomed=game.glass.visible or game.optic.visible
		var quality=maxf(body_visible,head_visible)
		if quality<=0.:
			dwell.erase(i)
			continue
		var needed=.2 if zoomed else .33
		if body_visible<=0.:needed+=.18
		needed+=smoothstep(72.,game.valley.IDENTIFY,dist)*(.45 if zoomed else .95)
		if not dwell.has(i):dwell[i]=0.
		else:dwell[i]+=quality*scan_dt
		if dwell[i]>=needed:
			estimates.erase(i)
			pins[i]=r.global_position
