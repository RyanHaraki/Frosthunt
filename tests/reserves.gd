
var checked_reserve=false
func _process(_dt):
	if not playing or checked_reserve:return
	checked_reserve=true
	var errors=[]
	if valley.reserve!=launch_reserve() or valley.atlas==null:errors.append("map")
	if valley.sight!=192. or valley.e.fog_depth_end!=192.:errors.append("fog distance")
	# Stay in one habitat beyond the former random 52–100 second lull.
	var saved_pos=pos
	var saved_tick=tick
	tick=0
	var saved_time=elapsed
	var sites={4:Vector3(120,20,516),5:Vector3(740,36,557),6:Vector3(-300,55,300)}
	pos=sites.get(valley.reserve,pos)
	var layers=basin_audio.loops.values() if basin_audio else [wind,birds]
	var levels=[]
	for i in 1400:
		tick+=6
		elapsed+=.1
		update_ambience(.1)
		if i==199:
			for layer in layers:levels.append(layer.volume_db)
		if i>=200:
			for j in layers.size():
				if absf(layers[j].volume_db-levels[j])>.1:
					errors.append(["ambient drift",j,i])
					break
			if not errors.is_empty():break
	pos=saved_pos
	tick=saved_tick
	elapsed=saved_time
	var lead=players[1].p
	for peer in range(2,5):
		var at=spawn_point()
		if at.distance_to(lead)>15. or occupied(at,1.75) or not valley.can_land(at):errors.append(["group spawn",lead,at])
		players[peer]={p=at,hp=100,low=false}
		var toward=at-lead
		var stop=move_hunter(1,lead,at+toward,{})
		if (stop-at).dot(toward)>0. or stop.distance_to(at)<HUNTER_GAP-.01:errors.append("hunter collision")
		if not gun_blocked(lead+UP,at+UP,1):errors.append("weapon clearance")
	for peer in range(2,5):players.erase(peer)
	var expected={0:"0",4:"4",5:"model_cinder",6:"6"}[valley.reserve]
	var atlas=load("res://models/raptor/cinder/"+expected+".png")
	for i in pack.size():
		var rig=models[i].get_node("Cinder")
		if rig.coat.get_shader_parameter("scales")!=preload("res://models/raptor/cinder/scales.res"):errors.append(["scales",i])
		if rig.coat.get_shader_parameter("atlas")!=atlas:errors.append(["coat",i])
		var jaw=models[i].get_node("Jaw")
		if rig.find_bone("Jaw")<0 or jaw.visible or rig.mouth.transform!=jaw.transform:errors.append(["jaw",i])
		if rig.face.transform!=models[i].get_node("Skull").transform:errors.append(["face",i])
		if rig.get_node("Body").mesh!=models[0].get_node("Cinder/Body").mesh:errors.append("unshared body")
	var live=models[0].get_node("Cinder")
	live.blink_time=.08
	live._process(0.)
	if live.eyes.get_shader_parameter("closed")<.99:errors.append("blink")
	live._process(.2)
	if live.eyes.get_shader_parameter("closed")!=0.:errors.append("reopen")
	var dead=raptors.model(self,valley.reserve,false)
	var corpse=dead.get_node("Cinder")
	if corpse.is_processing() or corpse.coat.get_shader_parameter("atlas")!=atlas:errors.append("dead raptor")
	dead.free()
	var basin=valley.reserve==valley.BASIN
	var cover_materials=[valley.reeds,valley.fronds,valley.grove.meshes[5].surface_get_material(0)]
	var leaves=["basin_reeds","basin_fern","basin_fern"] if basin else ["reed","fan","fern"]
	for i in cover_materials.size():
		var material=cover_materials[i]
		if material.get_shader_parameter("leaf")!=load("res://textures/foliage/"+leaves[i]+".png"):
			errors.append(["wrong cover texture",i])
		if bool(material.get_shader_parameter("open_blades"))!=basin:errors.append(["cover cutout",i])
	# Old bones and fresh remains each share one textured surface.
	for fresh in [false,true]:
		var remains=raptors.territories.ribs(fresh)
		if remains.get_surface_count()!=1 or remains.surface_get_material(0).albedo_texture!=preload("res://textures/terrain/remains.png"):
			errors.append(["remains material",fresh])
		var arrays=remains.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_TEX_UV].size()!=arrays[Mesh.ARRAY_VERTEX].size() or remains.get_faces().size()>6000:
			errors.append(["remains UVs or triangle count",fresh])
	# Shared terrain must match the collision grid for both map scales.
	var cells=roundi(valley.TILE/valley.CELL)
	if valley.grid.surface_get_array_len(0)!=(cells+1)*(cells+1) or valley.grid.surface_get_array_index_len(0)!=cells*cells*6:errors.append("terrain grid")
	if valley.earth.get_shader_parameter("relief")!=valley.relief or trails.multimesh.mesh.material.get_shader_parameter("relief")!=valley.relief:errors.append("terrain texture")
	var grass=valley.grove.short_grass
	var mat=grass.surface_get_material(0)
	if not mat.get_shader_parameter("grounded") or mat.get_shader_parameter("relief")!=valley.relief or mat.get_shader_parameter("cell_size")!=valley.CELL:
		errors.append("short grass terrain binding")
	var blades=grass.surface_get_arrays(0)
	var midpoints=0
	for i in blades[Mesh.ARRAY_VERTEX].size():
		var uv=blades[Mesh.ARRAY_TEX_UV][i]
		if uv.y<.99:continue
		if blades[Mesh.ARRAY_VERTEX][i].y>-.08:errors.append("exposed grass root")
		if absf(uv.x-.5)<.01:midpoints+=1
	if midpoints<3:errors.append("missing grass root subdivisions")
	if dens.size()!=valley.population or survey.points.size()!=valley.population:errors.append("survey")
	for i in pack.size():
		var p=pack[i].home
		if p.y<20.3 or not valley.accessible(p):errors.append(["spawn",i,p])
		if valley.reserve==valley.BASIN:
			if pack[i].partner!=-1 or valley.paired:errors.append("paired in Basin")
			for j in i:
				if dens[i].distance_to(dens[j])<200.:errors.append("shared den")
		if i<valley.paired and dens[i]!=dens[i^1]:errors.append("pair")
		if not raptors.territories.feeding[i].is_finite():errors.append("feeding")
	if raptors.territories.roll_dens(valley)==dens:errors.append("fixed dens")
	for point in [Vector3.ZERO,Vector3(900,0,1100),Vector3(-800,0,-600)]:
		var p=landing(point,65.)
		if not valley.can_land(p) or p.y<20.2:errors.append(["landing",p])
		for d in pack:
			if p.distance_to(d.p)<65.:errors.append("unsafe landing")
	toggle_map(true)
	if not overlay.tablet.visible or overlay.MAP.intersects(overlay.CONFIRM):errors.append("tablet layout")
	if overlay.tablet.material.get_shader_parameter("atlas")!=valley.atlas or overlay.tablet.material.get_shader_parameter("relief")!=valley.relief:errors.append("tablet terrain")
	for fraction in [Vector2(.01,.01),Vector2(.5,.5),Vector2(.99,.99)]:
		var click=overlay.MAP.position+fraction*overlay.MAP.size
		map_click(click)
		if overlay.destination==null or overlay.uv(Vector3(overlay.destination.x,0,overlay.destination.y)).distance_to(click)>.01:errors.append("tablet selection")
	toggle_map(false)
	if overlay.tablet.visible or overlay.destination!=null:errors.append("lower tablet")
	var esc=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	_input(esc)
	if not get_tree().paused or not pause_menu.visible:errors.append("pause")
	var time=elapsed
	await get_tree().process_frame
	if elapsed!=time:errors.append("time advanced")
	pause_menu.get_node("Resume").pressed.emit()
	if get_tree().paused or pause_menu.visible:errors.append("resume")
	if not projectiles.is_empty():errors.append("unexpected shot")
	# Build a 56-degree face between two benches, then a submerged region.
	# Use the live height sampler, collision solver and both tablet paths.
	var saved=valley.heights.duplicate()
	var cell=valley.CELL
	for z in range(97,104):
		for x in range(97,104):
			valley.heights[z*1025+x]=50.+clampf(x-100,0.,1.)*cell*1.5
	var foot=valley.ground(-412.05*cell,-411.5*cell)
	var top=valley.ground(-410.95*cell,foot.z)
	var face=valley.ground(-411.5*cell,foot.z)
	if valley.accessible(face) or valley.can_land(face):errors.append("cliff landing")
	for start in [foot,top]:
		var stop=valley.hunter_move(start,face,{lift=.8})
		if absf(stop.y-start.y)>.01:errors.append(["cliff movement",start,stop])
	for z in range(97,104):
		for x in range(97,104):
			valley.heights[z*1025+x]=50.+(x-100)*cell
	if valley.can_land(face):errors.append("travel onto a walkable but steep slope")
	if valley.slope_pace(face,Vector3.RIGHT)>.7 or valley.slope_pace(face,Vector3.LEFT)>.7 or valley.slope_pace(face,Vector3.BACK)!=1.:errors.append("slope pace")
	valley.heights.fill(10.)
	var hunter=players[1]
	var life=hunter.life
	var origin=hunter.p
	debug_panel.flags[5]=true
	map_click(overlay.uv(face))
	debug_panel.flags[5]=false
	queue_travel(1,Vector2(face.x,face.z))
	elapsed+=TRAVEL_DELAY+.01
	update_travel(hunter)
	if hunter.life!=life or hunter.p!=origin or hunter.has("journey") or overlay.travel_notice_until<=elapsed:errors.append("unsafe fallback")
	valley.heights=saved
	print("reserve ",valley.reserve," errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
