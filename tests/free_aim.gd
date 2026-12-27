var aim_checked=false
func _process(_dt):
	if not playing or aim_checked:return
	aim_checked=true
	var errors=[]
	var u=players[1]
	for i in weapons.size():
		draw_gear(1,i)
		raised=1.
		var motion=Vector2(.4,.06)
		var view=free_aim.steer(motion,0.)
		if free_aim.lead.length()>.106 or free_aim.lead.x<.09:errors.append("turn limit")
		for focus in [0.,1.]:
			aim=focus
			view+=free_aim.settle(1./60.,weapon.inertia(),aim)
			free_aim.pose(0.,0.,0.,false,aim,0.,weapon.sprint_yaw)
			var axis=free_aim.shot(Basis.IDENTITY,0.)
			if aim==0. and axis.x<.08:errors.append("hip direction")
			if aim==1. and (not axis.is_equal_approx(Vector3.FORWARD) or not view.is_equal_approx(motion)):
				errors.append("ADS convergence")
			# Test settled shots independently of recoil from the preceding case.
			response.shake=0.
			u.cd=0.
			auto_wait=0.
			var start=projectiles.size()
			request(false)
			if projectiles.size()!=start+weapon.projectiles:
				errors.append("shot count")
				continue
			var tolerance=weapon.sight_spread if aim==1. else weapon.hip_spread+free_aim.offset.length()*.18
			if weapon.projectiles>1:tolerance+=weapon.cone
			for j in range(start,projectiles.size()):
				var path=projectiles[j].v-UP*(4.905*weapon.zero_distance/weapon.projectile_speed)
				var local=cam.global_basis.inverse()*path.normalized()
				if local.angle_to(axis)>tolerance+.0001:errors.append([i,aim,local])
		if free_aim.steer(motion,1.)!=motion:errors.append("ADS steering")
		free_aim.pose(2.,1.,1.,false,0.,1.,weapon.sprint_yaw)
		if free_aim.offset.y>-.09:errors.append("sprint")
		free_aim.reset()
		if free_aim.offset!=Vector2.ZERO:errors.append("reset")
	print("free aim errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
