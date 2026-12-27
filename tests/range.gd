var range_checked=false
func _process(_dt):
	if not playing or range_checked:return
	range_checked=true
	var errors=[]
	var u=players[1]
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
	# Same broadside aim at both distances, including the near thigh.
	draw_gear(1,3)
	for metres in [15,75]:
		practice.lane=practice.DISTANCES.find(metres)
		practice.spawn()
		var core=models[0].get_node("Core").global_position
		u.cd=0.
		fire(1,(core-u.p-UP*1.67).normalized(),false)
		for frame in 48:ballistics(1./60.)
		if pack[0].wounds.is_empty():
			errors.append("pistol miss at %d m"%metres)
			continue
		var wound=pack[0].wounds[0]
		if metres==15 and (wound.damage<15 or wound.damage>25 or not "Gut" in wound.organs):
			errors.append("pistol close damage or penetration")
		if metres==75 and wound.damage>=15:errors.append("pistol distance falloff")
	practice.lane=0
	for i in weapons.size():
		practice.spawn()
		draw_gear(1,i)
		var target=pack[0]
		var start=target.p
		var core=models[0].get_node("Core").global_position
		u.ammo=weapons[i].fresh_ammo()
		u.cd=0.
		fire(1,(core-u.p-UP*1.67).normalized(),false)
		for frame in 40:server(1./60.)
		if practice.hits==0 or target.wounds.is_empty() or target.hp>=100 or target.p!=start:
			errors.append("weapon %d"%i)
			continue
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
		if target.hp>0:die(target,1,"Blood loss")
		if practice.cause=="" or u.score!=0:errors.append("death")
	u.cd=0.
	practice.spawn()
	fire(1,Vector3.FORWARD,false)
	if projectiles.is_empty():errors.append("missing bolt")
	practice.spawn()
	if not projectiles.is_empty() or not remains.is_empty() or practice.shots or pack[0].hp!=100 or not plasma_fx.bolts.is_empty():errors.append("reset")
	print("Range errors ",errors)
	get_tree().quit(int(not errors.is_empty()))
