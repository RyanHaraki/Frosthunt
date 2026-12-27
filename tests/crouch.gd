var crouch_checked=false
func _process(_dt):
	if not playing or crouch_checked:return
	crouch_checked=true
	var errors=[]
	var button=InputEventKey.new()
	button.keycode=KEY_C
	button.pressed=true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	if not crouch_held():errors.append("hold C")
	var u=players[1]
	u.low=crouch_held()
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
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	if crouch_held():errors.append("release C")
	print("crouch shot errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
