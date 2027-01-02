extends SceneTree
# Real Frostpine reed fan. Reproduce from the hunter camera and both rigs.
func _initialize():run.call_deferred()
func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(8317)
	game.start(0,0,3)
	game.set_physics_process(false)
	var v=game.valley
	var u=game.players[1]
	var patch=v.brush(Vector2i(-8,-4)).filter(func(b):return b.distance_to(Vector2(-905.2858,-457.905))<.01)
	if patch.size()!=1 or v.fern_sites.has(patch[0]):
		push_error("Frostpine reed fixture moved")
		quit(1)
		return
	var site=v.ground(patch[0].x,patch[0].y)
	var dir=Vector3.FORWARD.rotated(Vector3.UP,PI/4.)
	u.p=v.floor_at(site-dir*1.8)
	u.low=true
	u.noise=0.
	var errors=[]
	for slot in [0,24]:
		for distance in [9.,20.]:
			var d=game.beast(slot)
			d.p=v.floor_at(site+dir*distance)
			d.a=PI*1.25+(.73 if distance==9. else 0.)
			game.pack[slot]=d
			d.kind.animate(game,d,game.models[slot],d.p,0.,0.,dir,distance,1./60.)
			var eye=game.hunter_eye(u.p,true)
			var head=game.sight_eye(d)
			if not v.clear_line(eye,head):errors.append("terrain masks regression")
			var sample=game.senses_at(d,u.p,true,0.,false,false)
			if sample[3]<=game.sight_dot(false) or sample[1]:errors.append("bad test bearing or sound")
			if sample[0] or sample[5]!=0. or not v.screened(head,eye):errors.append([slot,distance,sample])
			# No predator or herd warnings. Test actual repeated perception.
			var pack=game.pack
			game.pack=[d]
			for i in 100:
				game.tick+=6
				game.elapsed+=.1
				if slot==0:game.raptors.behavior.sense(d)
				else:d.kind.herd.sense(game,d)
			game.pack=pack
			if slot==0:
				if d.hunt.quarry or d.traces[1].weight>0.:errors.append("raptor acquired")
				d.traces[1].weight=1.
				d.traces[1].stamp=game.tick
				if game.raptors.behavior.identified(d,1):errors.append("identified shooter in cover")
			elif d.herd.confidence>0. or d.herd.flight>0.:errors.append("herd acquired")
			print(d.species," range ",distance+1.8," visibility ",sample[5]," heard ",sample[1])
	print("Grass sight errors ",errors)
	quit(int(not errors.is_empty()))
