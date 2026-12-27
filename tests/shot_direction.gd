var aim_checked=false
func _process(_dt):
	if not playing or aim_checked:return
	aim_checked=true
	var errors=[]
	var u=players[1]
	for i in weapons.size():
		draw_gear(1,i)
		if weapon.energy_bolt:
			if not weapon.rest_rotation.is_zero_approx():errors.append("plasma rest alignment")
			var centre=weapon.sight_position+emitter.position*weapon.model_scale
			if Vector2(centre.x,centre.y).length()>.0001:errors.append("coil sight offset")
		raised=1.
		var motion=Vector2(.4,.06)
		var initial=Vector2(-yaw,pitch)
		turn_view(motion)
		cam.rotation=Vector3(pitch,yaw,0.)
		if not Vector2(-yaw,pitch).is_equal_approx(initial+motion):errors.append("mouse delta")
		for focus in [0.,1.]:
			aim=focus
			# Test settled shots independently of recoil from the preceding case.
			response.shake=0.
			u.cd=0.
			auto_wait=0.
			var start=projectiles.size()
			action_for(u,i).cancel()
			request(false)
			if projectiles.size()!=start+weapon.projectiles:
				errors.append("shot count")
				continue
			var tolerance=weapon.sight_spread if aim==1. else weapon.hip_spread
			if weapon.projectiles>1:tolerance+=weapon.cone
			for j in range(start,projectiles.size()):
				var path=projectiles[j].v-UP*(4.905*weapon.zero_distance/weapon.projectile_speed)
				var local=cam.global_basis.inverse()*path.normalized()
				if local.angle_to(Vector3.FORWARD)>tolerance+.0001:errors.append([i,aim,local])
	print("camera shot errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
