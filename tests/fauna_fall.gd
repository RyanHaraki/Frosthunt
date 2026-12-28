
var fall_frame=0
var fall_test
var fall_errors=[]
var takeoff_y=0.
func _process(_dt):
	if not playing:return
	fall_frame+=1
	if fall_frame==1:
		fall_test=preload("res://scripts/world/fauna.gd").new()
		add_child(fall_test)
		fall_test.setup(valley)
		for k in 5:
			var p=Vector3(-637.+k*2.,28.+[1.4,.1,.4,.42,fall_test.cruise_height(k)][k],506.)
			if k==2:p=Vector3(-4,19.81,-591)
			fall_test.spawn(k,k,p)
			var a=fall_test.animals[k]
			if k==fall_test.GLIDER:
				takeoff_y=p.y
				if a.cruise<16. or a.cruise>22.:fall_errors.append("glider cruise")
				for at in [Vector2(-4,-591),Vector2(-570,-55),Vector2(-16,-579)]:
					var surface=maxf(valley.h(at.x,at.y),20.)
					a.node.position=Vector3(at.x,surface+12.,at.y)
					a.dir=Vector3.RIGHT
					for frame in 150:fall_test.move_animal(a,1./60.)
					var end=a.node.position
					if end.y-maxf(20.,valley.h(end.x,end.z))<15.:fall_errors.append(["clearance",at,end])
				a.node.position=p
				a.velocity=Vector3.ZERO
			if k==fall_test.FROG:
				a.call=0.
				fall_test.cue(a,.016)
				if a.sound.stream!=fall_test.RIBBIT:fall_errors.append("frog call")
			fall_test.animate(a,.016)
			var snapshot=fall_test.snapshot(p)
			fall_test.strike(k,Vector3.RIGHT,Vector3.UP*.02)
			fall_test.receive(snapshot)
			if fall_test.animals.has(k) or not fall_test.lost.has(k):fall_errors.append(["revived",k])
			var rag=fall_test.remains[k]
			if rag.parts.size()!=rag.rig.get_bone_count():fall_errors.append(["joints",k])
			if a.sound.playing:fall_errors.append(["sound",k])
	if fall_frame==30:
		var glider=fall_test.remains[4].model.position
		if glider.y>=takeoff_y-.3 or glider.y<takeoff_y-5. or glider.x<=-629.:fall_errors.append(["flight",glider])
	if fall_frame==330:
		for k in 5:
			var rag=fall_test.remains[k]
			var p=rag.model.position
			var surface=20. if k==2 else valley.h(p.x,p.z)
			print("rest ",k," ",p," above ",p.y-surface)
			if not p.is_finite() or p.y<surface-.08 or p.y>surface+.24:fall_errors.append(["floor",k,p])
			if rag.is_physics_processing() or not rag.parts.is_empty():fall_errors.append(["active",k])
			if not rag.model.visible:fall_errors.append(["missing",k])
			rag.ttl=0.
	if fall_frame==333:
		if not fall_test.remains.is_empty():fall_errors.append("cleanup")
		print("fauna fall errors ",fall_errors)
		get_tree().quit(0 if fall_errors.is_empty() else 1)
