var perimeter_test=false
# A discontinuous seek queues JPEG decoding. Poll the same timestamp without
# advancing the simulation, just as the buffered playback test does.
func wait_for_cut(shot):
	var deadline=Time.get_ticks_msec()+2000
	while shot.film.frame!=floori(shot.time*shot.film.FPS):
		if Time.get_ticks_msec()>deadline or not shot.film.present(shot.time):break
		OS.delay_msec(1)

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
	var bus=AudioServer.get_bus_index(&"World")
	if bus<0 or AudioServer.is_bus_mute(bus):errors.append("world audio before launch")
	if wind.bus!=&"World" or birds.bus!=&"World":errors.append("outdoor routing")
	if basin_audio:
		for layer in basin_audio.loops.values():
			if layer.bus!=&"World":errors.append("region routing")
	var mask_before=cam.cull_mask
	check_perimeter(1,u)
	elapsed+=perimeter.GRACE
	check_perimeter(1,u)
	if u.hp>0 or not perimeter.filming():errors.append("deadline")
	var shot=perimeter.strikes[1]
	if not AudioServer.is_bus_mute(bus) or perimeter.soundtrack.bus!=&"Master":errors.append("film audio")
	if shot.time!=0. or not shot.film or shot.blast:errors.append("launch")
	if absf(perimeter.SCORE.get_length()-perimeter.END)>.05:errors.append("score duration")
	var incoming_end=perimeter.ALERT+3.3
	if absf(perimeter.PASS-perimeter.DROP-3.5)>.01:errors.append("fall duration")
	if perimeter.PASS-incoming_end<3.:errors.append("incoming line too close to impact")
	var cleanup_at=perimeter.PASS+11.
	if not shot.film:
		print("Missing prerender")
		get_tree().quit(1)
		return
	for cut in [perimeter.CABIN,perimeter.REAR,perimeter.BAY]:
		perimeter.advance(self,cut-.01-shot.time)
		wait_for_cut(shot)
		if shot.film.frame!=int(cut*24)-1:errors.append("frame before cut")
		perimeter.advance(self,cut+.01-shot.time)
		wait_for_cut(shot)
		if shot.film.frame!=int(cut*24) or perimeter.lens.visible:errors.append("frame after cut")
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
	if shot.film or not perimeter.lens.visible or cam.cull_mask!=(mask_before|perimeter.Bomber.SKY_LAYER) or cam.global_position.distance_to(shot.at)>3. or shot.wing.global_position.y-u.p.y<120.:errors.append("flyover")
	perimeter.advance(self,(perimeter.DROP+perimeter.PASS)*.5-shot.time)
	if not shot.wing.payload.visible or shot.wing.payload.global_position.y>=shot.wing.global_position.y-10. or shot.blast:errors.append("release")
	perimeter.advance(self,perimeter.PASS-.01-shot.time)
	if shot.blast or shot.wreckage or cam.cull_mask!=(mask_before|perimeter.Bomber.SKY_LAYER):errors.append("early impact")
	perimeter.advance(self,perimeter.PASS+.01-shot.time)
	if not shot.blast or not shot.wreckage or cam.cull_mask!=mask_before or shot.wing.payload.visible:errors.append("impact")
	perimeter.advance(self,cleanup_at-.01-shot.time)
	if not AudioServer.is_bus_mute(bus):errors.append("early audio restore")
	if perimeter.strikes.is_empty() or not is_instance_valid(shot.blast) or shot.blast.is_queued_for_deletion():errors.append("early cleanup")
	perimeter.advance(self,cleanup_at+.01-shot.time)
	if AudioServer.is_bus_mute(bus):errors.append("audio restore")
	if not perimeter.strikes.is_empty() or perimeter.filming() or perimeter.lens.visible:errors.append("cleanup")
	for node in [shot.wing,shot.blast,shot.sky]:
		if is_instance_valid(node) and not node.is_queued_for_deletion():errors.append("temporary node retained")
	if not is_instance_valid(shot.wreckage) or shot.wreckage.is_queued_for_deletion() or not shot.wreckage.is_inside_tree():errors.append("lost wreckage")
	print("Perimeter ",valley.reserve," failures ",errors)
	perimeter.stop_audio()
	# Allow the audio thread to release the rapid sequence of test voices.
	OS.delay_msec(120)
	if errors.is_empty():quit_game()
	else:get_tree().quit(1)
