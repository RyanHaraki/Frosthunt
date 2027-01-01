var range_checked=false
func _process(_dt):
	if not playing or range_checked:return
	range_checked=true
	var errors=[]
	var u=players[1]
	# Neither organ crosses the projectile axis. The near one should still
	# take heat, while the far one is only in range of a charged shot.
	var bolt=weapons[5]
	var path={pose={Core=Transform3D.IDENTITY},p=Vector3.BACK,ray=Vector3.FORWARD,start=1.,
		spans=[[1.,1.4,"Core"]],organs=[]}
	for offset in [.08,.21]:
		path.organs.append([str(offset),"Core",Vector3(offset,0.,-.04),Vector3.ONE*.03,"",14,4.5])
	var burn=anatomy.wound(path,5.,1,bolt)
	var surge=anatomy.wound(path,5.,1,bolt.charge_profile)
	if burn.organs.size()!=1 or surge.organs.size()!=2 or surge.damage<=burn.damage:
		errors.append("thermal spread")
	if burn.has("stop") or burn.has("exit") or burn.bleed!=0.:errors.append("ballistic burn")
	var dummy={wounds=[],hp=100.,mobility=1.}
	apply_injury(dummy,burn,1)
	var after=dummy.hp
	blood_loss(dummy,5.)
	if dummy.hp!=after or dummy.bleeding or dummy.has("vapor"):errors.append("nonfatal burn")
	path.organs[0][2].x=.14
	if anatomy.wound(path,5.,1,bolt).damage>=burn.damage:errors.append("thermal falloff")
	var slug=anatomy.wound(path,5.,1,weapons[0])
	dummy.hp=1.
	apply_injury(dummy,slug)
	if dummy.has("vapor") or not slug.has("stop"):errors.append("bullet after plasma")
	var jump_key=InputEventKey.new()
	jump_key.pressed=true
	jump_key.keycode=KEY_SPACE
	if practice.handle(jump_key):errors.append("range intercepted jump")
	hunt_input(jump_key)
	for j in 18:jump_tick(u,pos,1./60.)
	if absf(u.lift-.72)>.01:errors.append("jump peak")
	hunt_input(jump_key)
	if absf(u.lift-.72)>.01:errors.append("double jump")
	for j in 22:jump_tick(u,pos,1./60.)
	if u.lift!=0. or u.has("rise"):errors.append("landing")
	jump_key.echo=true
	hunt_input(jump_key)
	if u.has("rise"):errors.append("held jump")
	jump_key.echo=false
	jump_key.keycode=KEY_G
	if not practice.handle(jump_key):errors.append("range reset")
	for i in practice.DISTANCES.size():
		practice.lane=i
		practice.spawn()
		var core=models[0].get_node("Core").global_position
		if not valley.clear_line(u.p+UP*1.67,core) or absf(u.p.distance_to(pack[0].p)-practice.DISTANCES[i])>.01:
			errors.append("obstruction or distance %d"%i)
		# Compensate for drop beyond the sight zero to test a torso hit.
		var metres=practice.DISTANCES[i]
		core.y+=4.905*weapons[0].gravity_scale*metres*(metres-weapons[0].zero_distance)/pow(weapons[0].projectile_speed,2)
		u.ammo=5
		u.cd=0.
		fire(1,(core-u.p-UP*1.67).normalized(),false)
		for frame in 40:ballistics(1./60.)
		if practice.hits!=1:errors.append("rifle at %d m"%practice.DISTANCES[i])
	# Fire through the posed mesh, then let the wound settle for a minute.
	for index in [3,4]:
		draw_gear(1,index)
		var limit=28. if index==3 else 14.
		var threshold=11 if index==3 else 6
		for metres in [5,15,25,75]:
			practice.lane=practice.DISTANCES.find(metres)
			for region in ["centre","lung","heart","brain"]:
				practice.spawn()
				var point=models[0].get_node("Core").global_position
				match region:
					"lung":point=models[0].get_node("Core").to_global(Vector3(0,.105,-.57))
					"heart":point=models[0].get_node("Core").to_global(Vector3(0,-.14,-.78))
					"brain":point=models[0].get_node("Skull").to_global(Vector3(0,.093,-.125))
				u.cd=0.
				u.ammo=1 # Isolate a single round even on burst weapons.
				fire(1,(point-u.p-UP*1.67).normalized(),false)
				for frame in 48:ballistics(1./60.)
				var d=pack[0]
				if d.wounds.is_empty():
					errors.append([metres,region,weapon.title,"miss"])
					continue
				var wound=d.wounds[0]
				if wound.depth>.12 or wound.organs.size()>1 or "Brain" in wound.organs or "Heart" in wound.organs:
					errors.append([metres,region,"excess penetration",wound.organs])
				if region=="centre" and (wound.organs or (metres==15 and wound.damage<threshold) or (metres==75 and wound.damage>=threshold)):
					errors.append([metres,"centre damage or depth"])
				if region=="lung" and metres<=25 and wound.organs!=["Left lung"]:
					errors.append([metres,"near lung",wound.organs])
				for step_index in 120:server(.5)
				if d.hp<=0 or d.bleeding or wound.lost>limit+.001:
					errors.append([metres,region,"unbounded bleed"])
				if region=="lung" and metres<=25 and wound.lost<limit-.01:errors.append("lung bleed")
	practice.lane=0
	for i in weapons.size():
		practice.spawn()
		draw_gear(1,i)
		var target=pack[0]
		if weapons[i].energy_bolt:target.hp=1.
		var start=target.p
		var core=models[0].get_node("Core").global_position
		u.ammo=weapons[i].fresh_ammo()
		u.cd=0.
		fire(1,(core-u.p-UP*1.67).normalized(),false)
		for frame in 40:server(1./60.)
		if practice.hits==0 or target.wounds.is_empty() or target.hp>=100 or target.p!=start:
			errors.append("weapon %d"%i)
			continue
		if not weapons[i].energy_bolt:
			var rig=models[0] if target.hp>0 else remains.back().model
			if rig.get_node("Cinder").skin_hits.size()!=target.wounds.size():errors.append("raptor marks %d"%i)
		var g=practice.groups[practice.last]
		if g.pending or g.damage<=0 or (i==2 and (g.strikes<2 or practice.hits!=1)):errors.append("group %d"%i)
		if i==0:
			if target.wounds[0].lost<=0:errors.append("blood loss")
			var event=InputEventKey.new()
			event.keycode=KEY_E
			event.pressed=true
			practice.handle(event)
			var health=target.hp
			server(.5)
			if not exam.visible or health!=target.hp:errors.append("inspection")
			close_exam()
		if weapons[i].energy_bolt and (target.get("vapor")!=1 or remains or models[0].visible):
			errors.append("raptor disintegration")
		if target.hp>0:die(target,1,"Blood loss")
		if practice.cause=="" or u.score!=0:errors.append("death")
	u.cd=0.
	practice.spawn()
	fire(1,Vector3.FORWARD,false)
	if projectiles.is_empty():errors.append("missing bolt")
	practice.spawn()
	if not projectiles.is_empty() or not remains.is_empty() or practice.shots or pack[0].hp!=100 or not plasma_fx.bolts.is_empty():errors.append("reset")
	jump_key.keycode=KEY_H
	practice.handle(jump_key)
	if players.size()!=1 or not practice.hunter or models[0].visible or pack[0].hp>0:errors.append("hunter switch")
	draw_gear(1,0)
	for i in practice.DISTANCES.size():
		practice.lane=i
		practice.spawn()
		var point=practice.hunter.p+Vector3(.035,1.3,0.)
		var metres=practice.DISTANCES[i]
		point.y+=4.905*weapon.gravity_scale*metres*(metres-weapon.zero_distance)/pow(weapon.projectile_speed,2)
		u.cd=0.
		u.ammo=5
		fire(1,(point-u.p-UP*1.67).normalized(),false)
		for frame in 40:server(1./60.)
		if practice.hits!=1 or not practice.hunter.wounds or not "Heart" in practice.hunter.wounds[0].organs:
			errors.append("hunter shot at %d m"%metres)
	jump_key.keycode=KEY_E
	practice.handle(jump_key)
	if not exam.visible or exam.outfit!=practice.hunter.outfit:errors.append("hunter exam")
	close_exam()
	for frame in 300:server(1./60.)
	if practice.hunter.hp!=0 or not practice.actor.rag or practice.cause!="Blood loss" or u.score!=0:errors.append("hunter death")
	if practice.hunter.get("death_impulse",Vector3.ZERO).length()>1.:errors.append("delayed death replayed hit")
	practice.handle(jump_key)
	if not exam.visible or exam.fatal!="Blood loss":errors.append("hunter death exam")
	close_exam()
	# Move inside the first marker so every pellet intersects the torso,
	# including those resolved after lethal damage from the same volley.
	practice.lane=0
	var pistol_kick=0.
	for index in [3,2]:
		practice.spawn()
		draw_gear(1,index)
		var human=practice.hunter
		if index==3:human.hp=1.
		u.p=human.p+Vector3.BACK*2.
		u.cd=0.
		u.ammo=weapons[index].fresh_ammo()
		var aim_point=human.p+UP*1.3
		fire(1,(aim_point-u.p-UP*1.67).normalized(),false)
		server(1./60.)
		var push=human.get("death_impulse",Vector3.ZERO)
		if human.hp>0 or not practice.actor.rag:errors.append("missing impact death %d"%index)
		if practice.actor.skin_hits.size()!=weapons[index].projectiles:errors.append("hunter marks %d"%index)
		if human.wounds.size()!=weapons[index].projectiles or practice.groups[practice.last].pending:
			errors.append("incomplete volley %d"%index)
		if index==3:
			pistol_kick=push.length()
			if pistol_kick<=0.:errors.append("missing pistol kick")
		elif push.dot(Vector3.FORWARD)<=4. or push.length()<=pistol_kick:
			errors.append(["shotgun knockback",push,pistol_kick])
	practice.spawn()
	for slot in [5,3]:
		draw_gear(1,slot)
		u.cd=0.
		u.ammo=weapons[slot].fresh_ammo()
		if slot==3:practice.hunter.hp=1.
		fire(1,(practice.hunter.p+UP*1.3-u.p-UP*1.67).normalized(),false)
		for frame in 15:server(1./60.)
		if slot==5 and (not practice.actor.skin_hits or practice.actor.skin_hits[0][3]>=0.):errors.append("missing scorch")
		if slot==5 and (practice.hunter.hp<=0 or practice.hunter.hp>=100):errors.append("nonlethal plasma hit")
	if not practice.actor.rag or practice.hunter.wounds.size()!=2:errors.append("mixed ragdoll")
	practice.handle(jump_key)
	exam.select(-1)
	if exam.endpoints or not exam.wounds[exam.selected].has("burn_radius"):errors.append("mixed burn report")
	exam.select(1)
	if exam.endpoints.size()!=2:errors.append("mixed bullet report")
	close_exam()
	practice.spawn()
	draw_gear(1,5)
	u.ammo=100
	u.cd=0.
	set_charge(1,5,true)
	elapsed+=1.41
	update_actions(1,u,1.41)
	# Aim at the shin, well outside the vital organs.
	var shin=practice.hunter.p+Vector3(.12,.24,0.)
	fire(1,(shin-u.p-UP*1.67).normalized(),false)
	for frame in 20:server(1./60.)
	if practice.hunter.get("vapor")!=2 or practice.actor.visible or practice.actor.rag:
		errors.append("charged hunter disintegration")
	elif practice.hunter.wounds[0].organs or practice.groups[practice.last].damage!=100:
		errors.append("charged limb damage")
	jump_key.keycode=KEY_E
	practice.handle(jump_key)
	if not exam.visible or not exam.endpoints.is_empty():errors.append("burn inspection")
	exam.toggle_skin()
	exam.toggle_focus()
	close_exam()
	jump_key.keycode=KEY_G
	practice.handle(jump_key)
	if not practice.actor.visible:errors.append("hunter still hidden")
	if practice.actor.skin_hits or practice.actor.sk.get_node("Outfit").material_overlay:errors.append("stale hunter marks")
	if practice.hunter.hp!=100 or practice.hunter.wounds or practice.actor.rag or practice.hits:errors.append("hunter reset")
	jump_key.keycode=KEY_UP
	practice.handle(jump_key)
	if not is_equal_approx(practice.hunter.a,PI*1.25) or not practice.actor.basis.is_equal_approx(Basis(UP,practice.hunter.a)):errors.append("hunter rotation")
	jump_key.keycode=KEY_H
	practice.handle(jump_key)
	if practice.hunter or practice.actor or not models[0].visible or pack[0].hp!=100:errors.append("raptor switch")
	u.cd=0.
	u.ammo=100
	set_charge(1,5,true)
	elapsed+=bolt.charge_seconds
	update_actions(1,u,bolt.charge_seconds)
	var tail=models[0].get_node("Tail").to_global(Vector3(0,.08,1.4))
	fire(1,(tail-u.p-UP*1.67).normalized(),false)
	for frame in 20:server(1./60.)
	if pack[0].get("vapor")!=2 or remains or pack[0].wounds[0].parts!=["Tail"]:
		errors.append("charged raptor tail hit")
	print("Range errors ",errors)
	get_tree().quit(int(not errors.is_empty()))
