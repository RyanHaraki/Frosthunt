var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	var u=players[1]
	var errors=[]
	var turns=0
	for angle in [-170,-115,115,170,180]:
		for level in [1,2]:
			var d=beast(0)
			d.a=0.
			d.p=valley.ground(0,15)
			d.home=d.p
			var start=d.p
			var point=valley.floor_at(start+Vector3.FORWARD.rotated(UP,deg_to_rad(angle))*18.)
			u.p=point
			u.noise=STEP_NOISE[level]
			u.low=false
			record_contact(u,point,level,debris.EXTRA)
			tick=0
			sense(d)
			# Move out of earshot. The animal must remember the contact.
			u.noise=0.
			u.p=valley.ground(800,800)
			var first_turn=-1
			var faced=false
			for frame in 90:
				tick+=1
				elapsed+=1./60.
				think(d,1./60.)
				if absf(d.a)>.001 and first_turn<0:first_turn=frame
				if absf(angle_difference(d.a,deg_to_rad(angle)))<=.10:faced=true
				if not faced and d.p.distance_to(start)>.01:errors.append("moved before facing")
				if frame==8:
					if absf(d.hunt.head_yaw)<.7 or d.p!=start or absf(d.a)>.001:errors.append("head lead")
					if angle!=180 and signf(d.hunt.head_yaw)!=signf(angle):errors.append("side")
				if d.goal!=point or d.hunt.quarry:errors.append("hidden hunter")
			if first_turn==11:turns+=1
			else:errors.append(["body timing",angle,level,first_turn])
			if not faced:errors.append("direction")
	var peeks=0
	for side in [-1,1]:
		var d=beast(0)
		d.a=0.
		d.p=valley.ground(0,15)
		d.goal=valley.ground(0,0)
		d.hunt.tree=true
		d.hunt.flank=side
		var r=models[0]
		var peak=0.
		for frame in 135:
			d.hunt.hold(d,1./60.)
			gait.pose(d,r,d.p,0.,0.,valley,elapsed)
			var shift=-side*r.get_node("Skull").position.x
			peak=maxf(peak,shift)
		if peak>.45 and absf(r.get_node("Skull").position.x)<.05:peeks+=1
		else:errors.append(["peek",side,peak])
	print("head leads ",turns," peeks ",peeks," errors ",errors.slice(0,5))
	get_tree().quit(0 if errors.is_empty() else 1)
