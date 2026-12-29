var crouch_checked=false
func _process(_dt):
	if not playing or crouch_checked:return
	crouch_checked=true
	var errors=[]
	var button=InputEventKey.new()
	button.keycode=KEY_C
	button.pressed=true
	hunt_input(button)
	if not crouched:errors.append("hold C")
	var u=players[1]
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not overlay.local_low:errors.append("missing crouch badge")
	for i in weapons.size():
		draw_gear(1,i)
		raised=1.
		for focus in [0.,1.]:
			aim=focus
			u.cd=0.
			auto_wait=0.
			var rounds=u.ammo
			var count=projectiles.size()
			action_for(u,i).cancel()
			request(false)
			if u.ammo!=rounds-weapon.ammo_cost or projectiles.size()!=count+weapon.projectiles:
				errors.append([i,focus,"shot"])
			elif not projectiles.back().p.is_equal_approx(u.p+UP*1.04):
				errors.append([i,focus,"height"])
	button=button.duplicate()
	button.pressed=false
	hunt_input(button)
	if not crouched:errors.append("release C")
	button.pressed=true
	button.echo=true
	hunt_input(button)
	if not crouched:errors.append("key repeat")
	button.echo=false
	hunt_input(button)
	if crouched:errors.append("stand")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if overlay.local_low:errors.append("badge after standing")
	aim=0.
	for action in [KEY_SHIFT,KEY_SPACE]:
		button.keycode=KEY_C
		hunt_input(button)
		button.keycode=action
		hunt_input(button)
		if crouched:errors.append([action,"still crouched"])
		await get_tree().physics_frame
		await get_tree().physics_frame
		if overlay.local_low or u.low:errors.append([action,"stance mismatch"])
		if action==KEY_SPACE and u.lift<=0.:errors.append("no jump")
	while u.has("rise"):await get_tree().physics_frame
	if crouched or overlay.local_low:errors.append("crouched after landing")
	print("crouch shot errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
