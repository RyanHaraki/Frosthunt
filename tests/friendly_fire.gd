var checked_fire=false
func _process(_dt):
	if checked_fire or not playing:return
	checked_fire=true
	var errors=[]
	if friendly_fire or friendly_fire_option.button_pressed:errors.append("default")
	var shooter=players[1]
	var target=shooter.duplicate(true)
	target.outfit=1
	players[2]=target
	# Isolate projectile ordering from random spawns and terrain.
	var src=pos+UP*150.
	target.p=src+Vector3.FORWARD*3.-UP*1.2
	var behind=target.duplicate(true)
	behind.outfit=2
	behind.p.z-=1.
	players[3]=behind
	shooter.p=src-UP*1.67
	shooter.gear=1
	for enabled in [false,true,true]:
		friendly_fire=enabled
		shooter.cd=0.
		fire(1,Vector3.FORWARD,false)
		ballistics(.016)
		if not enabled and target.hp!=100:errors.append("disabled")
		if enabled and shooter.ammo==3 and target.hp!=40:errors.append("torso")
		projectiles.clear()
	if target.hp!=0 or target.gear!=0 or target.reload!=0.:errors.append("death")
	if shooter.hp!=100 or behind.hp!=100 or shooter.score!=0:errors.append("owner, nearest or score")
	target.low=true
	if hunter_trace(target,target.p+UP*1.67+Vector3.BACK,Vector3.FORWARD,2.)!=null:errors.append("crouch")
	target.lift=.63
	if not hunter_trace(target,target.p+UP*1.67+Vector3.BACK,Vector3.FORWARD,2.):errors.append("jump")
	print("friendly fire errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
