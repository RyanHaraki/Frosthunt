
var checked_reserve=false
func _process(_dt):
	if not playing or checked_reserve:return
	checked_reserve=true
	var errors=[]
	if valley.reserve!=launch_reserve() or valley.atlas==null:errors.append("map")
	# Shared terrain must match the collision grid for both map scales.
	var cells=roundi(valley.TILE/valley.CELL)
	if valley.grid.surface_get_array_len(0)!=(cells+1)*(cells+1) or valley.grid.surface_get_array_index_len(0)!=cells*cells*6:errors.append("terrain grid")
	if valley.earth.get_shader_parameter("relief")!=valley.relief or trails.multimesh.mesh.material.get_shader_parameter("relief")!=valley.relief:errors.append("terrain texture")
	if dens.size()!=valley.population or survey.points.size()!=valley.population:errors.append("survey")
	for i in pack.size():
		var p=pack[i].home
		if p.y<20.3 or not valley.accessible(p):errors.append(["spawn",i,p])
		if valley.reserve==valley.BASIN:
			if pack[i].partner!=-1 or valley.paired:errors.append("paired in Basin")
			for j in i:
				if dens[i].distance_to(dens[j])<200.:errors.append("shared den")
		if i<valley.paired and dens[i]!=dens[i^1]:errors.append("pair")
		if not territories.feeding[i].is_finite():errors.append("feeding")
	if territories.roll_dens(valley)==dens:errors.append("fixed dens")
	for point in [Vector3.ZERO,Vector3(900,0,1100),Vector3(-800,0,-600)]:
		var p=landing(point,65.)
		if not valley.accessible(p) or p.y<20.2:errors.append(["landing",p])
		for d in pack:
			if p.distance_to(d.p)<65.:errors.append("unsafe landing")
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
	print("reserve ",valley.reserve," errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
