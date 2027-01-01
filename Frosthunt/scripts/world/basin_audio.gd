extends Node

const BEDS={
	"jungle":preload("res://audio/ambient/blackwater/jungle.ogg"),
	"marsh":preload("res://audio/ambient/blackwater/marsh.ogg"),
	"frogs":preload("res://audio/ambient/blackwater/frogs.ogg"),
	"falls":preload("res://audio/ambient/blackwater/falls.ogg"),
	"cave":preload("res://audio/ambient/blackwater/cave.ogg"),
	"metal":preload("res://audio/ambient/blackwater/metal.ogg")
}
const BUZZ=preload("res://audio/ambient/blackwater/buzz.wav")
const LEAVES=preload("res://audio/ambient/blackwater/leaves.wav")
const CRY=preload("res://audio/ambient/blackwater/cry.wav")
const SPLASH=preload("res://audio/ambient/blackwater/splash.wav")
const ROOF=preload("res://audio/ambient/blackwater/roof.wav")
# Interior bounds in world space, including the lower lab and access ramp.
const ROOMS=[
	AABB(Vector3(-580,59,-58),Vector3(20,8,10)),
	AABB(Vector3(-573,55,-68),Vector3(4,8,10)),
	AABB(Vector3(-579,55,-77),Vector3(16,5,10)),
	AABB(Vector3(-27.5,19,503.6),Vector3(15,7,10.8)),
	AABB(Vector3(38.6,29.6,76.6),Vector3(6.8,4,6.8))
]
const CAVERN=AABB(Vector3(10,18,-609),Vector3(18,7,15))
var frozen=false
const WINTER_OUTDOOR_DB=8.
const WINTER_CALLS=[
	preload("res://audio/ambient/chickadee0.wav"),
	preload("res://audio/ambient/chickadee1.wav"),
	preload("res://audio/ambient/chickadee2.wav")
]
var last_call=-1
var breeze=.38
var breeze_goal=.38
var breeze_time=0.
const WINTER={
	"spruce":preload("res://audio/ambient/spruce.wav"),
	"gust":preload("res://audio/ambient/spindrift.wav"),
	"ice":preload("res://audio/ambient/icefield.wav"),
	"metal":BEDS.metal,"cave":BEDS.cave
}
var volcanic=false
const ISLAND={
	"surf":preload("res://audio/ambient/surf.wav"),
	"vent":preload("res://audio/ambient/vent.wav"),
	"caldera":preload("res://audio/ambient/caldera.wav"),
	"wind":preload("res://audio/ambient/forest.wav"),
	"falls":BEDS.falls,"metal":BEDS.metal,"cave":BEDS.cave,"jungle":BEDS.jungle
}
var rng=RandomNumberGenerator.new()
var loops={}
var targets={}
var wet=0.
var inside=0.
var cave=0.
var falls=0.
var next_event=0.
var next_quiet=0.
var quiet=0.
var sample_in=0.

func _ready():
	rng.randomize()
	next_event=rng.randf_range(6.,16.)
	next_quiet=rng.randf_range(52.,100.)
	var beds=WINTER if frozen else ISLAND if volcanic else BEDS
	for key in beds:
		var player=AudioStreamPlayer.new()
		player.stream=beds[key]
		if key in ["gust","spruce","ice","vent","caldera","wind","surf"]:
			player.stream=player.stream.duplicate()
			player.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			player.stream.loop_end=roundi(player.stream.get_length()*player.stream.mix_rate)
		player.volume_db=-80.
		if key=="frogs":player.pitch_scale=.77
		add_child(player)
		loops[key]=player

func coverage(p,box):
	var edge=(p-box.position).min(box.end-p)
	return smoothstep(-1.3,.75,minf(edge.x,minf(edge.y,edge.z)))

# Sample the same trees as the rendered forest, including across tile edges.
func woodland(p,land):
	var density=0.
	var margin=Vector3(24,0,24)
	var lo=land.tile(p-margin)
	var hi=land.tile(p+margin)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for tree in land.trees(Vector2i(x,z)):
				var d2=p.distance_squared_to(Vector3(tree.x,tree.y,tree.z))
				if d2<576.:density+=1.-smoothstep(64.,576.,d2)
				if density>=7.:return 1.
	return smoothstep(0.,7.,density)

func locate(p,land):
	if frozen:
		var pt=Vector2(p.x,p.z)
		var shelter=1.-smoothstep(3.,10.,pt.distance_to(Vector2(0,187)))
		inside=1.-smoothstep(6.,19.,pt.distance_to(Vector2(555,-660)))
		cave=coverage(p,AABB(Vector3(-561,87,-310),Vector3(22,17,60)))
		var frost=maxf(land.moisture(p.x,p.z),cave)
		frost=maxf(frost,1.-smoothstep(14.,48.,pt.distance_to(Vector2(-605,166))))
		# Match the tree mask, including clearings on the frozen lake.
		var region=land.zone(p.x,p.z)
		var trees=region.r*(1.-smoothstep(.05,.36,region.a))*(1.-frost)
		var outside=1.-maxf(cave,maxf(inside,shelter))
		var exposure=lerpf(.083,.123,smoothstep(42.,136.,p.y))
		targets={gust=exposure*(1.-.68*trees)*lerpf(.11,1.,outside),
			spruce=.112*trees*outside,ice=.094*frost*(1.-maxf(inside,shelter)),
			cave=.14*cave,metal=.16*inside}
		return
	if volcanic:
		var pt=Vector2(p.x,p.z)
		var nearest=INF
		for pool in [Vector2(657,-545),Vector2(685,-508),Vector2(611,-532),Vector2(685,-596)]:
			nearest=minf(nearest,pt.distance_to(pool))
		var heat=1.-smoothstep(7.,43.,nearest)
		var rim=1.-smoothstep(180.,850.,pt.distance_to(Vector2(0,-390)))
		var shore=smoothstep(985.,1200.,pt.length())*(1.-smoothstep(21.,41.,p.y))
		inside=1.-smoothstep(6.,36.,minf(pt.distance_to(Vector2(637,43)),pt.distance_to(Vector2(0,-99))))
		cave=coverage(p,AABB(Vector3(-592,69,-809),Vector3(24,10,76)))
		falls=1.-smoothstep(7.,92.,pt.distance_to(Vector2(736,530)))
		var canopy=maxf(woodland(p,land),1.-smoothstep(61.,250.,pt.distance_to(Vector2(740,557))))
		var outdoors=(1.-inside*.82)*(1.-cave)*(1.-heat*.8)
		targets={surf=shore*.32,caldera=.09+rim*.24,wind=(.72+shore*1.54)*(1.-cave*.96),vent=.28*heat,
			cave=cave,metal=inside*.77,falls=falls*.8,jungle=.61*canopy*outdoors}
		return
	# Blackwater packs marsh density into 14% of the green channel.
	wet=smoothstep(.008,.13,land.zone(p.x,p.z).g)
	inside=0.
	for box in ROOMS:inside=maxf(inside,coverage(p,box))
	cave=coverage(p,CAVERN)
	falls=1.-smoothstep(6.,89.,p.distance_to(Vector3(-3,21,-605)))
	var outside=(1.-.84*inside)*(1.-.88*cave)*(1.-.71*falls)
	targets={
		"jungle":sqrt(1.-.965*wet)*outside*.76,
		"marsh":sqrt(wet)*outside,
		"frogs":wet*outside*.84,
		"falls":falls*falls*(1.-.84*cave),
		"cave":cave,
		"metal":inside
	}

func accent(game,p):
	var heading=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)
	var pitch=rng.randf_range(.88,1.08)
	# No random movement or electrical cues in the volcanic reserve.
	if volcanic:return
	if frozen:
		# Calls come from the treeline. Keep them away from open ice and interiors.
		if targets.spruce<.025:return
		var at=p+heading*16.
		var region=game.valley.zone(at.x,at.z)
		if region.r<.32 or region.a>.36 or game.valley.moisture(at.x,at.z)>.1:return
		if last_call<0:last_call=rng.randi_range(0,WINTER_CALLS.size()-1)
		else:last_call=(last_call+rng.randi_range(1,WINTER_CALLS.size()-1))%WINTER_CALLS.size()
		at.y=game.valley.h(at.x,at.z)+6.
		game.sample_sound(WINTER_CALLS[last_call],at,false,-14.+WINTER_OUTDOOR_DB,pitch,46.)
		return
	if inside>.65:
		if rng.randf()<.45:
			game.sample_sound(BUZZ,p+heading*2.,false,-2.,pitch,10.)
		else:
			game.sample_sound(ROOF,p+heading*2.+Vector3.UP*2.,false,-5.,pitch,12.)
	elif cave<.1 and falls<.45:
		if wet>.5 and rng.randf()<.66:
			# Only place a splash where there is actually water.
			for i in 8:
				var at=p+heading.rotated(Vector3.UP,i*2.4)*rng.randf_range(6.,17.)
				if game.valley.h(at.x,at.z)<20.:
					at.y=20.
					game.sample_sound(SPLASH,at,false,2.,pitch,32.,true)
					break
		elif wet>.5 or rng.randf()<.55:
			game.sample_sound(LEAVES,p+heading*5.+Vector3.UP*4.,false,1.,pitch,20.)
		else:
			game.sample_sound(CRY,p+heading*26.+Vector3.UP*6.,false,5.,pitch,70.)

func advance(game,p,dt,dip):
	sample_in-=dt
	if sample_in<=0.:
		locate(p,game.valley)
		sample_in=.1
	next_event-=dt
	next_quiet-=dt
	quiet=maxf(0.,quiet-dt)
	if next_quiet<=0.:
		quiet=rng.randf_range(3.,6.)
		next_quiet=rng.randf_range(70.,148.)
	if next_event<=0. and quiet<=0. and dip<.5:
		accent(game,p)
		next_event=rng.randf_range(13.,36.)
	# Wind changes independently of the loop points. Crossfade sheltered and
	# exposed terrain separately so a sudden move indoors still sounds local.
	if frozen:
		breeze_time-=dt
		if breeze_time<=0.:
			breeze_time=rng.randf_range(5.,16.)
			breeze_goal=rng.randf_range(.18,.39) if breeze_goal>.45 else rng.randf_range(.56,1.)
		breeze=lerpf(breeze,breeze_goal,1.-exp(-dt*.38))
	# Fade in linear amplitude. Stop decoding inaudible layers.
	var alpha=1.-exp(-dt*2.)
	var gain=db_to_linear(-dip)
	for key in loops:
		var stream=loops[key]
		var target=targets[key]*gain
		if frozen and key in ["gust","spruce","ice"]:
			target*=db_to_linear(WINTER_OUTDOOR_DB)
		if frozen and key in ["gust","spruce"]:
			target*=breeze*(.32 if quiet>0. else 1.)
		if quiet>0. and key in ["jungle","marsh","frogs"]:target*=.045
		var level=lerpf(db_to_linear(stream.volume_db),target,alpha)
		if level<.001 and target<.001:
			if stream.playing:stream.stop()
			stream.volume_db=-80.
			continue
		stream.volume_db=linear_to_db(level)
		if not stream.playing and DisplayServer.get_name()!="headless":
			stream.play(rng.randf()*stream.stream.get_length())

func _exit_tree():
	stop_all()

func stop_all():
	for player in loops.values():
		player.stop()
		player.stream=null
