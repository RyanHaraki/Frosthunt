var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	var u=players[1]
	var errors=[]
	var poses=0
	for angle in [-65,-45,45,65,0,95]:
		for noise in [0.,4.,18.]:
			var d=beast(0)
			d.p=Vector3(0,190,0)
			d.a=0.
			u.p=d.p+Vector3.FORWARD.rotated(UP,deg_to_rad(angle))*86.
			u.noise=noise
			u.low=noise==4.
			tick+=6
			raptors.behavior.sense(d)
			var expected=abs(angle)>30 and abs(angle)<70 and noise>0.
			if (d.hunt.glance_left>0.)!=expected:errors.append([angle,noise,"trigger"])
			if not expected:continue
			var where=u.p
			for j in 15:
				raptors.behavior.turn_head(d,1./60.)
				var r=models[0]
				raptors.gait.pose(d,r,d.p,.23,.09,valley,elapsed)
				var look=-r.get_node("Skull").global_basis.z
				look.y=0.
				if look.normalized().dot(gaze(d))<.99999:errors.append("skull")
				poses+=1
			if not senses_at(d,u.p,u.low,noise,false,false)[3]>DIRECT_DOT:errors.append("focus")
			if d.hunt.quarry:errors.append("auto quarry")
			u.p=d.p+Vector3.BACK*50
			tick+=6
			raptors.behavior.sense(d)
			if d.hunt.glance_at!=where:errors.append("unseen")
			for j in 85:raptors.behavior.turn_head(d,1./60.)
			if abs(d.hunt.head_yaw)>.12:errors.append("reset")
	var count=0
	for b in valley.brush(Vector2i(-8,-4)):
		var d=beast(0)
		d.p=valley.ground(b.x,b.y+14.)
		d.a=1.
		u.p=valley.ground(b.x,b.y-14.)
		u.noise=18.
		u.low=false
		if not valley.screened(hunter_eye(u.p,false),sight_eye(d)):continue
		raptors.behavior.sense(d)
		if d.hunt.glance_left>0.:errors.append("cover")
		count+=1
	print("poses ",poses," cover ",count," errors ",errors)
	get_tree().quit(0 if errors.is_empty() and poses==120 and count>0 else 1)
