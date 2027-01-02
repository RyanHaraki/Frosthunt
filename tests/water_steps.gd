var checked_water=false
func _process(_dt):
	if checked_water or not playing:return
	checked_water=true
	var errors=[]
	for sound in SHALLOW_STEPS+DEEP_STEPS+QUIET_STEPS:
		if sound.loop_mode!=AudioStreamWAV.LOOP_DISABLED or sound.get_length()<.3 or sound.get_length()>1.:
			errors.append(["step duration",sound.resource_path])
	for bank in [SHALLOW_STEPS,DEEP_STEPS,QUIET_STEPS]:
		var previous=water_take(bank,true)
		for i in 20:
			water_take(bank,false)
			var next=water_take(bank,true)
			if next==previous:errors.append("repeated water step")
			previous=next
	for p in [Vector3(0,20.47,80),Vector3(-20,20.65,516)]:
		var deck=valley.walk(p,true)
		if deck.y<20. or splash(deck,true,-10.,1.) or splash(raptors.behavior.raptor_step(p),false,-5.,.8):
			errors.append(["wet deck",deck])
		if boot_contact(deck,Vector3.FORWARD,0.,1,true)!=deck:errors.append("deck offset")
	var spring=valley.walk(Vector3(-464,77.39,-525),true)
	if water_steps(spring)!=DEEP_STEPS or water_steps(Vector3(-464,78,-525))!=null or water_steps(Vector3(-471,77,-525))!=null:
		errors.append(["spring",spring])
	for i in foot_spray.LIMIT+2:
		foot_spray.burst(Vector3(i,20,0),Vector3.FORWARD,1.)
	if foot_spray.pool.size()!=foot_spray.LIMIT or foot_spray.pool[0][0].global_position.x!=foot_spray.LIMIT:
		errors.append("spray reuse")
	var pool=Vector3(-4,19.26,-591)
	if water_steps(valley.walk(pool,true))!=DEEP_STEPS or water_steps(raptors.behavior.raptor_step(pool))!=DEEP_STEPS:
		errors.append(["pool",valley.walk(pool,true)])
	if water_steps(Vector3(0,19.95,0))!=SHALLOW_STEPS or water_steps(Vector3(0,20,0))!=null:
		errors.append("shore")
	for depth in [.05,.74]:
		if water_steps(Vector3(0,20.-depth,0),true)!=QUIET_STEPS:errors.append(["crouch",depth])
	if water_steps(Vector3(0,20.,0),true)!=null:errors.append("dry crouch")
	var critters=preload("res://scripts/world/fauna.gd").new()
	critters.setup(valley)
	var contacts=[]
	critters.wading.connect(func(feet,fast):contacts.append([water_steps(feet),fast]))
	critters.spawn(3,critters.RUNNER,Vector3(0,20.37,0))
	var a=critters.animals[3]
	if critters.step_ok(a,pool,pool):errors.append("runner too deep")
	a.phase=1.5
	a.velocity=Vector3.FORWARD
	critters.animate(a,.03)
	if contacts!=[[SHALLOW_STEPS,false]]:errors.append("runner footfall")
	a.state=critters.DRINK
	for j in 60:critters.animate(a,.03)
	if contacts.size()!=1:errors.append("stationary runner")
	critters.free()
	print("water step errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
