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
		elapsed+=9.99
		check_perimeter(1,u)
		if not u.has("return_by") or u.hp<=0:errors.append("early")
		u.p=home
		check_perimeter(1,u)
		if u.has("return_by") or perimeter.remaining>0. or perimeter.radio.playing:errors.append("cancel")
	u.p=Vector3.RIGHT*(valley.extent+2.)
	check_perimeter(1,u)
	elapsed+=10.
	check_perimeter(1,u)
	if u.hp>0 or not perimeter.filming():errors.append("deadline")
	for i in 250:perimeter.advance(self,1./60.)
	if not perimeter.strikes[1].blast:errors.append("no explosion")
	for i in 540:perimeter.advance(self,1./60.)
	if not perimeter.strikes.is_empty() or perimeter.filming():errors.append("cleanup")
	print("Perimeter ",valley.reserve," failures ",errors)
	perimeter.stop_audio()
	# Allow the audio thread to release the rapid sequence of test voices.
	OS.delay_msec(120)
	if errors.is_empty():quit_game()
	else:get_tree().quit(1)
