extends RefCounted

const RANGE=230.
const WINDOW=14.
var rng=RandomNumberGenerator.new()

func calm(d):
	return d.hp>0 and d.hunt.mode=="roam" and not d.prey and d.mem<=0. and d.look<=0. and d.stun<=0. and d.cool<=0. and d.lunge<=0. and d.fury<=0.

# A raptor counts nearby calls from the whole party, never a hunter ID.
func hear(d,source,now,land):
	if not calm(d):return
	var distance=d.p.distance_to(source)
	if distance>RANGE:return
	var recent=d.get("calls_heard",[])
	while not recent.is_empty() and now-recent.front()>WINDOW:recent.pop_front()
	# Only the six newest calls matter once the flight chance reaches its cap.
	if recent.size()>=6:recent.pop_front()
	recent.append(now)
	d.calls_heard=recent
	if recent.size()>=3 and rng.randf()<minf(.92,.56+.16*(recent.size()-3)):
		d.erase("reply")
		d.erase("detour")
		d.hunt.flee_from(d,land,d.p-source,null,false)
		return
	if d.has("reply") or now-d.get("called_at",-100.)<6.:return
	var chance=lerpf(.91,.40,smoothstep(65.,RANGE,distance))
	if rng.randf()>chance:return
	d.reply={at=now+distance/343.+rng.randf_range(1.45,4.1),source=source,approach=rng.randf()<.65}

func destination(d,source,land):
	var delta=source-d.p
	delta.y=0.
	if delta.length()<28.:return null
	var side=1. if rng.randf()<.5 else -1.
	for i in 6:
		var offset=delta.rotated(Vector3.UP,side*rng.randf_range(.18,.45))*rng.randf_range(.6,.82)
		var point=land.walk(d.p+offset)
		var gap=Vector2(point.x-source.x,point.z-source.z).length()
		if gap>=18. and gap<delta.length()*.8 and point.y>20.3 and land.accessible(point):
			return point
		side=-side
	return null

func update(game,d):
	if not d.has("reply") and not d.has("detour"):return
	# Real sight, noise and danger always override curiosity.
	if not calm(d):
		d.erase("reply")
		d.erase("detour")
		return
	if not d.has("reply") or game.elapsed<d.reply.at:return
	var reply=d.reply
	d.erase("reply")
	d.kind.behavior.voice(d)
	d.call_wait=rng.randf_range(48.,96.)
	if not reply.approach:return
	var site=destination(d,reply.source,game.valley)
	if site!=null:
		d.detour={site=site,next=0.,remaining=d.p.distance_to(site)/1.38+14.}
		if d.has("range_plan"):
			d.range_plan.next=0.
			d.range_plan.pause=0.

# Reuse the normal patrol steering and collision checks at walking speed.
func walking(d,territories,dt):
	if not d.has("detour"):return false
	var route=d.detour
	var distance=d.p.distance_to(route.site)
	route.remaining-=dt
	if route.remaining<=0. or distance<3.:
		d.erase("detour")
		return false
	route.next-=dt
	if route.next<=0. or d.p.distance_to(d.goal)<1.8:
		route.next=6.
		d.goal=territories.waypoint(d,route.site,distance)
	return true
