var checked=false
func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	for i in 4:
		if i>0:
			var next=free_outfit()
			if next!=i:errors.append("assignment")
			players[i+1]=players[1].duplicate(true)
			players[i+1].outfit=next
		var u=players[i+1]
		handling.arms.select(i)
		for profile in weapons:
			load_view(profile)
			var sheet=handling.arms.SHEETS[i]
			for node in [handling.left_arm,handling.right_arm]:
				if node.material_override.get_shader_parameter("outfit")!=sheet:errors.append("sleeve")
			for node in [handling.grip,handling.support]:
				for surface in node.mesh.get_surface_count():
					if node.get_surface_override_material(surface).get_shader_parameter("outfit")!=sheet:errors.append("glove")
			if scanner.arms.surface("glove",true).get_shader_parameter("outfit")!=sheet:errors.append("scanner glove")
		var actor=HUNTER.new()
		add_child(actor)
		actor.setup(i)
		var mesh=actor.sk.get_node("Outfit").mesh
		var tris=mesh.surface_get_array_index_len(0)/3
		print(HUNTER.NAMES[i]," triangles ",tris)
		if mesh.get_surface_count()!=1 or tris<=0 or tris>850:errors.append("mesh budget")
		if actor.sk.get_bone_count()!=15:errors.append("rig")
		for j in weapons.size():
			var held=weapons[j].world_model.instantiate()
			held.name="Held"
			actor.add_child(held)
			u.slot=j
			u.gear=1
			u.aiming=j%2==0
			u.scanning=j==3
			u.pitch=lerpf(-1.38,1.38,float(j)/(weapons.size()-1))
			u.low=i%2==1
			var decoded={}
			unpack_equipment(decoded,int(PackedFloat32Array([equipment_word(u)])[0]))
			for field in ["slot","gear","outfit","aiming","scanning"]:
				if decoded[field]!=u[field]:errors.append(field)
			if absf(decoded.pitch-u.pitch)>.0014:errors.append("pitch")
			for frame in 30:
				actor.position.z-=.08
				actor.step_pose(1./60.,u,weapons[j])
			if actor.scanner.visible!=u.scanning:errors.append("scanner")
			for b in actor.sk.get_bone_count():
				if not actor.sk.get_bone_global_pose(b).is_finite():errors.append("pose")
			u.scanning=false
			u.pitch=0.
			for frame in 40:actor.step_pose(1./60.,u,weapons[j])
			var size=held.transform.basis.get_scale().z
			if not held.visible or size>=.81 or size<.66:errors.append("world gun scale")
			var tip=actor.OFFSET+Vector3(0.,0.,actor.held_bounds.position.z)
			if actor.held_bounds.size.z<.20:errors.append("missing gun bounds")
			actor.step_pose(1./60.,u,weapons[j],null,func(_from,_to):return true)
			var close_tip=held.transform*tip
			if close_tip.z<-.25 or close_tip.y<.06 or actor.tucked!=1.:errors.append("weapon clearance")
			for frame in 15:actor.step_pose(1./60.,u,weapons[j])
			if actor.tucked!=0.:errors.append("weapon recovery")
			held.free()
		u.gear=2
		for frame in 24:actor.step_pose(1./60.,u,weapons[u.slot])
		if not actor.optics.visible:errors.append("binoculars")
		u.hp=0
		actor.step_pose(1./60.,u,weapons[u.slot])
		var fall=actor.rag
		if not fall or fall.parts.size()!=15 or actor.optics.visible:errors.append("ragdoll")
		actor.step_pose(1./60.,u,weapons[u.slot])
		if actor.rag!=fall:errors.append("duplicate fall")
		u.hp=100
		actor.step_pose(1./60.,u,weapons[u.slot])
		if actor.rag:errors.append("ragdoll cleanup")
		actor.free()
	if free_outfit()!=-1:errors.append("full party")
	players.erase(2)
	if free_outfit()!=1:errors.append("slot reuse")
	print("hunter errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
