var checked_swim=false
func _process(_dt):
	if not playing or checked_swim:return
	checked_swim=true
	var errors=[]
	var u=players[1]
	# Cross the channel using the same swept collision as the host.
	for direction in [1.,-1.]:
		var x=-1. if direction>0. else 41.
		var p=valley.walk(Vector3(x,20.,190.),true)
		var floating=0
		for i in 420:
			p=move_hunter(1,p,p+Vector3.RIGHT*.1*direction,{})
			if valley.hunter_swimming(p):
				floating+=1
				if absf(water_level(p)-p.y-valley.SWIM_DRAFT)>.002:errors.append(["draft",p])
		print("swim crossing ",p," floating steps ",floating)
		if floating<25 or valley.hunter_swimming(p) or absf(p.x-x-42.*direction)>.2:
			errors.append(["crossing",p,direction])
	for z in [-380.,80.,300.]:
		var deck=valley.walk(Vector3(0.,20.47,z),true)
		if valley.hunter_swimming(deck) or water_steps(deck):errors.append(["wet deck",deck])
	var water=valley.walk(Vector3(20.,20.,190.),true)
	if not valley.hunter_swimming(water) or valley.can_land(water):errors.append(["arrival",water])
	draw_gear(1,0)
	raised=1.
	u.reload=2.
	u.cd=0.
	u.p=water
	pos=water
	crouched=true
	for frame in 20:await get_tree().physics_frame
	if u.reload>0. or gun.visible or u.low or cam.position.y<20.18:errors.append(["stow",u.reload,gun.visible,u.low,cam.position])
	var rounds=u.ammo
	fire(1,Vector3.FORWARD,false)
	if rounds!=u.ammo:errors.append("underwater shot")
	var button=InputEventKey.new()
	button.keycode=KEY_SPACE
	button.pressed=true
	hunt_input(button)
	if u.has("rise"):errors.append("jump")
	# The map leaves keyboard movement active even with headless mouse input.
	button.keycode=KEY_M
	_input(button)
	if not overlay.opened:errors.append("map")
	yaw=0.
	button.keycode=KEY_D
	Input.parse_input_event(button)
	foot_spray.ripple(Vector3(20,20,190),1.5)
	for frame in 120:await get_tree().physics_frame
	if foot_spray.ripples[0].visible:errors.append("wake did not clear")
	if absf(pos.x-water.x-2.*SWIM_SPEED)>.1 or breath>.9 or u.noise!=SWIM_NOISE:
		errors.append(["stroke",pos,breath,u.noise])
	var start=pos
	breath=0.
	for frame in 60:await get_tree().physics_frame
	if pos.x-start.x<1.2 or pos.x-start.x>1.5:errors.append(["exhausted",pos])
	button=button.duplicate()
	button.pressed=false
	Input.parse_input_event(button)
	for frame in 30:await get_tree().physics_frame
	if breath<=.03 or u.noise>0.:errors.append(["rest",breath,u.noise])
	var cancel=InputEventAction.new()
	cancel.action="ui_cancel"
	cancel.pressed=true
	_input(cancel)
	if overlay.opened:errors.append("close map")
	_input(cancel)
	if not pause_menu.visible:errors.append("pause")
	pause_menu._input(cancel)
	if pause_menu.visible or get_tree().paused:errors.append("resume")
	var actor=HUNTER.new()
	add_child(actor)
	actor.setup(0)
	actor.position=pos
	for i in 30:
		actor.position.x+=.04
		actor.step_pose(1./60.,u,weapons[0],valley)
	if actor.paddle<.99 or actor.gun_pose>.01:errors.append("remote swimmer")
	actor.queue_free()
	pos=valley.walk(Vector3(0.,20.47,80.),true)
	u.p=pos
	for frame in 60:await get_tree().physics_frame
	if not gun.visible or raised<.99:errors.append("redraw")
	print("hunter swim errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
