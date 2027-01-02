
var fall_frame=0
var fall_test
var fall_errors=[]
var takeoff_y=0.
var wrists=[]
var contact_seen=false
func _process(_dt):
	if not playing:return
	fall_frame+=1
	if fall_frame==1:
		fall_test=preload("res://scripts/world/fauna.gd").new()
		add_child(fall_test)
		fall_test.setup(valley)
		fall_test.spawn(99,fall_test.GLIDER,valley.ground(-634.,506.))
		fall_test.strike(99,Vector3.ZERO,Vector3.ZERO,true)
		if fall_test.animals.has(99) or not fall_test.lost.has(99) or fall_test.remains.has(99):
			fall_errors.append("glider disintegration")
		for k in fall_test.MODELS.size():
			var p=valley.ground(-637.+k*2.,506.)
			p.y+=fall_test.BELLY[k]
			match k:
				fall_test.SKIMMER:p.y+=1.4
				fall_test.FISH:p=Vector3(-4,19.81,-591)
				fall_test.GLIDER:p.y+=fall_test.cruise_height(k)
				fall_test.RAVEN,fall_test.SAIGA:p.y+=2.-fall_test.BELLY[k]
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
			if k!=fall_test.SAIGA:fall_test.animate(a,.016)
			var snapshot=fall_test.snapshot(p)
			var shot=Vector3.RIGHT
			if k==3:shot*=weapons[1].impact_strength(weapons[1].projectile_speed,5.,.55)
			var center=a.rig.global_transform*a.rig.get_bone_global_pose(a.bones.Body)
			var hit=fall_test.trace(center.origin+Vector3.LEFT,Vector3.RIGHT,1.5)
			if not hit or hit[0]!=k:
				fall_errors.append(["trace",k])
				continue
			var mark=fall_test.bullet_mark(a,hit[2],center.origin,Vector3.RIGHT,weapons[0])
			if mark[0]!="Body" or mark[1].x>=0. or mark[3]<=0.:fall_errors.append(["skin entry",k,mark])
			fall_test.strike(k,shot,Vector3.UP*.02,false,[mark])
			fall_test.receive(snapshot)
			if fall_test.animals.has(k) or not fall_test.lost.has(k):fall_errors.append(["revived",k])
			var rag=fall_test.remains[k]
			if k==3:
				var push=rag.parts[0].linear_velocity
				if push.x<9. or push.y<1.:fall_errors.append(["runner knockback",push])
			if rag.parts.size()!=rag.rig.get_bone_count():fall_errors.append(["joints",k])
			if a.sound.playing:fall_errors.append(["sound",k])
			for body in rag.parts:
				if not (body.collision_layer & body.collision_mask & rag.floor_layer):fall_errors.append(["self collision",k])
			# Drive the two lower forelegs together in midair before the floor
			# can affect the outcome. Without self-contact they swap sides.
			if k==fall_test.SAIGA:
				for body in rag.parts:
					body.linear_velocity=Vector3.ZERO
					body.angular_velocity=Vector3.ZERO
				for side in [-1,1]:
					var wrist=rag.parts[rag.rig.find_bone("Wrist"+str(side))]
					wrist.contact_monitor=true
					wrist.max_contacts_reported=8
					wrist.linear_velocity=Vector3.LEFT*side*2.
					wrists.append(wrist)
	if fall_frame<20:
		if wrists[0].get_colliding_bodies().has(wrists[1]):contact_seen=true
		if wrists[0].position.x>=wrists[1].position.x:fall_errors.append(["crossed forelegs",fall_frame])
	if fall_frame==30:
		if not contact_seen:fall_errors.append("missing foreleg contact")
		var glider=fall_test.remains[4].model.position
		if glider.y>=takeoff_y-.3 or glider.y<takeoff_y-5. or glider.x<=-629.:fall_errors.append(["flight",glider])
	if fall_frame==330:
		for k in fall_test.MODELS.size():
			var rag=fall_test.remains[k]
			var p=rag.model.position
			var surface=20. if k==2 else valley.h(p.x,p.z)
			print("rest ",k," ",p," above ",p.y-surface)
			if not p.is_finite() or p.y<surface-.08 or p.y>surface+.24:fall_errors.append(["floor",k,p])
			if rag.is_physics_processing() or not rag.parts.is_empty():fall_errors.append(["active",k])
			if not rag.model.visible:fall_errors.append(["missing",k])
			var overlay=rag.model.find_children("*","MeshInstance3D")[0].material_overlay
			if not overlay or overlay.get_shader_parameter("mark_count")!=1:fall_errors.append(["missing wound",k])
			rag.ttl=0.
	if fall_frame==333:
		check_wildlife_shots()
		if not fall_test.remains.is_empty():fall_errors.append("cleanup")
		print("fauna fall errors ",fall_errors)
		get_tree().quit(0 if fall_errors.is_empty() else 1)

func check_wildlife_shots():
	var p=valley.ground(-630.,504.)+UP*.62
	wildlife.spawn(-10,wildlife.SAIGA,p)
	var a=wildlife.animals[-10]
	var pose=wildlife.pose_data(a.rig)
	var at=a.node.transform
	var mark=wildlife.bullet_mark(a,a.bones.Head,(a.rig.global_transform*a.rig.get_bone_global_pose(a.bones.Head)).origin,Vector3.LEFT,weapons[0])
	# Simulate a guest whose last snapshot omitted this animal.
	wildlife_fall(-11,a.k,at,pose,Vector3.ZERO,Vector3.RIGHT,Vector3.ZERO,0,[mark])
	var guest=wildlife.remains[-11].model.find_children("*","MeshInstance3D")[0]
	if guest.material_overlay.get_shader_parameter("mark_count")!=1:fall_errors.append("guest head wound")
	wildlife.discard(-11)
	var w=weapons[0]
	for profile in weapons:
		if profile.projectiles>1:
			w=profile
			break
	var before=trails.history.size()
	for pellet in IMPACT.LIMIT+2:
		var src=p+Vector3.RIGHT+UP*(pellet-6)*.01
		projectiles.append({owner=1,profile=w,charged=false,volley=1,pellet=pellet,p=src,v=Vector3.LEFT*w.projectile_speed,left=100.,limit=100.})
	ballistics(.016)
	var body=wildlife.remains[-10].model.find_children("*","MeshInstance3D")[0]
	if body.material_overlay.get_shader_parameter("mark_count")!=IMPACT.LIMIT:fall_errors.append("pellet limit")
	if trails.history.size()!=before+1 or trails.history[-1][4]!=2.:fall_errors.append("wildlife spatter")
	wildlife.discard(-10)
