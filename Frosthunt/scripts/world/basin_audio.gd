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
	for key in BEDS:
		var player=AudioStreamPlayer.new()
		player.stream=BEDS[key]
		player.volume_db=-80.
		if key=="frogs":player.pitch_scale=.77
		add_child(player)
		loops[key]=player

func coverage(p,box):
	var edge=(p-box.position).min(box.end-p)
	return smoothstep(-1.3,.75,minf(edge.x,minf(edge.y,edge.z)))

func locate(p,land):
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
	# Fade in linear amplitude. Stop decoding inaudible layers.
	var alpha=1.-exp(-dt*2.)
	var gain=db_to_linear(-dip)
	for key in loops:
		var stream=loops[key]
		var target=targets[key]*gain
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
