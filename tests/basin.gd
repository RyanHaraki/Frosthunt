var checked=false
func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var sound=basin_audio
	for key in sound.loops:
		var stream=sound.loops[key].stream
		if not stream.loop or stream.get_length()<15.:errors.append(["ambient loop",key])
	var jungle=Vector3(-400,60,-400)
	var swamp=Vector3(120,20,516)
	sound.locate(jungle,valley)
	if sound.targets.jungle<.7 or sound.wet>.1:errors.append("jungle")
	sound.locate(swamp,valley)
	if sound.targets.marsh<.95 or sound.targets.frogs<.8:errors.append("wetlands")
	sound.locate(Vector3(-3,21,-605),valley)
	if sound.targets.falls<.95:errors.append("waterfall")
	sound.locate(Vector3(18,21,-602),valley)
	if sound.targets.cave<.95 or sound.targets.falls>.2:errors.append("cave")
	sound.locate(Vector3(18,34,-602),valley)
	if sound.cave!=0.:errors.append("cave roof")
	for at in [Vector3(-570,60,-55),Vector3(-571,56,-72),Vector3(-20,20.65,510),Vector3(42,30,80)]:
		sound.locate(at,valley)
		if sound.inside<.9:errors.append(["indoor",at])
	sound.locate(Vector3(42,24,80),valley)
	if sound.inside!=0.:errors.append("under tower")
	for j in 180:sound.advance(self,jungle,1./60.,0.)
	for j in 12:sound.advance(self,swamp,1./60.,0.)
	if sound.loops.jungle.volume_db< -15. or sound.loops.marsh.volume_db< -25.:errors.append("crossfade")
	sound.next_quiet=0.
	for j in 130:sound.advance(self,swamp,1./60.,0.)
	if sound.loops.marsh.volume_db> -20.:errors.append("lull")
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
		replica.receive(local)
		if replica.animals.size()*wildlife.STRIDE!=local.size() or replica.animals[int(local[0])].target.distance_to(Vector3(local[2],local[3],local[4]))>.001:errors.append("wildlife sync")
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
	# Check the live rigs, independent movement and the multiplayer state.
	var critters=preload("res://scripts/world/fauna.gd").new()
	add_child(critters)
	critters.setup(valley)
	for k in 5:
		critters.spawn(k,k,Vector3(-634+k,28.42,506))
		var test_animal=critters.animals[k]
		var skin=test_animal.rig.find_children("*","MeshInstance3D")[0].mesh
		var paint=skin.surface_get_material(0).albedo_texture
		if not paint or paint.get_width()<512:errors.append(["wildlife texture",k])
		critters.animate(test_animal,.03)
		if test_animal.rig.get_bone_count()<3:errors.append(["missing bones",k])
	var runner=critters.animals[3]
	var initial=runner.node.position
	runner.dir=Vector3.RIGHT
	runner.timer=10.
	runner.thirst=20.
	runner.meal=20.
	for j in 180:critters.advance(1./30.,0.,{})
	if runner.node.position.distance_to(initial)<3.1:errors.append(["tethered",runner.node.position])
	var here=runner.node.position
	critters.scare(here+Vector3.RIGHT*3.01,3.)
	if runner.startle>0.:errors.append("startled too far")
	critters.advance(.01,0.,{1:{"p":here+Vector3.RIGHT*2.9}})
	if runner.startle<=0. or runner.dir.x>=0.:errors.append("approach")
	runner.startle=0.
	critters.passing_shot(here+Vector3(-8,1,2),here+Vector3(8,1,2))
	if runner.startle<=0. or runner.dir.z>=0.:errors.append("near miss")
	var proxy=preload("res://scripts/world/fauna.gd").new()
	proxy.receive(critters.snapshot(here))
	if proxy.animals[3].state!=critters.FLEE:errors.append("escape sync")
	proxy.free()
	critters.prune({})
	critters.spawn(3,3,valley.ground(6,-592)+UP*.42)
	runner=critters.animals[3]
	runner.thirst=0.
	runner.meal=40.
	var drank=false
	for j in 900:
		critters.advance(1./30.,0.,{})
		if runner.state==critters.DRINK:
			drank=true
			break
	if not drank:errors.append(["drink",runner.node.position,runner.state])
	# Put a runner in a real grass patch and verify the feeding transition.
	var grazed=false
	for patch in valley.canopy:
		if valley.fern_sites.has(patch) or valley.h(patch.x,patch.y)<23.:continue
		runner.node.position=valley.ground(patch.x,patch.y)+UP*.42
		runner.state=critters.ROAM
		runner.meal=0.
		runner.thirst=10.
		critters.advance(.02,0.,{})
		grazed=runner.state==critters.FEED
		if grazed:break
	if not grazed:errors.append("graze")
	critters.free()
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
	# Instant travel ignores nearby animals but must still have a walkable exit.
	var safe=landing(pack[0].p,0.)
	click.position=overlay.uv(safe)
	_input(click)
	if me.life!=before+1 or me.p.distance_to(safe)>.1 or me.has("journey") or overlay.opened or debug_panel.opened:errors.append("instant travel")
	print("basin errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
