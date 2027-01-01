var arsenal_checked=false
func _process(_dt):
	if not playing or arsenal_checked:return
	arsenal_checked=true
	var errors=[]
	var parts={"barrett":["Receiver","Bolt","Frame","Magazine"],"carbine":["Rifle","Bolt"],"double":["Lock","Barrels","HullL","HullR"]}
	for weapon_id in ["pistol","thompson","plasma"]:
		parts[weapon_id]=parts["barrett"].duplicate()
	for gun in parts:
		for suffix in ["","_held"]:
			var path="res://models/%s/%s%s.glb"%[gun,gun,suffix]
			var model=load(path).instantiate()
			var required=parts[gun].duplicate()
			if gun=="double" and suffix=="_held":
				for hull in ["HullL","HullR"]:
					required.erase(hull)
					if model.has_node(hull):errors.append(["exposed remote shell",hull])
			if suffix=="":
				required.append_array(["Grip","Hand","LeftArm","RightArm"])
				if gun=="carbine":required.append("Round")
			var triangles=0
			for part in required:
				var piece=model.get_node_or_null(part)
				if not piece is MeshInstance3D:
					errors.append([path,part])
					continue
				if part not in parts[gun]:continue
				triangles+=piece.mesh.get_faces().size()/3
				for i in piece.mesh.get_surface_count():
					var mat=piece.mesh.surface_get_material(i)
					if not mat or mat.resource_name!=("Manta56" if gun=="plasma" else "Field46"):errors.append([path,part,"finish"])
			if triangles<=0 or triangles>900:errors.append([path,triangles])
			model.free()
	for index in weapons.size():
		if not weapons[index].break_action:continue
		draw_gear(1,index)
		for t in [0.,.2,.31,.55,.96,1.]:
			handling.hinge(t,1.,0)
			for hull in ["HullL","HullR"]:
				if handling.model.get_node(hull).visible!=(t==.2 or t==.55):
					errors.append(["shell visibility",hull,t])
	draw_gear(1,3)
	handling.start_ammo=0
	for frame in 121:
		handling.box_reload(frame/120.,1.,1.)
		var mag=handling.mag
		# The magazine top is 13.15 cm above the grip opening when seated.
		if mag.position.y>-.132 and (absf(mag.position.x)+absf(mag.position.z)+absf(mag.rotation.z))>.0001:
			errors.append(["magazine intersects grip",frame])
	if not handling.mag.transform.is_equal_approx(Transform3D.IDENTITY):errors.append("magazine not seated")
	print("weapon mesh errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
