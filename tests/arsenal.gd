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
	print("weapon mesh errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
