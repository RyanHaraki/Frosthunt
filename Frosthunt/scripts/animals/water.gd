extends RefCounted

# Positions are foot anchors, including on decks. Keep them on the bed
# until the body floats. A network snapshot already carries this height.
static func support(land,p:Vector3,draft:float)->Vector3:
	p.y=maxf(p.y,land.water_level(p)-draft)
	return p

static func sample(land,d,host=true):
	var draft=d.kind.float_depth
	d.p=support(land,d.p,draft)
	var depth=(land.water_level(d.p)-d.p.y)/draft
	d.wade=smoothstep(.02,1.,depth)
	d.swim=smoothstep(.75,1.,depth)
	# A sprint can carry more momentum into a steep bank than ordinary
	# ground braking can absorb. Limit it as the feet lose contact.
	if host and d.speed>d.kind.swim_speed:
		d.speed=lerpf(d.speed,d.kind.swim_speed,smoothstep(.65,.95,depth))

# Apply drag to the requested speed, never compound it on the current
# velocity. A slow animal can still approach the shore at walking pace.
static func pace(d,speed:float)->float:
	var cruise=d.kind.swim_speed
	return lerpf(speed,minf(cruise,speed*.78),d.wade)

static func stroke(game,d,r,distance,forward):
	var beat=int(d.phase/PI)
	var previous=r.get_meta("paddle",beat)
	r.set_meta("paddle",beat)
	if beat==previous or d.swim<=.5 or d.speed<.3 or distance>54.:return
	var side=forward.cross(Vector3.UP)*(1. if beat%2 else -1.)
	var at=d.p+side*d.kind.body_radius
	if DisplayServer.get_name()!="headless" and distance<game.foot_spray.RANGE:
		game.foot_spray.ripple(Vector3(at.x,game.water_level(at),at.z),1.4+d.kind.body_radius)
	game.splash(at,false,-8.,game.cue_rng.randf_range(.61,.76),54.,true,false,-forward,.8)
