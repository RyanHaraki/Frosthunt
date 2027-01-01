extends Control
# Solo practice shares the projectile, anatomy, bleed and ragdoll simulation.
const LINE=Vector3(600.,46.,25.)
const DISTANCES=[5,10,15,25,35,50,75,100,125,150]
const GOLD=Color("f2bd66")
const CREAM=Color("fff0cd")
const MUTE=Color("c2cbb8")
var game
var lane=2
var facing=2
var hunter=null
var actor=null
var groups={}
var shots=0
var hits=0
var last=0
var cause=""

func setup(host):
	game=host
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	var land=game.valley
	# This site is outside the menu's streamed tiles. Flatten the corridor
	# on this scene's height grid and blend the forest edges into the hills.
	var box=Rect2(LINE.x-9.,LINE.z-161.,18.,173.)
	land.range_lane=box
	land.e.fog_depth_begin=140.
	game.epoch=game.players[1].life

	for x in range(640,694):
		for z in range(462,536):
			var point=Vector2(x-512,z-512)*land.CELL
			var gap=(point-point.clamp(box.position,box.end)).length()
			var i=z*1025+x
			land.heights[i]=lerpf(LINE.y,land.heights[i],smoothstep(5.,33.,gap))
	# Rebuild only cache entries near the lane before any of its tiles load.
	for x in range(4,6):
		for z in range(-2,1):
			var q=Vector2i(x,z)
			land.trunks.erase(q)
			land.forest.erase(q)
			land.undergrowth.erase(q)
			land.formations.erase(q)
			land.stone_tiles.erase(q)
	land.upload_relief()
	game.trails.multimesh.mesh.material.set_shader_parameter("relief",land.relief)
	land.update_view(LINE)
	game.trails.owners=PackedInt32Array(range(game.pack.size()))
	for d in game.pack:
		d.dead=INF
		d.hp=0.
	for metres in DISTANCES:
		for side in [-1,1]:marker(metres,side)
	spawn()

func block(at,dimensions,color):
	var mesh=BoxMesh.new()
	mesh.size=dimensions
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color
	mesh.material=mat
	var node=MeshInstance3D.new()
	node.mesh=mesh
	node.position=at
	game.add_child(node)

func marker(metres,side):
	var p=LINE+Vector3(5.3*side,0.,-metres)
	block(p+Vector3.UP*.53,Vector3(.11,1.06,.11),Color("69472c"))
	block(p+Vector3.UP,Vector3(1.16,.54,.09),Color("34372c"))
	block(p+Vector3.UP*1.27,Vector3(1.16,.055,.1),GOLD)
	var sign=Label3D.new()
	sign.text="%d m"%metres
	sign.position=p+Vector3(0,1.,.05)
	sign.pixel_size=.006
	sign.font_size=49
	sign.modulate=CREAM
	game.add_child(sign)

func target():
	return hunter if hunter else game.pack[0]

func advance(dt):
	if hunter:
		game.bleed_hunter(hunter,dt)
		actor.step_pose(dt,hunter,game.weapons[0],game.valley,Callable(),game.plasma_fx)
	elif game.pack[0].hp>0.:
		game.bleed(game.pack[0],dt)

func spawn():
	game.hold_charge(false)
	var u=game.players[1]
	for state in u.get("actions",{}).values():state.cancel()
	game.projectiles.clear()
	game.reports.clear()
	game.plasma_fx.clear_range()
	game.models[0].get_node("Cinder").set_hits([])
	if actor:actor.set_hits([])
	for body in game.remains:
		body.model.queue_free()
		body.rag.queue_free()
	game.remains.clear()
	game.nearest=null
	game.trails.history.clear()
	game.trails.pending.clear()
	game.trails.first=0
	game.trails.next_update=0.
	game.overlay.timeout=0.
	game.reset_jump(u)
	game.pos=LINE
	u.p=LINE
	game.yaw=0.
	var point=LINE+Vector3.FORWARD*DISTANCES[lane]
	game.pitch=-atan((.37 if actor else .18)/DISTANCES[lane])
	if actor:
		# Disable the raptor's hit proxy as well as its visible mesh.
		game.pack[0].hp=0.
		game.pack[0].dead=INF
		game.models[0].hide()
		hunter={outfit=actor.skin_id,p=point,a=facing*PI/4.,hp=100.,gear=0,low=false,reload=0.,
			mobility=1.,wounds=[],drip=.16,since_drop=1.,last_drop=Vector3.INF,drop_gap=0.}
		actor.position=point
		actor.rotation.y=hunter.a
		actor.previous=point
		actor.step_pose(0.,hunter,game.weapons[0],game.valley)
	else:
		var d=game.beast(0)
		d.p=point
		d.a=facing*PI/4.
		d.home=d.p
		game.pack[0]=d
		game.models[0].show()
	game.animate(0.)
	groups.clear()
	shots=0
	hits=0
	last=0
	cause=""

func handle(event):
	if not event is InputEventKey or not event.pressed or event.echo:return false
	match event.keycode:
		KEY_Q:game.leave()
		KEY_LEFT,KEY_RIGHT:
			lane=posmod(lane+(1 if event.keycode==KEY_RIGHT else -1),DISTANCES.size())
			spawn()
		KEY_UP,KEY_DOWN:
			facing=posmod(facing+(1 if event.keycode==KEY_UP else -1),8)
			if target().hp<=0.:spawn()
			elif hunter:
				hunter.a=facing*PI/4.
				actor.rotation.y=hunter.a
			else:
				game.pack[0].a=facing*PI/4.
				game.animate(0.)
		KEY_H:
			if hunter:
				actor.queue_free()
				actor=null
				hunter=null
				facing=2
			else:
				actor=game.HUNTER.new()
				game.add_child(actor)
				actor.setup(1)
				facing=4
			spawn()
		KEY_G:spawn()
		KEY_E:
			var wounds=target().wounds
			if not wounds.is_empty():
				Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
				var report={wounds=wounds,cause=cause if cause else "Target alive"}
				if hunter:report.outfit=hunter.outfit
				game.exam.open(report)
		_:return false
	return true

func fired(id,profile):
	if target().hp<=0.:return
	shots+=1
	last=id
	groups[id]={count=profile.projectiles,strikes=0,pending=profile.projectiles,damage=0,organs=[],parts=[],weapon=profile.title}

func resolved(id,wound=null):
	if not groups.has(id):return
	var group=groups[id]
	group.pending-=1
	if wound==null:return
	if group.strikes==0:hits+=1
	group.strikes+=1
	group.damage+=wound.damage
	if wound.has("burn_radius"):group.burn_radius=wound.burn_radius
	for organ in wound.organs:
		if not group.organs.has(organ):group.organs.append(organ)
	for part in wound.parts:
		if not group.parts.has(part):group.parts.append(part)

func text_at(x,y,s,pt=14,color=CREAM):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,1228-x,pt,color)

func _draw():
	if game.exam.visible or game.debug_panel.opened:return
	var d=target()
	var at=Vector2(956,26)
	var frame=Rect2(at,Vector2(298,254))
	draw_rect(frame,Color("121a17ed"))
	draw_rect(frame,Color("a68754"),false,1.5)
	var x=974
	text_at(x,53,"SHOOTING RANGE",15,GOLD)
	text_at(1163,54,"%d m"%DISTANCES[lane],18)
	var hp=maxf(0.,d.hp)
	text_at(x,83,("HP   %.1f / 100"%hp) if hp>0 else cause.to_upper(),17)
	text_at(1139,82,"%d / %d hits"%[hits,shots],13,MUTE)
	draw_rect(Rect2(x,94,262,5),Color("423a2d"))
	draw_rect(Rect2(x,94,262*hp/100.,5),Color("94c185") if hp>30 else Color("e37550"))
	var loss=0.
	for w in d.wounds:loss+=w.lost
	if groups.has(last):
		var g=groups[last]
		var result="In flight" if g.pending else ("Miss" if g.strikes==0 else "%d HP"%g.damage)
		text_at(x,124,g.weapon,15)
		text_at(1149,124,result,15,GOLD)
		var regions=", ".join(g.organs if g.organs else g.parts)
		text_at(x,147,regions if regions else "—",13,MUTE)
		if g.has("burn_radius"):text_at(x,170,"Burn radius   %.0f cm"%(100*g.burn_radius),13)
		else:text_at(x,170,"Blood loss   %.1f HP"%loss,13)
		if g.count>1:text_at(1137,170,"%d/%d pellets"%[g.strikes,g.count],13,GOLD)
	else:
		text_at(x,128,"Ready",16)
		text_at(x,155,"Aim for the torso",14,MUTE)
	draw_line(Vector2(x,184),Vector2(1236,184),Color("706045"))
	text_at(x,207,"← →   Distance      ↑ ↓   Rotate",14)
	text_at(x,232,"G   Fresh target",14)
	text_at(1112,232,"H   "+("Raptor" if hunter else "Hunter"),14,GOLD)
	text_at(x,257,"E   Inspect hits",14,GOLD if d.wounds else MUTE)
	text_at(1112,257,"1–7   Gear",13,MUTE)
