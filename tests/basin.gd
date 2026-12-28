var checked=false
func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	# Each trunk joint shares seven vertices and one UV seam duplicate.
	for species in range(13,16):
		var indices=valley.grove.meshes[species].surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var used={}
		for i in 3*7*6:used[indices[i]]=true
		if used.size()!=4*8:errors.append(["split trunk rings",species,used.size()])
	# Godot measures visibility from the mesh bounds centre, even at the door.
	# Catch distant sites accidentally sharing a mesh, including scenery batches.
	for mesh in valley.district.get_children():
		if mesh is MeshInstance3D and mesh.visibility_range_end>0:
			if mesh.get_aabb().size.length()*.5+valley.SIGHT>mesh.visibility_range_end:
				errors.append(["oversized batch",mesh.name,mesh.get_aabb().size])
	if valley.district.LANDMARKS.size()!=8:errors.append("landmark count")
	for title in valley.district.LANDMARKS:
		var site=valley.district.get_node(title)
		if site.mesh.get_surface_count()>3:errors.append(["material budget",title])
		for surface in site.mesh.get_surface_count():
			var mat=site.get_surface_override_material(surface)
			if not mat or not mat.albedo_texture:errors.append(["atlas missing",title])
		var pin=overlay.uv(site.position)
		if not overlay.MAP.has_point(pin) or not site.mesh:errors.append(["missing landmark",title])
	# A walk into the trunk or rock must resolve outside its footprint.
	for at in [Vector3(-474,78,-502),Vector3(-621,28,510),Vector3(10,20.64,-601)]:
		if valley.walk(at,true).distance_to(at)<.7:errors.append(["scenery collision",at])
	var pump=valley.district.get_node("Pumping Station")
	var centre=pump.to_global(pump.get_aabb().get_center())
	for eye in [Vector3(-26,22.32,520),Vector3(36,22.32,516)]:
		if centre.distance_to(eye)>=pump.visibility_range_end:errors.append(["pump culled",eye,centre])
	# Walk through the cargo bay, trunk, rib cage and cave. Exercise both pump
	# entrances, the dry side of the sump, the dig and the original crossings.
	for z in [-380,80,300]:
		for i in range(-27,28):
			for side in [-1.5,0.,1.5]:
				if valley.h(i*.5,z+side)>20.42:errors.append(["soil above planks",i,z,side])
	for entry in [[16,-607,-16,-607,20.86],[-4,-591,-4,-607,19.26],[-8,-607,1,-607,19.26],[-31,516,50.5,516,20.385],[-631.9,501,-631.9,495,28],[-464,-495,-464,-518,78],
			[603,575,626,575,20.87],[617,-462,617,-476,49],
			[-16,-579,-36,-579,27.8],[6,-592,6,-606,20.47],
			[-4,-620,-4,-614,33.235],[16,-620,16,-604,34.086],
			[16,-590,16,-600,20.64],[-20,526,-20,513.4,20.65],
			[-22.87,513.4,-22.87,505.4,20.65],[505,226.5625,536,226.5625,20.54],[-562,-37,-562,-46.5,63.42],[42,97,42,80,30],[-571,-45,-571,-70,56.1],[-15,80,15,80,20.31],[-15,-380,15,-380,20.31],[-15,300,15,300,20.31],[-14,516,28,516,20.65]]:
		var p=valley.walk(Vector3(entry[0],0,entry[1]))
		if Vector2(p.x,p.z).distance_to(Vector2(entry[0],entry[1]))>.15:errors.append(["bad landing",entry,p])
		var goal=Vector3(entry[2],entry[4],entry[3])
		var start_at=p
		var inc=Vector3(goal.x-p.x,0,goal.z-p.z).normalized()*.09
		for i in ceili(p.distance_to(goal)/.09)+10:
			if p.distance_to(goal)<.12:break
			p=valley.hunter_move(p,p+inc)
		if p.distance_to(goal)>.2:errors.append(["blocked",start_at,goal,p])
		else:
			for i in ceili(start_at.distance_to(goal)/.09)+10:
				if p.distance_to(start_at)<.16:break
				p=valley.hunter_move(p,p-inc)
			if p.distance_to(start_at)>.2:errors.append(["return",start_at,p])
	# The ledge must support the hunter above the same position as the camp.
	# Drive against the back and both side walls at normal frame steps.
	for x in [14,16,18,21,23,24]:
		var p=valley.walk(Vector3(x,0,-601))
		for j in 180:p=valley.hunter_move(p,p+Vector3.FORWARD*.08)
		if p.z < -611 or p.z > -604 or p.y>23:errors.append(["cave rear",x,p])
	for direction in [-1,1]:
		var p=valley.walk(Vector3(18,0,-600))
		for j in 150:p=valley.hunter_move(p,p+Vector3.RIGHT*direction*.08)
		if p.x < 12.55 or p.x > 25.45:errors.append(["cave side",p])
	if valley.accessible(valley.ground(-4,-613)):errors.append("steep face")
	if valley.clear_line(Vector3(-582,61,-55),Vector3(-577,61,-55)):errors.append("station wall")
	for p in [Vector3(-750,0,760),Vector3(489,0,-533)]:
		if overlay.world(overlay.uv(p)).distance_to(Vector2(p.x,p.z))>.01:errors.append("projection")
		if valley.walk(p*2.).abs().x>800.:errors.append("boundary")
	var me=players[1]
	wildlife.refresh(players)
	wildlife.advance(.016,0.,players)
	var local=wildlife.snapshot(me.p)
	if local.is_empty():errors.append("no wildlife")
	else:
		var replica=preload("res://scripts/world/fauna.gd").new()
		replica.meshes=wildlife.meshes
		replica.receive(local)
		if replica.animals.size()*6!=local.size() or replica.animals[int(local[0])].target.distance_to(Vector3(local[2],local[3],local[4]))>.001:errors.append("wildlife sync")
		replica.free()
		var id=int(local[0])
		var animal=wildlife.animals[id]
		var at=animal.node.position
		wildlife.scare(at+Vector3.RIGHT,2.)
		if animal.startle<=0.:errors.append("wildlife reaction")
		var contact=wildlife.trace(at+UP,Vector3.DOWN,2.)
		if not contact or contact[0]!=id:errors.append("wildlife hit")
		wildlife.strike(id)
		wildlife.refresh(players)
		if wildlife.animals.has(id):errors.append("wildlife respawn")
	var before=me.life
	if debug_panel.flags[5]:errors.append("default teleport")
	for k in [KEY_N,KEY_6,KEY_M]:
		var event=InputEventKey.new()
		event.pressed=true
		event.keycode=k
		_input(event)
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=overlay.uv(pack[0].p)
	_input(click)
	if me.life!=before+1 or me.p.distance_to(pack[0].p)>.1 or me.has("journey") or overlay.opened or debug_panel.opened:errors.append("instant travel")
	print("basin errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
