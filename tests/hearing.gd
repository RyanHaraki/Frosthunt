var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	var u=players[1]
	var errors=[]
	# A stationary, crouched hunter scans behind two listeners. Nearby
	# animals get a search point, never an automatic prey lock.
	u.p=valley.ground(0,15)
	u.low=true
	u.noise=0.
	var site=u.p
	switch_radio(1,u.life-1)
	if u.has("switch_noise"):errors.append("stale radio")
	choose_item(8)
	for powered in [true,false]:
		toggle_radio()
		if radio_on!=powered:errors.append("radio power")
		for distance in [18.,18.1]:
			var ear=beast(0)
			ear.a=0.
			ear.p=site+Vector3.FORWARD*distance
			raptors.behavior.sense(ear)
			if (ear.hunt.mode=="search")!=(distance<=18.) or ear.hunt.quarry:errors.append("radio static range")
		elapsed+=.3
	equip(0)
	record_scan(1,u.life-1,0)
	if u.get("scan_noise")!=null:errors.append("stale scan")
	record_scan(1,u.life,0)
	u.p+=Vector3.RIGHT*3.
	record_scan(1,u.life,0)
	if u.scan_noise.origin!=site:errors.append("duplicate scan moved source")
	for i in 3:
		var listener=beast(i)
		listener.a=0.
		listener.p=site+Vector3.FORWARD*[25.,45.,45.1][i]
		raptors.behavior.sense(listener)
		if i==2:
			if listener.hunt.mode=="search":errors.append("out of range")
			listener.p=site+Vector3.FORWARD*44.
			elapsed+=1.
			raptors.behavior.sense(listener)
		if listener.hunt.mode!="search" or listener.goal!=site or listener.hunt.quarry or listener.hunt.head_lead<=0.:
			errors.append(["scanner investigation",i])
		listener.hunt.sound_left=.3
		raptors.behavior.sense(listener)
		if listener.hunt.sound_left>.31:errors.append("repeated scan reaction")
	elapsed+=scanner.SWEEP
	var late=beast(3)
	late.a=0.
	late.p=site+Vector3.FORWARD*40.
	raptors.behavior.sense(late)
	if late.hunt.mode=="search":errors.append("expired scan")
	# Start outside earshot. Enter warning range well before leap distance.
	var attacker=beast(4)
	attacker.p=site
	attacker.a=0.
	attacker.prey=1
	attacker.life=u.life
	attacker.mem=4.
	attacker.hunt.mode="rush"
	u.p=site+Vector3.FORWARD*120.
	attacker.goal=u.p
	tick=0
	raptors.behavior.move_raptor(attacker,1./60.)
	if attacker.cry>0.:errors.append("distant warning wasted")
	u.p=site+Vector3.FORWARD*36.
	attacker.goal=u.p
	raptors.behavior.move_raptor(attacker,1./60.)
	if attacker.cry<=0. or attacker.charge>0.:errors.append("missing early roar")
	attacker.cry=0.
	raptors.behavior.rush_warning(attacker,true)
	if attacker.cry>0.:errors.append("repeated roar")
	raptors.behavior.rush_warning(attacker,false)
	raptors.behavior.rush_warning(attacker,true)
	if attacker.cry<=0.:errors.append("missing second rush")
	if not (run_gain(2.)>run_gain(20.) and run_gain(20.)>run_gain(50.) and RUN_REACH>65.):
		errors.append("running footfall range")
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
			raptors.behavior.sense(d)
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
			raptors.gait.pose(d,r,d.p,0.,0.,valley,elapsed)
			var shift=-side*r.get_node("Skull").position.x
			peak=maxf(peak,shift)
		if peak>.45 and absf(r.get_node("Skull").position.x)<.05:peeks+=1
		else:errors.append(["peek",side,peak])
	print("head leads ",turns," peeks ",peeks," errors ",errors.slice(0,5))
	get_tree().quit(0 if errors.is_empty() else 1)
