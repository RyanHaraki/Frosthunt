var island_checked=false
func _process(_dt):
	if island_checked or not playing:return
	island_checked=true
	var issues=[]
	var district=valley.district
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
	print("island issues ",issues)
	get_tree().quit(0 if issues.is_empty() else 1)
