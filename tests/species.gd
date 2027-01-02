extends SceneTree
# Exercise the same catalog, lookups, caller and ballistics as a real hunt.
var game
var errors=[]
func _initialize():
	run.call_deferred()
func check(condition,reason):
	if not condition:
		push_error(reason)
		errors.append(reason)
func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(8317)
	var mask=2 if "herd_only" in OS.get_cmdline_user_args() else 3
	var photos="photos" in OS.get_cmdline_user_args()
	game.start(0,4,2)
	game.start(0,0,0)
	check(not game.playing,"accepted unavailable or empty selection")
	game.start(0,0,mask)
	var total=12 if mask==2 else 36
	check(game.pack.size()==total and game.models.size()==total,"population")
	check(game.survey.points.size()==total and game.trails.owners.size()==total,"survey")
	var slot=total-12
	var d=game.pack[slot]
	var r=game.models[slot]
	check(d.kind.key==&"parasaurolophus" and d.partner==-1,"wrong animal")
	check(game.pack.all(func(a):return a.kind==game.slots[a.id]),"slot mismatch")
	# Every new life gets a private planner, regardless of species.
	var planners={}
	for member in game.pack:
		check(member.has("navigation") and not planners.has(member.navigation),"missing or shared planner")
		planners[member.navigation]=true
	for kind in game.roster:
		var probe=game.beast(kind.first)
		var nav=probe.navigation
		var goal=probe.p+Vector3.FORWARD*20.
		nav.monitor(probe,goal,.1)
		probe.path_plan={goal=goal}
		for i in 32:nav.monitor(probe,goal,.1)
		check(nav.recovery>0. and not probe.has("path_plan"),"stalled route retained")
		nav.monitor(probe,probe.p+Vector3.RIGHT*20.,.1)
		check(nav.recovery==0. and nav.stalled==0.,"new goal inherited stall")
		nav.blocked=.4
		check(nav.monitor(probe,nav.last_goal,.1),"missed blocked movement")
	var u=game.players[1]
	var forward=Vector3.FORWARD.rotated(Vector3.UP,d.a)
	var right=forward.cross(Vector3.UP)
	var view=game.valley.floor_at(d.p+right*12.)
	game.pos=view
	u.p=view
	game.yaw=d.a+PI*.5
	game.pitch=0.
	game.set_physics_process(false)
	game._physics_process(1./60.)
	game.cam.position=view+Vector3.UP*1.67
	game.cam.look_at(d.p+Vector3.UP*1.65)
	game.cam.fov=74.
	game.valley.update_view(view)
	for a in game.pack.slice(slot,slot+4):
		a.activity=2 if a.id==slot else 1
		game.animate(.8)
	if photos:
		for j in 4:
			var animal=game.pack[slot+j]
			var f=Vector3.FORWARD.rotated(Vector3.UP,animal.a)
			game.cam.position=game.valley.floor_at(animal.p+f.cross(Vector3.UP)*11.)+Vector3.UP*1.67
			game.cam.look_at(animal.p+Vector3.UP*1.6)
			await capture("herd"+str(j))
		game.cam.position=view+Vector3.UP*1.67
		game.cam.look_at(d.p+Vector3.UP*1.65)
	if mask==3:game.device.cycle(1)
	check(game.device.plates[game.device.selected]==d.kind.caller_plate,"caller display")
	game.use_caller(1,u.life,game.device.selected)
	check(d.herd.has("reply"),"herd caller response")
	check(not game.pack[0].has("calls_heard"),"wrong species heard caller")
	var target=r.global_transform*(r.get_bone_pose(3)*d.kind.organs[0][2])
	var source=target+right*1.2
	var trace=d.kind.trace(r,source,-right,2.)
	check(not trace.is_empty(),"missed skull")
	game.projectiles.append({owner=1,profile=game.weapons[0],charged=false,volley=5,pellet=0,p=source,v=-right*800.,left=100.,limit=100.})
	game.ballistics(.003)
	check(u.score==1 and d.hp<=0. and game.remains.size()==1,"brain shot or scoring")
	check(game.trails.owners[slot]==slot+total,"track retirement")
	check(game.pack[slot+1].herd.flight>0.,"herd missed lethal shot")
	if not game.remains.is_empty():
		var body=game.remains[0]
		game.pos=d.p
		check(body.rag.bodies.size()==23,"missing ragdoll")
		var start=d.kind.center(body.model)
		for i in 310:
			await physics_frame
			game.update_bodies(1./60.)
		check(body.rag.bodies.is_empty() and d.kind.center(body.model).y<start.y-.45,"ragdoll settlement")
		check(game.nearest==body and not body.has("collapse"),"corpse or fall")
		if photos:await capture("fallen")
		game.exam.open(body)
		check(game.exam.kind==d.kind and game.exam.visible,"inspection species")
		if photos:await capture("inspection")
		game.exam.ghost=false
		game.exam.rebuild()
		if photos:await capture("wound")
		game.close_exam()
		var pose=d.kind.capture(body.model)
		var copy=d.kind.model(game,0,false)
		d.kind.restore(copy,pose)
		check(copy.head.transform.is_equal_approx(body.model.head.transform),"rest pose")
		copy.queue_free()
		d.kind.move_body(game,body,[["Skull",body.model.HEAD,Vector3.RIGHT*20.]])
		check(body.rag.bodies.size()==23,"wake")
		body.ttl=0.
		game.pos=view
		game.update_bodies(.1)
		check(game.remains.is_empty(),"body cleanup")
	print("Species checks ",mask," errors ",errors)
	quit(int(not errors.is_empty()))
func capture(label):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/frost-"+label+".png")
