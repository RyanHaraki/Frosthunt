var checked_fire=false
func _process(_dt):
	if checked_fire or not playing:return
	checked_fire=true
	var errors=[]
	if friendly_fire or friendly_fire_option.button_pressed:errors.append("default")
	var shooter=players[1]
	var target=shooter.duplicate(true)
	target.outfit=1
	target.a=PI
	# Aim at the heart from the front, clear of terrain and wildlife.
	var src=pos+UP*150.
	target.p=src+Vector3(-.035,-1.30,-3.)
	var behind=target.duplicate(true)
	behind.outfit=2
	behind.p.z-=1.
	# Visit the farther hunter first to test nearest-hit selection.
	players[3]=behind
	players[2]=target
	shooter.p=src-UP*1.67
	shooter.gear=1
	for enabled in [false,true]:
		friendly_fire=enabled
		shooter.cd=0.
		fire(1,Vector3.FORWARD,false)
		ballistics(.016)
		if not enabled and (target.hp!=100 or not target.wounds.is_empty()):errors.append("disabled")
		projectiles.clear()
	if shooter.hp!=100 or behind.hp!=100:errors.append("owner or nearest")
	if target.wounds.size()!=1 or "Heart" not in target.wounds[0].organs:errors.append("heart")
	if target.hp<=0 or target.hp>=100:errors.append("initial injury")
	var before=target.hp
	bleed_hunter(target,.1)
	if target.hp>=before:errors.append("ongoing blood loss")
	target.gear=1
	target.reload=1.
	for i in 600:
		if target.hp<=0:break
		bleed_hunter(target,1./60.)
	if target.hp!=0 or target.gear!=0 or target.reload!=0.:errors.append("delayed death")
	var eye=behind.p+UP*1.66+Vector3.BACK*4.
	var path=hunter_trace(behind,eye,Vector3.FORWARD,5.)
	if path:
		var shallow=weapons[0].duplicate()
		shallow.soft_round=true
		var wound=anatomy.wound(path,4.,1,shallow)
		if wound.damage>=100 or "Brain" in wound.organs or wound.exit:errors.append("shallow skull wound")
	else:errors.append("head trace")
	shooter.p=eye-UP*1.67
	shooter.cd=0.
	fire(1,Vector3.FORWARD,false)
	ballistics(.016)
	if behind.hp!=0 or behind.wounds.is_empty() or "Brain" not in behind.wounds[0].organs:errors.append("brain")
	if not hunter_reports.has(2) or hunter_reports[2].cause!="Blood loss":errors.append("bleed report")
	if not hunter_reports.has(3) or hunter_reports[3].cause!="Brain injury":errors.append("brain report")
	else:
		var report=bytes_to_var(var_to_bytes(hunter_reports[3]))
		exam.open(report)
		if not exam.visible or exam.outfit!=2 or exam.wounds[0].weapon!=weapons[0].title:errors.append("hunter inspection")
		exam.toggle_skin()
		exam.toggle_focus()
		close_exam()
	if shooter.score!=0:errors.append("friendly kill score")
	var crouching=shooter.duplicate(true)
	crouching.low=true
	crouching.a=0.
	var high=crouching.p+UP*1.67+Vector3.BACK
	if hunter_trace(crouching,high,Vector3.FORWARD,2.)!=null:errors.append("crouch")
	crouching.lift=.63
	if not hunter_trace(crouching,high,Vector3.FORWARD,2.):errors.append("jump")
	# Probe the torso in the target's own frame after turning and crouching.
	for low in [false,true]:
		var probe=shooter.duplicate(true)
		probe.low=low
		probe.a=1.24
		var lean=-.545 if low else -.055
		var waist=Vector3(0,.555,.145) if low else Vector3(0,1.015,0)
		for test in [["Left lung",-.105,.32,.78],["Right lung",.105,.32,.78],["Spine",0.,.36,.49],["Liver",.092,.128,1.],["Gut",.09,.018,1.]]:
			var point=waist+Vector3(test[1],test[2],-.8).rotated(Vector3.RIGHT,lean)
			var ray=Vector3.BACK.rotated(Vector3.RIGHT,lean).rotated(UP,probe.a)
			var span=hunter_trace(probe,probe.p+point.rotated(UP,probe.a),ray,2.)
			if not span:
				errors.append("missed "+test[0])
				continue
			var injury=anatomy.wound(span,3.,1,weapons[0])
			var victim=probe.duplicate(true)
			apply_injury(victim,injury)
			# The crouched thigh is in front of both abdominal paths.
			var expected=.85 if low and test[0] in ["Liver","Gut"] else test[3]
			if test[0] not in injury.organs or not is_equal_approx(victim.mobility,expected):errors.append(test[0])
	var leg=shooter.duplicate(true)
	var leg_path=hunter_trace(leg,leg.p+Vector3(.12,.25,1.),Vector3.FORWARD,2.)
	if leg_path:
		apply_injury(leg,anatomy.wound(leg_path,2.,1,weapons[0]))
		for i in 900:bleed_hunter(leg,1./60.)
		var healed=leg.hp
		bleed_hunter(leg,1.)
		if leg.mobility!=.85 or leg.hp!=healed or leg.hp<=0:errors.append("leg wound")
	else:errors.append("missed leg")
	for push in [Vector3.ZERO,Vector3(2.72,-1.85,7.4),Vector3(-8.,.7,-.8)]:
		if unpack_push(pack_push(push)).distance_to(push)>.09:errors.append("network impact")
	var edge=behind.p+UP*1.696+Vector3(.086,0,1)
	var graze=hunter_trace(behind,edge,Vector3.FORWARD,2.)
	if not graze or "Brain" in anatomy.wound(graze,1.,1,weapons[0]).organs:errors.append("skull edge")
	print("friendly fire errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
