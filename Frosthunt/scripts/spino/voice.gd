extends RefCounted

const PLATE=preload("res://textures/caller/spinosaurus.png")
const LURES=[preload("res://audio/spino/lure0.wav"),preload("res://audio/spino/lure1.wav"),preload("res://audio/spino/lure2.wav")]
const STEPS=[preload("res://audio/spino/step0.wav"),preload("res://audio/spino/step1.wav"),preload("res://audio/spino/step2.wav"),preload("res://audio/spino/step3.wav")]
const CALL=0
const WARN=1
const SNAP=2
const PAIN=3
const HUFF=4
const CALLS=[
	[preload("res://audio/spino/call0.wav"),preload("res://audio/spino/call1.wav"),preload("res://audio/spino/call2.wav")],
	[preload("res://audio/spino/warn0.wav"),preload("res://audio/spino/warn1.wav"),preload("res://audio/spino/warn2.wav")],
	[preload("res://audio/spino/snap0.wav"),preload("res://audio/spino/snap1.wav"),preload("res://audio/spino/snap2.wav")],
	[preload("res://audio/spino/pain0.wav"),preload("res://audio/spino/pain1.wav"),preload("res://audio/spino/pain2.wav")],
	[preload("res://audio/spino/huff0.wav"),preload("res://audio/spino/huff1.wav"),preload("res://audio/spino/huff2.wav")]
]
const REACH=[285.,130.,68.,180.,48.]
const GAIN=[-6.,-5.,-4.,-6.,-10.]

# Host chooses each take and pitch once. Keep the random stream separate
# from hunt decisions. Exhaust the bank before repeating a performance.
static func emit(game,d,kind):
	if not d.has("voices"):d.voices={}
	var state=d.voices.get(kind,{bag=[],last=-1})
	var rng=game.cue_rng
	if state.bag.is_empty():
		state.bag=range(CALLS[kind].size())
		for i in range(state.bag.size()-1,0,-1):
			var j=rng.randi_range(0,i)
			var temp=state.bag[i]
			state.bag[i]=state.bag[j]
			state.bag[j]=temp
		if state.bag.back()==state.last:state.bag.reverse()
	state.last=state.bag.pop_back()
	d.voices[kind]=state
	var pitch=rng.randf_range(.93,1.045)
	var mouth=d.p+d.eye_offset.rotated(Vector3.UP,d.a)
	game.hunt_event(game.animal_call,d.id,mouth,kind,d.id,state.last,pitch)
	return CALLS[kind][state.last].get_length()/pitch

static func play(game,at,kind,take,pitch,d=null):
	if kind<0 or kind>=CALLS.size() or take<0 or take>=CALLS[kind].size():return
	# Cut a call short when the jaws close or the animal changes its mind.
	# Fade over the transient so the interrupted vocal never clicks.
	if d!=null and is_instance_valid(d.get("voice_audio")):
		var previous=d.voice_audio
		var fade=previous.create_tween()
		fade.tween_property(previous,"volume_db",-60.,.085)
		fade.tween_callback(previous.queue_free)
	var audio=game.sample_sound(CALLS[kind][take],at,false,GAIN[kind],pitch,REACH[kind],true,true)
	if d!=null:
		d.voice_audio=audio
		d.call_start=game.elapsed
		# The final bank reflection continues after the throat closes.
		d.calling_until=game.elapsed+(CALLS[kind][take].get_length()-.84)/pitch if kind==CALL else 0.

static func call_pose(d,now):
	if now>=d.get("calling_until",0.):return 0.
	var phase=(now-d.call_start)/(d.calling_until-d.call_start)
	var swell=smoothstep(0.,.34,phase)*(1.-smoothstep(.52,1.,phase))
	return swell*(.48+.045*sin(phase*TAU*13.))
