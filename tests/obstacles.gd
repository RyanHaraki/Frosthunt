extends SceneTree

func _initialize():run.call_deferred()

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(9182)
	game.start(0,0,3)
	game.set_physics_process(false)
	var land=game.valley
	var pack=game.pack
	# Find a gentle slope. Isolate a low rock and a trunk in its tile.
	var center=Vector3.ZERO
	for i in 100:
		var site=land.ground(62+125*(i%10),62+125*(i/10))
		if site.y<25. or land.gradient(site).length()>.1:continue
		center=site
		break
	if center==Vector3.ZERO:
		push_error("No suitable obstacle test site")
		quit(1)
		return
	var q=land.tile(center)
	var rock=land.stone(8,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*2.5),center))
	land.stone_tiles[q]=[rock]
	land.stone_cells[q]={}
	var cell=land.stone_cell(center)
	for x in range(-1,2):
		for z in range(-1,2):land.stone_cells[q][cell+Vector2i(x,z)]=[rock]
	var errors=[]
	for side in [-1.,1.]:
		var trunk=center+Vector3.RIGHT*side*2.5+Vector3.BACK*.8
		land.forest[q]=[Vector4(trunk.x,trunk.y,trunk.z,1.)]
		land.trunks.erase(q)
		for scenario in ["patrol","rush","herd"]:
			var slot=24 if scenario=="herd" else 0
			for reverse in [false,true]:
				var axis=Vector3.BACK if reverse else Vector3.FORWARD
				var d=game.beast(slot)
				d.p=land.floor_at(center-axis*9.)
				d.a=PI if reverse else 0.
				d.goal=land.floor_at(center+axis*9.)
				d.partner=-1
				if scenario=="rush":
					d.mem=30.
					d.hunt.mode="rush"
				elif scenario=="patrol":
					d.detour={site=d.goal,next=60.,remaining=60.}
				game.pack=[d]
				var reference=PackedVector3Array([d.p])
				var deviation=0.
				var stalls=0
				var steps=0
				for i in (240 if scenario=="rush" else 1200):
					game.tick+=1
					game.elapsed+=1./60.
					var before=d.p
					if slot==0:game.raptors.behavior.move_raptor(d,1./60.)
					else:d.kind.herd.advance(game,d,1./60.,1.64)
					# The first movement target must already lead around the rock.
					if i==0:
						var leg=d.waypoint-before
						leg.y=0.
						var pad=.51 if slot==0 else .83
						if leg.length()<2. or rock.clearance(before,leg.normalized(),leg.length(),pad)<leg.length()-.01:
							errors.append(["blocked first leg",scenario,side,reverse])
						if absf(d.steering.x)<.08:errors.append(["late turn",scenario])
						var path=game.debug_panel.route(d)[3]
						if path.size()<2 or path[0]!=d.waypoint or path[-1].distance_to(d.goal)>.1:
							errors.append(["missing return",scenario])
							break
						reference.append_array(path)
					var closest=INF
					for k in range(1,reference.size()):
						var point=Geometry3D.get_closest_point_to_segment(d.p,reference[k-1],reference[k])
						closest=minf(closest,d.p.distance_to(point))
					deviation=maxf(deviation,closest)
					steps+=1
					if d.p.distance_to(before)<.003:stalls+=1
					var gap=Vector2(d.p.x-trunk.x,d.p.z-trunk.z).length()
					if gap<.57 or rock.push(d.p,.50 if slot==0 else .82)!=d.p:
						errors.append("penetration")
						break
					if d.p.distance_to(d.goal)<3.:break
				print(scenario," side ",side," reverse ",reverse," steps ",steps," deviation ",deviation," stalls ",stalls," remaining ",d.p.distance_to(d.goal))
				if d.p.distance_to(d.goal)>=3. or stalls>60 or deviation>1.:errors.append([scenario,side,reverse])
				game.pack=pack
		for running in [false,true]:
			var herd=[]
			for i in 4:
				var d=game.beast(24+i)
				var lane=Vector3.RIGHT*(i-1.5)*3.1
				d.p=land.floor_at(center+lane+Vector3.BACK*13.)
				d.goal=land.floor_at(center+lane+Vector3.FORWARD*13.)
				d.a=0.
				d.herd.flight=10. if running else 0.
				herd.append(d)
			game.pack=herd
			var nearest=INF
			for i in (360 if running else 1500):
				var moving=false
				for d in herd:
					if d.p.distance_to(d.goal)<3.:continue
					moving=true
					d.kind.herd.advance(game,d,1./60.,11.2 if running else 1.64)
					for other in herd:
						if other!=d:nearest=minf(nearest,d.p.distance_to(other.p))
				if not moving:break
			var gaps=herd.map(func(d):return d.p.distance_to(d.goal))
			print("Herd running ",running," gaps ",gaps," nearest ",nearest)
			if gaps.max()>=3. or nearest<1.65:errors.append(["herd",side,running])
			game.pack=pack
	print("Obstacle errors ",errors)
	quit(int(not errors.is_empty()))
