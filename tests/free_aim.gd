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
		var initial=Vector2(-yaw,pitch)
		turn_view(motion)
		free_aim.steer(motion,0.)
		var target=initial+motion
		if not Vector2(-yaw,pitch).is_equal_approx(target):errors.append("mouse delta")
		if absf(free_aim.lead.x-.22)>.0001:errors.append("turn limit")
		for focus in [0.,1.]:
			aim=focus
			free_aim.pose(0.,0.,0.,false,aim,0.,weapon.sprint_yaw)
			var axis=free_aim.shot(Basis.IDENTITY,0.)
			if aim==0. and axis.x<.20:errors.append("hip direction")
			if aim==1. and (not axis.is_equal_approx(Vector3.FORWARD) or not Vector2(-yaw,pitch).is_equal_approx(target)):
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
			var tolerance=weapon.sight_spread if aim==1. else weapon.hip_spread+free_aim.turn_spread
			if weapon.projectiles>1:tolerance+=weapon.cone
			for j in range(start,projectiles.size()):
				var path=projectiles[j].v-UP*(4.905*weapon.zero_distance/weapon.projectile_speed)
				var local=cam.global_basis.inverse()*path.normalized()
				if local.angle_to(axis)>tolerance+.0001:errors.append([i,aim,local])
		free_aim.steer(motion,1.)
		if free_aim.lead!=Vector2.ZERO:errors.append("ADS steering")
		for fps in [30,60,120]:
			free_aim.reset()
			free_aim.steer(motion,0.)
			var held=free_aim.lead
			for frame in 5*fps:
				free_aim.pose(1./fps,0.,0.,false,0.,0.,weapon.sprint_yaw)
			if free_aim.offset!=held or free_aim.turn_spread>0.:errors.append([i,fps,"hip drift"])
			if not Vector2(-yaw,pitch).is_equal_approx(target):errors.append("camera drift")
			free_aim.steer(Vector2(0.,-.5),0.)
			if not free_aim.lead.is_equal_approx(Vector2(.22,-.15)):errors.append("edge steering")
			for blend in [.5,.25,0.]:
				free_aim.pose(1./fps,0.,0.,false,blend,0.,weapon.sprint_yaw)
				if not free_aim.offset.is_equal_approx(Vector2(.11,-.075)):errors.append("partial ADS")
			for blend in [1.,0.]:
				free_aim.pose(1./fps,0.,0.,false,blend,0.,weapon.sprint_yaw)
				if free_aim.offset!=Vector2.ZERO:errors.append("ADS reset")
		free_aim.pose(2.,1.,1.,false,0.,1.,weapon.sprint_yaw)
		if free_aim.offset.y>-.09:errors.append("sprint")
		free_aim.reset()
		if free_aim.offset!=Vector2.ZERO:errors.append("reset")
	print("free aim errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
