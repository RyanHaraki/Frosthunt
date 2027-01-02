extends SceneTree
# Check posed joints relative to the rib cage, independently of the physics
# collision filters. Ignore the attachment inside the hip or shoulder.
const Catalog=preload("res://scripts/animals/catalog.gd")
const Limbs=preload("res://scripts/paras/limbs.gd")
const Spino=preload("res://scripts/spino/limbs.gd")
const SpinoAnatomy=preload("res://scripts/spino/anatomy.gd")
var failures=[]
var seen={}
class Flat:
	var level=0.
	func water_level(_p):return level
	func ground(x,z):return Vector3(x,0,z)

func check_pose(key,r):
	var points={}
	var a:Vector3
	var b:Vector3
	var radius:float
	match key:
		&"parasaurolophus":
			a=Limbs.CHEST
			b=Limbs.HIP
			radius=Limbs.RADIUS
			var inv=r.body_frame.affine_inverse()
			for s in [-1.,1.]:
				var i=7 if s<0 else 11
				var x=s*Limbs.REAR
				points[i]=[inv*(r.get_bone_pose(i)*Vector3(x,1.177,.23)),.218]
				points[i+1]=[inv*(r.get_bone_pose(i+1)*Vector3(x,.57,.94)),.17]
				points[i+3]=[inv*(r.get_bone_pose(i+3)*Vector3(x,.125,.41)),.13]
				i+=8
				x=s*Limbs.FRONT
				points[i]=[inv*(r.get_bone_pose(i)*Vector3(x,.91,-.83)),.151]
				points[i+1]=[inv*(r.get_bone_pose(i+1)*Vector3(x,.247,-1.18)),.12]
				points[i+3]=[inv*(r.get_bone_pose(i+3)*Vector3(x,.106,-1.32)),.1]
		&"spinosaurus":
			a=Spino.CHEST
			b=Spino.HIP
			radius=Spino.RADIUS
			var inv=r.body_frame.affine_inverse()
			for j in 4:
				var side=-1. if j%2==0 else 1.
				for k in 4:
					var i=7+j*4+k
					var p=inv*(r.get_bone_pose(i)*Spino.joint(k+1,side,j<2))
					var size=SpinoAnatomy.RADII[0 if j<2 else 1][k]
					points[i]=[p,size]
					if p.x*side<size:failures.append(["limb crossed midline",i,p])
		&"utahraptor":
			a=Vector3(0,0,-.89)
			b=Vector3(0,0,.35)
			radius=.31
			var inv=r.get_node("Core").transform.affine_inverse()
			for s in ["L","R"]:
				for limb in ["Shin","Foot","Arm"]:
					var p=inv*r.get_node(limb+s).transform
					points[limb+s]=[p*Vector3(0,-.47,-.14) if limb=="Arm" else p.origin,.06]
		_:
			failures.append("Missing limb checks for "+str(key))
			return
	for id in points:
		var p=points[id][0]
		var gap=p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b))-radius-points[id][1]
		var label=str(key)+"/"+str(id)
		if not p.is_finite() or gap<-.05:
			if not failures.has(label):print(label," clearance ",gap," at ",p);failures.append(label)

# Check support on level ground independently of track metadata.
func check_stride(r,speed):
	var contacts=[false,false,false,false]
	for frame in 64:
		r.pose(.3,speed,1.,0.,TAU*frame/64.)
		check_pose(&"parasaurolophus",r)
		var loaded=0
		for j in 4:
			var b=7+4*j
			var rear=j<2
			var x=(Limbs.REAR if rear else Limbs.FRONT)*(-1. if j%2==0 else 1.)
			var joint=Vector3(x,.57,.94) if rear else Vector3(x,.247,-1.18)
			var pad=Vector3(x,.012,.599) if rear else Vector3(x,.021,-1.225)
			if (r.get_bone_pose(b+1)*joint).distance_to(r.get_bone_pose(b+2)*joint)>.002:
				failures.append(["ankle or wrist gap",speed,frame,j])
			var height=(r.get_bone_pose(b+3)*pad).y
			if height<.025:
				contacts[j]=true
				if rear:loaded+=1
			if speed>=5.8 and not rear and height<.4:
				failures.append(["low forefoot",speed,frame,j])
		if speed>=5.8:
			var tail=r.get_bone_pose(6)*Vector3(0,1.59,5.1)
			var chest=r.body_frame*Limbs.CHEST
			var hip=r.body_frame*Limbs.HIP
			if loaded>1 or tail.y<1. or chest.y<hip.y+.15:
				failures.append(["sprint balance",speed,frame])
		if failures:return
	if not contacts[0] or not contacts[1] or (speed<=3.8 and contacts.has(false)):
		failures.append(["missing contact",speed,contacts])

# The forelimbs carry weight on the knuckles. A wrist near the ground
# with a floating palm or a claw driven through it is not a valid step.
func spino_pad(r,j):
	var side=-1. if j%2==0 else 1.
	var point=Spino.joint(3,side,j<2)
	var pose=r.get_bone_pose((10 if j<2 else 9)+j*4)
	if j<2:return pose*Vector3(point.x,.014,.62)
	return pose*point-Vector3.UP*.119

func check_spino_stride(r,speed):
	var contacts=[0,0,0,0]
	for frame in 64:
		r.pose(.3,speed,1.,0.,TAU*frame/64.)
		check_pose(&"spinosaurus",r)
		for j in 4:
			var pad=spino_pad(r,j)
			for k in range(1,4):
				var joint=Spino.joint(k,-1. if j%2==0 else 1.,j<2)
				var i=7+j*4+k
				if (r.get_bone_pose(i)*joint).distance_to(r.get_bone_pose(i-1)*joint)>.002:
					failures.append(["joint gap",speed,frame,j,k])
			if pad.y<.03:contacts[j]+=1
			if pad.y<-.02:failures.append(["buried pad",speed,frame,j,pad.y])
			if j>=2:
				var tip=Spino.joint(4,-1. if j==2 else 1.,false)
				var claw=r.get_bone_pose(10+j*4)*tip
				if claw.y<.03:failures.append(["buried claw",speed,frame,j,claw.y])
		# A low bite folds the rear hock tightly against the belly.
		r.pose(.3,speed,1.,0.,TAU*frame/64.,.08,-1.,0.,0.,0.,1.)
		check_pose(&"spinosaurus",r)
		r.pose(.3,speed,1.,0.,TAU*frame/64.,.08,-1.,0.,0.,0.,0.,1.)
		check_pose(&"spinosaurus",r)
		if failures:return
	for count in contacts:
		if count<(64 if speed==0. else 8) or (speed>1. and count==64):
			failures.append(["four-foot contact",speed,contacts])
			return

# Sample the transition as well as full strokes. At float depth every
# limb must clear the virtual bed, and the head must stay above water.
func check_water(game,d,r):
	var pool=Flat.new()
	var start=d.p
	var draft=d.kind.float_depth
	var key=d.kind.key
	d.speed=d.kind.swim_speed
	for fraction in [.4,.75,.84,.92,1.]:
		pool.level=start.y+fraction*draft
		preload("res://scripts/animals/water.gd").sample(pool,d)
		var reach=[]
		for frame in 48:
			d.phase=TAU*frame/48.
			game.elapsed+=1./30.
			d.kind.animate(game,d,r,start,0.,0.,Vector3.FORWARD,120.,1./30.)
			check_pose(key,r)
			if d.kind.landmarks(r)[1].y<pool.level:
				failures.append([key,"submerged head",fraction,frame])
			var pads=[]
			if key==&"parasaurolophus":
				for j in 4:
					var x=(Limbs.REAR if j<2 else Limbs.FRONT)*(-1. if j%2==0 else 1.)
					var point=Vector3(x,.012,.599) if j<2 else Vector3(x,.021,-1.225)
					var joint=Vector3(x,.57,.94) if j<2 else Vector3(x,.247,-1.18)
					var b=7+j*4
					if (r.get_bone_pose(b+1)*joint).distance_to(r.get_bone_pose(b+2)*joint)>.002:
						failures.append(["swim ankle or wrist gap",fraction,frame,j])
					pads.append(r.get_bone_pose(10+j*4)*point)
			elif key==&"spinosaurus":
				for j in 4:pads.append(spino_pad(r,j))
			elif key==&"utahraptor":
				for side in ["L","R"]:
					pads.append(r.get_node("Foot"+side).transform*d.kind.gait.PAD)
			if fraction<1.:continue
			for i in pads.size():
				if pads[i].y<.05:failures.append([key,"grounded paddle",i,frame,pads[i]])
				if frame==0:reach.append(Vector2(pads[i].z,pads[i].z))
				reach[i].x=minf(reach[i].x,pads[i].z)
				reach[i].y=maxf(reach[i].y,pads[i].z)
		for span in reach:
			if span.y-span.x<.36:failures.append([key,"static paddle",span])
	d.p=start
	d.wade=0.
	d.swim=0.

func _initialize():run.call_deferred()
func run():
	for entry in Catalog.ENTRIES:
		var game=load("res://hunt.tscn").instantiate()
		root.add_child(game)
		current_scene=game
		await process_frame
		seed(8317)
		game.start(0,entry.counts.keys()[0],entry.bit)
		game.set_physics_process(false)
		var d=game.pack[0]
		var r=game.models[0]
		if entry.key==&"parasaurolophus":
			for pace in [1.64,3.,3.8,4.,4.4,5.,5.8,8.,11.2]:
				check_stride(r,pace)
				if failures:
					print(failures)
					quit(1)
					return
		if entry.key==&"spinosaurus":
			var level_rig=d.kind.model(game,game.valley.reserve,false)
			for pace in [0.,1.64,2.1,4.,6.,8.,10.,12.,14.6]:
				check_spino_stride(level_rig,pace)
				if failures:
					print(failures)
					quit(1)
					return
			level_rig.queue_free()
		check_water(game,d,r)
		if failures:
			print(failures.slice(0,5))
			quit(1)
			return
		for speed in [0.,2.,8.]:
			d.speed=speed
			for i in 32:
				d.phase=TAU*(i+int(speed)*3)/32.
				game.elapsed+=1./30.
				d.kind.animate(game,d,r,d.p,0.,0.,Vector3.FORWARD,120.,1./30.)
				check_pose(entry.key,r)
				if failures:quit(1);return
			var rig=d.kind.new_ragdoll()
			game.add_child(rig)
			var copy=d.kind.model(game,game.valley.reserve,false)
			copy.transform=r.transform
			copy.position-=d.p
			d.kind.restore(copy,d.kind.capture(r))
			rig.setup(copy,Flat.new(),Vector3.FORWARD*speed)
			for i in 310:
				await physics_frame
				check_pose(entry.key,copy)
			rig.queue_free()
			copy.queue_free()
		seen[entry.key]=true
		game.queue_free()
		await process_frame
	print("Limb clearance ",seen.keys()," failures ",failures)
	quit(int(not failures.is_empty() or seen.size()!=Catalog.ENTRIES.size()))
