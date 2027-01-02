extends RefCounted

# Positions are foot anchors, including on decks. Keep them on the bed
# until the body floats. A network snapshot already carries this height.
static func support(land,p:Vector3,draft:float)->Vector3:
	p.y=maxf(p.y,land.water_level(p)-draft)
	return p

static func sample(land,d,host=true):
	var draft=d.kind.float_depth
	var level=land.water_level(d.p)
	if not host:
		# Network poses already include the vertical displacement.
		d.dive=maxf(0.,level-draft-d.p.y)
	elif d.get("dive",0.)>0.:
		# Navigation resolves obstacles at the surface. Lower the actual
		# body (including hit volumes) only as far as the bed permits.
		var bed=land.floor_at(d.p).y
		d.dive=clampf(d.dive,0.,maxf(0.,level-draft-bed-.06))
		d.p.y=maxf(bed,level-draft-d.dive)
	else:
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
	var depth=d.get("dive",0.)
	var previous_depth=r.get_meta("submerged",depth)
	r.set_meta("submerged",depth)
	if distance<54. and previous_depth>.55 and depth<=.55 and d.swim>.5:
		game.splash(d.p+forward*2.,false,-1.,.64,54.,true,false,forward,2.4)
	if depth>.55:
		# A submerged animal leaves no trace. Only the first upward pass
		# through the surface band can leave a small ring behind the sail.
		var rising=previous_depth>1.88 and depth<=1.88 and depth>=1.5
		if rising and distance<game.foot_spray.RANGE and game.elapsed>=r.get_meta("next_wake",0.):
			r.set_meta("next_wake",game.elapsed+10.)
			var at=d.p-forward*1.3
			at.y=game.water_level(at)
			game.foot_spray.ripple(at,.82)
		return
	var beat=int(d.phase/PI)
	var previous=r.get_meta("paddle",beat)
	r.set_meta("paddle",beat)
	if beat==previous or d.swim<=.5 or d.speed<.3 or distance>54.:return
	var side=forward.cross(Vector3.UP)*(1. if beat%2 else -1.)
	var at=d.p+side*d.kind.body_radius
	if DisplayServer.get_name()!="headless" and distance<game.foot_spray.RANGE:
		game.foot_spray.ripple(Vector3(at.x,game.water_level(at),at.z),1.4+d.kind.body_radius)
	game.splash(at,false,-8.,game.cue_rng.randf_range(.61,.76),54.,true,false,-forward,.8)
