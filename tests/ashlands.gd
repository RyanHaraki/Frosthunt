var island_checked=false
func _process(_dt):
	if island_checked or not playing:return
	island_checked=true
	var issues=[]
	var forest_sites=0
	for x in range(-750,751,100):
		for z in range(100,801,100):
			var point=valley.ground(x,z)
			if x>300 or basin_audio.woodland(point,valley)<.8:continue
			basin_audio.locate(point,valley)
			if basin_audio.targets.jungle<.4:issues.append(["quiet forest",point])
			forest_sites+=1
	if forest_sites<5:issues.append("forest sample coverage")
	var district=valley.district
	var crater_center=valley.CRATER
	var floor_point=valley.ground(crater_center.x,crater_center.y)
	var hunter=players[1]
	var life=hunter.life
	for instant in [false,true]:
		debug_panel.flags[5]=instant
		map_click(overlay.uv(floor_point))
		if overlay.destination!=null or hunter.life!=life:issues.append("crater click")
	debug_panel.flags[5]=false
	queue_travel(1,crater_center)
	if hunter.has("journey") or valley.accessible(floor_point):issues.append("crater travel")
	var safe=landing(floor_point,0.)
	if valley.in_crater(Vector2(safe.x,safe.z)):issues.append("landing search")
	var crest=valley.ground(-42,-111)
	crest=valley.hunter_move(crest,Vector3(-42,0,-185))
	if absf(crest.z+185)>.1:issues.append(["station ascent",crest])
	var walker=Vector3.ZERO
	for i in 721:
		var angle=i*TAU/720.
		var direction=Vector2.from_angle(angle)
		var mark=crater_center+direction*(valley.crater_radius(angle)+6.)
		var target=valley.ground(mark.x,mark.y)
		walker=target if i==0 else valley.hunter_move(walker,target)
		if not valley.accessible(target) or walker.distance_to(target)>.1:
			issues.append(["rim route",i,walker,target])
			break
		if i%15==0:
			var inside=walker-Vector3(direction.x,0,direction.y)*12.
			var stop=valley.hunter_move(walker,inside,{lift=.7})
			if valley.in_crater(Vector2(stop.x,stop.z)):issues.append(["crater entry",i])
	if district.landmark_offsets().size()!=8 or pack.size()!=20:issues.append("reserve")
	for title in district.landmark_offsets():
		var node=district.get_node(title)
		if not node.mesh or node.mesh.get_faces().is_empty():issues.append(title)
	for trip in [[-340,1109,1087,20.54],[657,-565,-525,20.92],[646,57,43,55.],[-574,-731,-811,70.],[0,-62,-99,137.],[-662,660,623,34.]]:
		var p=valley.walk(Vector3(trip[0],0,trip[1]))
		var direction=signf(trip[2]-trip[1])
		for j in range(absi(trip[2]-trip[1])*20):p=valley.hunter_move(p,p+Vector3.BACK*.05*direction)
		if absf(p.z-trip[2])>.31 or absf(p.y-trip[3])>.24:issues.append([trip,p])
	if not district.blocked(Vector3(646,53,42),Vector3(646,57,42)):issues.append("control room")
	if district.pursuit_path(Vector3(646,52,56),Vector3(646,55,43)).is_empty():issues.append("stairs graph")
	if valley.h(736,533)>=20.:issues.append("waterfall")
	for region in [["vent",657,-545],["falls",736,530],["cave",-574,-771],["metal",637,43],["caldera",0,-99]]:
		basin_audio.locate(valley.ground(region[1],region[2]),valley)
		if basin_audio.targets[region[0]]<.26:issues.append(region)
	# The cliff follows the height field. Each large loose stone intersects its bank.
	var spring=district.LOCATIONS.Spring
	for box in spring.boxes:
		var center=Vector3(box[0]+spring.origin[0],box[1]+spring.origin[1],box[2]+spring.origin[2])
		var depth=valley.h(center.x,center.z)-center.y
		if depth<0. or depth>box[4]*.5:issues.append(["unanchored rock",center,depth])
	for up in 92:
		var row=district.channel(up)
		var bed=valley.ground(row.x,521.15-up)
		if water_steps(bed)==null or not valley.accessible(bed):issues.append(["dry or blocked creek",up,bed])
	basin_audio.locate(Vector3(740,21,557),valley)
	if basin_audio.targets.vent!=0.:issues.append("distant pool sounds")
	var f=wildlife
	for k in [f.LIZARD,f.SHOREBIRD]:
		var id=23000+k
		var p=Vector3(-661,34.09,639) if k==f.LIZARD else Vector3(-349,20.7,1090)
		if f.island_kind(p,7)!=k:issues.append(["habitat",k])
		f.spawn(id,k,p)
		var a=f.animals[id]
		a.meal=0.
		f.decide(a,.05)
		if a.state!=f.FEED:issues.append(["feeding",k])
		f.scare(p,3.)
		if a.state!=f.FLEE:issues.append(["flight",k])
		for i in 24:
			f.move_animal(a,1./60.)
			f.animate(a,1./60.)
		if a.node.position.distance_to(p)<.42:issues.append(["stuck",k])
		if k==f.SHOREBIRD and a.node.position.y<p.y+1.:issues.append("takeoff")
		f.strike(id)
		if f.remains[id].parts.has(null):issues.append(["missing bone",k])
	pos=valley.ground(-42,-181)
	hunter.p=pos
	yaw=0.
	toggle_map(true)
	var forward=InputEventKey.new()
	forward.keycode=KEY_W
	forward.pressed=true
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	for step_index in 6:await get_tree().physics_frame
	forward.pressed=false
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	if not overlay.opened or pos.z>=-181.1:issues.append(["map movement",pos])
	print("island issues ",issues)
	get_tree().quit(0 if issues.is_empty() else 1)
