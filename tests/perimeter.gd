var perimeter_test=false
func _process(_delta):
	if not playing or perimeter_test:return
	perimeter_test=true
	var u=players[1]
	set_physics_process(false)
	var home=u.p
	var errors=[]
	if valley.reserve==valley.ASHLANDS:
		var at=valley.ground(1499.,0.)
		var coast=valley.return_point(at)
		var sea=valley.hunter_move(coast,coast+Vector3.RIGHT*6.)
		if not valley.outside_hunt(sea) or sea.y<18.64 or valley.can_land(sea):errors.append("shore")
		if valley.outside_hunt(valley.hunter_move(sea,coast)):errors.append("shore return")
	else:
		var east=valley.ground(valley.extent,0.)
		var beyond=valley.hunter_move(east,east+Vector3.RIGHT*3.)
		if not valley.outside_hunt(beyond):errors.append("crossing")
		if valley.outside_hunt(valley.hunter_move(beyond,east)):errors.append("walk back")
	for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,Vector3(1,0,-1)]:
		var edge=dir*valley.extent+Vector3.UP*21.
		var beyond=dir*(valley.extent+4.)
		if valley.outside_hunt(edge) or not valley.outside_hunt(beyond):errors.append("edge")
		if valley.outside_hunt(valley.return_point(beyond)):errors.append("return")
		u.p=beyond
		check_perimeter(1,u)
		elapsed+=perimeter.GRACE-.01
		check_perimeter(1,u)
		if not u.has("return_by") or u.hp<=0:errors.append("early")
		u.p=home
		check_perimeter(1,u)
		if u.has("return_by") or perimeter.remaining>0. or perimeter.radio.playing:errors.append("cancel")
	# A different cause of death during the warning must cancel the strike.
	u.p=Vector3.RIGHT*(valley.extent+2.)
	check_perimeter(1,u)
	var health=u.hp
	u.hp=0
	elapsed+=perimeter.GRACE
	check_perimeter(1,u)
	if u.has("return_by") or perimeter.remaining>0. or perimeter.radio.playing or not perimeter.strikes.is_empty():errors.append("death during warning")
	u.hp=health
	var mask_before=cam.cull_mask
	check_perimeter(1,u)
	elapsed+=perimeter.GRACE
	check_perimeter(1,u)
	if u.hp>0 or not perimeter.filming():errors.append("deadline")
	var shot=perimeter.strikes[1]
	if shot.time!=0. or shot.cabin.visible or shot.blast:errors.append("launch")
	if absf(perimeter.SCORE.get_length()-perimeter.END)>.05:errors.append("score duration")
	var incoming_end=perimeter.ALERT+3.3
	if absf(perimeter.PASS-perimeter.DROP-3.5)>.01:errors.append("fall duration")
	if perimeter.PASS-incoming_end<3.:errors.append("incoming line too close to impact")
	var cleanup_at=perimeter.PASS+11.
	perimeter.advance(self,perimeter.CABIN-.01-shot.time)
	if shot.cabin.visible or cam.global_position.distance_to(shot.wing.global_position)>150.:errors.append("approach")
	perimeter.advance(self,perimeter.CABIN+.01-shot.time)
	if not perimeter.lens.visible or not shot.cabin.visible or shot.wing.payload.visible or cam.global_position.distance_to(shot.cabin.global_position)>4.:errors.append("cockpit")
	perimeter.advance(self,perimeter.REAR-.01-shot.time)
	if not shot.cabin.visible:errors.append("early cockpit cut")
	perimeter.advance(self,perimeter.REAR+.01-shot.time)
	if shot.cabin.visible or (cam.global_position-shot.wing.global_position).dot(shot.wing.across)>=0.:errors.append("rear")
	perimeter.advance(self,perimeter.BAY+.1-shot.time)
	if shot.cabin.visible or cam.global_position.y>=shot.wing.global_position.y:errors.append("bay")
	var wing=shot.wing
	var rack=wing.to_local(wing.payload.global_position)
	if rack.y-wing.payload.mesh.get_aabb().size.x*.5*wing.payload.scale.x < -.94:errors.append("closed bay clearance")
	for step in 20:
		perimeter.advance(self,lerpf(perimeter.BAY+.12,perimeter.DROP,step/19.)-shot.time)
		if wing.to_local(wing.payload.global_position).distance_to(rack)>.001:errors.append("rack moved")
	var release=wing.payload.global_position
	if (release-shot.at).dot(wing.across)>=0. or absf(wing.doors[0].rotation.z)<1.5:errors.append("release position")
	perimeter.advance(self,.01)
	if (wing.payload.global_position-release).dot(wing.across)<2.:errors.append("lost forward motion")
	perimeter.advance(self,perimeter.DROP+.67-shot.time)
	var clear=wing.to_local(wing.payload.global_position)
	if absf(clear.z)>.02 or clear.y> -2.:errors.append("rack clearance before separation")
	perimeter.advance(self,perimeter.LOOK_UP-.1-shot.time)
	if not wing.payload.visible or wing.to_local(wing.payload.global_position).y> -3.5:errors.append("bay clearance")
	perimeter.advance(self,perimeter.LOOK_UP+.01-shot.time)
	if cam.cull_mask!=perimeter.Bomber.SKY_LAYER or cam.global_position.distance_to(shot.at)>3. or shot.wing.global_position.y-u.p.y<120.:errors.append("flyover")
	perimeter.advance(self,(perimeter.DROP+perimeter.PASS)*.5-shot.time)
	if not shot.wing.payload.visible or shot.wing.payload.global_position.y>=shot.wing.global_position.y-10. or shot.blast:errors.append("release")
	perimeter.advance(self,perimeter.PASS-.01-shot.time)
	if shot.blast or shot.wreckage or cam.cull_mask!=perimeter.Bomber.SKY_LAYER:errors.append("early impact")
	perimeter.advance(self,perimeter.PASS+.01-shot.time)
	if not shot.blast or not shot.wreckage or cam.cull_mask!=mask_before or shot.wing.payload.visible:errors.append("impact")
	perimeter.advance(self,cleanup_at-.01-shot.time)
	if perimeter.strikes.is_empty() or not is_instance_valid(shot.blast) or shot.blast.is_queued_for_deletion():errors.append("early cleanup")
	perimeter.advance(self,cleanup_at+.01-shot.time)
	if not perimeter.strikes.is_empty() or perimeter.filming() or perimeter.lens.visible:errors.append("cleanup")
	for node in [shot.wing,shot.cabin,shot.blast,shot.sky]:
		if is_instance_valid(node) and not node.is_queued_for_deletion():errors.append("temporary node retained")
	if not is_instance_valid(shot.wreckage) or shot.wreckage.is_queued_for_deletion() or not shot.wreckage.is_inside_tree():errors.append("lost wreckage")
	print("Perimeter ",valley.reserve," failures ",errors)
	perimeter.stop_audio()
	# Allow the audio thread to release the rapid sequence of test voices.
	OS.delay_msec(120)
	if errors.is_empty():quit_game()
	else:get_tree().quit(1)
