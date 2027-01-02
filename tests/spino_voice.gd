extends SceneTree
const Voice=preload("res://scripts/spino/voice.gd")
class Demo:
	var cue_rng=RandomNumberGenerator.new()
	var received=[]
	func animal_call(index,at,kind,_listener,take,pitch):
		assert(index==4 and _listener==4 and abs(at.y-22.)<.001 and pitch>.9 and pitch<1.06)
		assert(Voice.CALLS[kind][take])
		received.append(take)
	func hunt_event(callable:Callable,...args:Array):
		callable.callv(args)
func _initialize():go.call_deferred()
func go():
	var m=Demo.new()
	m.cue_rng.seed=55
	var d={id=4,p=Vector3(1,19,3),eye_offset=Vector3(1,3,-2),a=.5}
	for bank in Voice.CALLS+[Voice.LURES,Voice.STEPS]:
		for sample in bank:
			assert(sample.loop_mode==AudioStreamWAV.LOOP_DISABLED and sample.get_length()>.35)
	for kind in Voice.CALLS.size():
		var bank=Voice.CALLS[kind]
		m.received=[]
		for i in 300:
			var duration=Voice.emit(m,d,kind)
			assert(duration>0.)
			if i>0:assert(m.received[-1]!=m.received[-2])
			if (i+1)%bank.size()==0:
				var trip=m.received.slice(-bank.size())
				for k in bank.size():assert(trip.has(k))
	print("voice banks, clips, take variety, cue replication passed")
	var dino={}
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	for take in Voice.CALLS[Voice.CALL].size():
		Voice.play(game,Vector3.ZERO,Voice.CALL,take,1.,dino)
		var mid=lerpf(dino.call_start,dino.calling_until,.45)
		assert(Voice.call_pose(dino,mid)>.4)
		assert(Voice.call_pose(dino,dino.calling_until)==0.)
		Voice.play(game,Vector3.ZERO,Voice.SNAP,0,1.,dino)
		assert(Voice.call_pose(dino,mid)==0.)
	print("Spinosaurus voice timing passed")
	quit()
