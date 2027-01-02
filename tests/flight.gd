var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	seed(350)
	var errors=[]
	var runs=0
	for base in [Vector2(-940,-385),Vector2(490,437),Vector2(1994,1994)]:
		for i in 8:
			var d=beast(0)
			d.p=valley.walk(Vector3(base.x,0,base.y))
			var origin=d.p
			var dir=Vector3.FORWARD.rotated(UP,i*PI/4)
			players[1].p=origin-dir*12.
			players[1].noise=0.
			d.mobility=[.49,.78,.85,1.][i%4]
			startled(d,1,dir,51,false)
			if d.hunt.flight_range!=0.:errors.append("near miss")
			startled(d,1,dir,51,true)
			var target=d.hunt.flight_range
			startled(d,1,dir,52,false)
			if target<=valley.sight or d.hunt.flight_range!=target:errors.append("wound priority")
			for j in 4000:
				tick+=1
				think(d,1./60.)
				if d.hunt.mode!="escape":break
			var distance=Vector2(d.p.x-origin.x,d.p.z-origin.z).length()
			if distance<target or d.hunt.mode=="escape" or d.p.distance_to(players[1].p)<valley.sight:
				errors.append([base,i,distance,target,d.p])
			runs+=1
	for side in [-1.,1.]:
		var d=beast(0)
		d.p=Vector3(0,190,0)
		d.a=0.
		d.speed=5.3
		d.hunt.mode="stalk"
		d.hunt.quarry=true
		d.prey=1
		d.life=players[1].life
		d.mem=4.
		players[1].p=d.p+Vector3.RIGHT*side*25.
		for j in 24:
			d.p.z-=d.speed/60.
			tick+=1
			if j%6==0:raptors.behavior.sense(d)
			raptors.behavior.turn_head(d,1./60.)
		if d.fresh<=0. or d.goal!=players[1].p:errors.append("lost visual contact")
		raptors.gait.pose(d,models[0],d.p,0.,0.,valley,elapsed)
		var skull=-models[0].get_node("Skull").global_basis.z
		if gaze(d).dot(sight_eye(d).direction_to(d.goal))<.99 or skull.dot(gaze(d))<.99:errors.append("side gaze")
	print("flight runs ",runs," issues ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
