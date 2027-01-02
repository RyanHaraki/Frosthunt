extends RefCounted

# The host picks a submerged path. Guests receive the actual foot height,
# including each brief rise. Never use a hidden hunter's live position here.
const MIN_TIME=11.
const MAX_TIME=17.
const DEEP=2.58
const COVER=4.99
var duration=0.
var side=1.
var waypoint=Vector3.ZERO
var course_until=0.
var sightings=[]
var crest=0.

static func depth(land,p):
	return land.water_level(p)-land.h(p.x,p.z)

func begin(land,d):
	duration=randf_range(MIN_TIME,MAX_TIME)
	side=1. if randf()<.5 else -1.
	waypoint=d.p
	course_until=0.
	crest=randf_range(1.55,1.78)
	sightings=[randf_range(3.1,5.2)]
	if randf()<.58:sightings.append(duration-randf_range(3.,4.4))
	choose_course(land,d,0.)
	# Start from the shelf only if a submerged route is within reach.
	if depth(land,waypoint)<COVER:return 0.
	return duration

func draft(elapsed):
	# Neither the head nor the back should break the surface.
	for moment in sightings:
		var offset=elapsed-moment
		if absf(offset)<1.2:
			return lerpf(crest,DEEP,smoothstep(.22,1.2,absf(offset)))
	return DEEP

func choose_course(land,d,elapsed):
	# Trace the deep channel across the last bearing. Prefer a lateral
	# pass at a distance, then close in from the flank on the last leg.
	var h=d.hunt
	var bearing=h.flat(d.goal-d.p)
	var flank=bearing.cross(Vector3.UP)*side
	var forward=Vector3.FORWARD.rotated(Vector3.UP,d.a)
	var radius=lerpf(16.,10.,elapsed/duration)
	var best=-INF
	var floor_depth=minf(COVER,depth(land,d.p))
	waypoint=d.p
	for i in 16:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/16.)
		for step in range(1,11):
			var p=d.p+dir*step
			var water=depth(land,p)
			if water<floor_depth-.015:break
			var gap=h.flat_distance(p,d.goal)
			if gap<7.5:break
			var score=step*.28-absf(gap-radius)*.53
			if water<COVER:score-=20.+(COVER-water)*10.
			score+=dir.dot(flank)*1.85+dir.dot(forward)*.9
			if score>best:
				best=score
				waypoint=p
	if (waypoint-d.p).dot(flank)<0.:side=-side
	course_until=elapsed+randf_range(3.4,5.)

func swim(game,d,dt):
	var h=d.hunt
	var elapsed=duration-h.timer
	if elapsed>=course_until or d.navigation.blocked>.3:
		choose_course(game.valley,d,elapsed)
	var gap=h.flat_distance(waypoint,d.p)
	if gap<.65:
		course_until=minf(course_until,elapsed+.5)
		d.speed=0.
		# Keep the sail broadside during the rise. Turn toward the
		# hunter only once the animal has slipped back under.
		if d.get("dive",0.)>2.25:h.turn(d,h.flat(d.goal-d.p),dt,.72)
	else:
		h.move_to(game,d,dt,minf(3.35,gap*1.6),waypoint)
	d.dive=move_toward(d.get("dive",0.),draft(elapsed),dt*2.2)
