extends RefCounted
# A search can turn the sight cone, but never samples a hunter position.
const DURATION=3.6
const BREATHS=[.58,2.15]
var active=false
var time=0.
var lift=0.
var take=-1
var side=1.
var start_yaw=0.
var yaw=0.
var updated=false

func search(game,d,dt):
	if not active:
		active=true
		time=0.
		start_yaw=d.hunt.head_yaw
		side=signf(start_yaw) if absf(start_yaw)>.28 else (1. if game.cue_rng.randf()<.5 else -1.)
	updated=true
	var before=time
	time+=dt
	# Look one way, pause to inhale, then sweep past center and sample again.
	yaw=lerpf(start_yaw,side*.66,smoothstep(0.,.64,time))
	yaw=lerpf(yaw,-side*.81,smoothstep(1.18,2.2,time))
	yaw=lerpf(yaw,0.,smoothstep(2.91,DURATION,time))
	lift=0.
	for at in BREATHS:
		var t=time-at
		lift+=smoothstep(-.16,.22,t)*(1.-smoothstep(.32,.81,t))
		if before<at and time>=at and d.get("dive",0.)<.15:
			take=(take+game.cue_rng.randi_range(1,2))%3 if take>=0 else game.cue_rng.randi_range(0,2)
			var pitch=d.kind.sniff_pitch*game.cue_rng.randf_range(.94,1.06)
			game.hunt_event(game.sniff,game.sight_eye(d),take,pitch)
	return time<DURATION

func finish_tick(h,dt):
	if updated:
		updated=false
		h.head_yaw=yaw
		active=time<DURATION
	elif active or lift>0.:
		active=false
		lift=move_toward(lift,0.,dt*5.)
		h.head_yaw=move_toward(h.head_yaw,0.,dt*3.)

# Reuse the living head slot. Ordinary yaw stays unchanged. A value
# outside [-PI,PI] stores 8 bits of lift plus the signed bearing.
func encode(angle):
	if lift<=0.:return angle
	return 8.*(1+roundi(lift*255.))+angle

func decode(value):
	var band=roundi(value/8.)
	lift=maxi(0,band-1)/255.
	return value-8.*band
