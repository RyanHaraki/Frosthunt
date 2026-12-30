
var checked_frontier=false
func _process(_dt):
	if checked_frontier or not playing:return
	checked_frontier=true
	var issues=[]
	var sites=valley.district
	# Both grass passes must sample the active heightfield, including after map changes.
	for mesh in [sites.straw,valley.thicket]:
		var mat=mesh.surface_get_material(0)
		if mat.get_shader_parameter("relief")!=valley.relief or mat.get_shader_parameter("cell_size")!=valley.CELL:
			issues.append("grass terrain binding")
		var short=mesh==sites.straw
		if short and not mat.get_shader_parameter("grounded"):issues.append("flat tussock")
		if not short and mat.get_shader_parameter("root_depth")<.3:issues.append("reed roots")
		var arrays=mesh.surface_get_arrays(0)
		var uv=arrays[Mesh.ARRAY_TEX_UV]
		var indices=arrays[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			var a=uv[indices[i]].x
			var b=uv[indices[i+1]].x
			var c=uv[indices[i+2]].x
			if maxf(a,maxf(b,c))-minf(a,minf(b,c))>(.251 if short else .501):
				issues.append("grass spans too much terrain")
				break
	mist.update(valley)
	var ridges=sites.get_node("DistantRidges")
	for shader in [ridges.material_override,mist.material_override]:
		if shader.get_shader_parameter("relief")!=valley.relief or shader.get_shader_parameter("span")!=valley.extent*2.:
			issues.append("winter terrain alignment")
	if mist.material_override.get_shader_parameter("reach")!=valley.sight:issues.append("fog distance")
	var lake=debris.key(Vector3(0,34,335))
	var ice_debris=0
	for dx in range(-18,19):
		for dz in range(-18,19):
			var piece=debris.item(lake+Vector2i(dx,dz))
			if piece!=null and valley.moisture(piece.at.x,piece.at.z)>.1:ice_debris+=1
	if ice_debris>0:issues.append(["Mirror Lake debris",ice_debris])
	if sites.landmark_offsets().size()!=8 or pack.size()!=14 or valley.paired:issues.append("reserve")
	for title in sites.landmark_offsets():
		var node=sites.get_node(title)
		if not node.mesh or node.mesh.get_faces().is_empty():issues.append(title)
		var safe=landing(node.position,0.)
		if not valley.can_land(safe) or safe.distance_to(node.position)>30.:issues.append(["travel",title,safe])
	for point in [Vector3(460,0,-316),Vector3(476,0,-323),Vector3(451,0,-309),Vector3(461,0,-296),Vector3(-150,0,-655)]:
		var chosen=landing(point,0.)
		if not valley.can_land(chosen) or chosen.distance_to(valley.ground(point.x,point.z))>55.:issues.append(["cliff",point,chosen])
	if valley.can_land(Vector3(460,60,-315)):issues.append("inside falls")
	debug_panel.flags[5]=true
	map_click(overlay.uv(Vector3(460,60,-315)))
	debug_panel.flags[5]=false
	var instant_site=players[1].p
	if not valley.can_land(instant_site) or instant_site.distance_to(Vector3(460,60,-315))>55.:issues.append(["instant cliff travel",instant_site])
	# The exposed ice at Mammoth's Rest must have a walkable hillside behind it.
	var hillside=valley.ground(-605,150)
	if hillside.y<=71.:issues.append(["missing hillside",hillside])
	var slope=valley.ground(-605,139)
	var arrival=landing(slope,0.)
	if not valley.can_land(arrival) or arrival.distance_to(slope)>10.:issues.append(["hillside travel",arrival])
	if valley.ground(-572,-280).y<101.:issues.append("missing vault west slope")
	if valley.can_land(valley.ground(-531,-269)):issues.append("inside east buttress")
	if not sites.blocked(Vector3(-550,90,-280),Vector3(-550,135,-280)):issues.append("missing mountain roof")
	for emitter in ["Flames","Sparks"]:
		if not sites.get_node(emitter).emitting:issues.append(emitter)
	# Traverse both directions. Short steps expose gaps hidden by long strides.
	for route in [[0,197,0,186,36.046],[-550,-245,-550,-315,88.],[555,-648,555,-661,133.],
			[-605,120,-605,150,hillside.y],[-605,180,-605,171,58.],
			[-550,-280,-528,-280,88.],[438,-294,482,-294,80.],[0,234,0,422,34.],[-140,-650,-140,-660,120.]]:
		var a=valley.ground(route[0],route[1])
		var b=Vector3(route[2],route[4],route[3])
		var p=a
		for target in [b,a]:
			var step_count=ceili(Vector2(p.x-target.x,p.z-target.z).length()*20.)
			var inc=(target-p)/step_count
			for i in step_count:p=valley.hunter_move(p,p+inc)
			if p.distance_to(target)>.22:issues.append(["route",target,p])
	if not sites.blocked(Vector3(0,36.64,188.6),Vector3(-3,36.64,188.6)):issues.append("chart table")
	if not sites.blocked(Vector3(0,37,188.4),Vector3(4.6,37,188.4)):issues.append("hearth")
	if not sites.blocked(Vector3(0,37,187),Vector3(7,37,187)):issues.append("lodge wall")
	if not sites.blocked(Vector3(555,132,-660),Vector3(555,134,-660)):issues.append("station deck")
	if sites.pursuit_path(Vector3(555,131,-649),Vector3(555,133,-660)).is_empty():issues.append("station route")
	for region in [["ice",0,320,.08,.10],["cave",-550,-280,.12,.16],["metal",555,-660,.14,.18],
			["gust",-140,-655,.10,.126],["spruce",-300,300,.08,.115],["gust",450,550,.06,.09]]:
		basin_audio.locate(valley.ground(region[1],region[2])+UP, valley)
		var level=basin_audio.targets[region[0]]
		if level<region[3] or level>region[4]:issues.append([region,level])
		if region[0]=="ice" and basin_audio.targets.spruce>0.:issues.append("trees on ice")
		if region[0]=="spruce" and basin_audio.targets.gust>.05:issues.append("exposed forest")
	basin_audio.locate(Vector3(0,37,187),valley)
	if basin_audio.targets.gust>.02 or basin_audio.targets.spruce>0.:issues.append("lodge wind")
	if wind.playing or birds.playing:issues.append("forest sound in winter")
	for layer in ["gust","spruce","ice"]:
		var stream=basin_audio.loops[layer].stream
		if not stream.stereo or stream.get_length()<15. or stream.loop_mode!=AudioStreamWAV.LOOP_FORWARD:issues.append(["winter loop",layer])
	if sites.herd.size()!=4:issues.append("herd size")
	for m in sites.herd:
		var initial=m.mesh.position
		sites.advance_herd(30.)
		var moved=m.mesh.position
		if moved.distance_to(initial)<7.:issues.append("herd motion")
		if sites.blocked(initial,initial+UP*3.):issues.append("stale herd collision")
		if not sites.blocked(moved,moved+UP*3.):issues.append("herd line of sight")
		if sites.resolve(moved,true).distance_to(moved)<.8:issues.append("herd contact")
	print("frontier issues ",issues)
	get_tree().quit(0 if issues.is_empty() else 1)
