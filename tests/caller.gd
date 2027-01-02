var caller_checked=false

func check_screen(errors,frames):
	var in_progress=false
	var expected=preload("res://audio/lcd_pixels_on.wav") if caller_open else preload("res://audio/lcd_pixels_off.wav")
	var target=1. if caller_open else 0.
	for frame in frames:
		var before=absf(device.power-target)
		device.advance(1./60.,elapsed+frame/60.,0.,0.,caller_open)
		if device.power<0. or device.power>1. or absf(device.power-target)>before:
			errors.append("screen power progression")
			return
		if device.power>0. and device.power<1.:
			in_progress=true
			if device.cue.stream!=expected:
				errors.append("wrong pixel dissolve cue")
				return
	if not in_progress or device.power!=target:errors.append("screen transition incomplete")

func _process(_dt):
	if caller_checked or not playing:return
	caller_checked=true
	var errors=[]
	raptors.caller.rng.seed=73
	var u=players[1]
	var r=pack[0]
	r.p=u.p+Vector3.RIGHT*45.
	r.look=0.
	use_caller(1,u.life+1)
	if not r.get("calls_heard",[]).is_empty():errors.append("stale life")
	draw_gear(1,0)
	var ammo=u.ammo
	var toggle=InputEventKey.new()
	toggle.keycode=KEY_V
	toggle.pressed=true
	hunt_input(toggle)
	if caller_open or gear!=1:errors.append("voice key changed gear")
	toggle.keycode=KEY_8
	hunt_input(toggle)
	if not caller_open or gear!=0 or u.gear!=0:errors.append("raise caller")
	check_screen(errors,33)
	var raised_y=device.position.y
	var click=InputEventMouseButton.new()
	click.pressed=true
	click.button_index=MOUSE_BUTTON_WHEEL_UP
	_input(click)
	if device.direction!=-1 or device.selected!=0 or preview!=-1:errors.append("selector")
	click.button_index=MOUSE_BUTTON_LEFT
	_input(click)
	var first_take=u.last_call
	_input(click)
	if u.last_call==first_take:errors.append("repeated take")
	if not caller_open or r.get("calls_heard",[]).size()!=2 or not consumed_click:errors.append("call input")
	hunt_input(toggle)
	if caller_open or gear!=1 or u.ammo!=ammo or not projectiles.is_empty():errors.append("restore weapon")
	check_screen(errors,30)
	if device.lift!=0.:errors.append("finish stowing")
	hunt_input(toggle)
	check_screen(errors,33)
	hunt_input(toggle)
	device.advance(.10,elapsed,0.,0.,caller_open)
	var midway=device.lift
	if midway<=0. or midway>=1. or device.position.y>=raised_y:errors.append("lower caller gradually")
	hunt_input(toggle)
	if device.lift!=midway:errors.append("re-equip snapped")
	device.advance(.02,elapsed,0.,0.,caller_open)
	if device.lift<=midway or device.lift>=1.:errors.append("reverse caller motion")
	hunt_input(toggle)
	device.advance(.5,elapsed,0.,0.,caller_open)
	if device.lift!=0. or device.power!=0.:errors.append("finish interrupted stow")
	var start=valley.walk(Vector3(-940,0,-385))
	var source=start+Vector3.RIGHT*94.
	var replied=0
	var walked=0
	var ran=0
	for i in 40:
		var d=beast(0)
		d.p=start
		raptors.caller.hear(d,start+Vector3.RIGHT*(raptors.caller.RANGE+1.),elapsed,valley)
		if d.has("calls_heard"):errors.append("range")
		raptors.caller.hear(d,source,elapsed,valley)
		if d.has("called_at") or d.has("detour"):errors.append("instant reply")
		elapsed+=5.
		raptors.caller.update(self,d)
		if d.has("detour"):
			walked+=1
			var site=d.detour.site
			if site.distance_to(source)<18. or site.distance_to(source)>=94. or absf(site.z-source.z)<5.:errors.append("direction")
			raptors.behavior.move_raptor(d,.016)
			if d.speed>1.4 or not d.has("detour"):errors.append("walk")
		elif d.has("called_at"):replied+=1
		if d.mem>0 or d.prey or d.hunt.mode!="roam" or not d.traces.is_empty():errors.append("alert")
		raptors.caller.hear(d,source,elapsed,valley)
		if d.hunt.mode=="escape":errors.append("early flight")
		raptors.caller.hear(d,source,elapsed+3.,valley)
		if d.hunt.mode=="escape":
			ran+=1
			if d.has("reply") or d.has("detour") or d.hunt.escape.x>=0:errors.append("flight")
		d.hunt.mode="rush"
		d.prey=1
		raptors.caller.update(self,d)
		raptors.caller.hear(d,source,elapsed+6.,valley)
		if d.has("reply") or d.has("detour") or d.hunt.mode!="rush":errors.append("threat priority")
	if not walked or not replied or not ran or ran==40:errors.append("variety")
	print("caller walk ",walked," reply only ",replied," flee ",ran," errors ",errors)
	# Let the audio server release the final power-down cue before teardown.
	await get_tree().create_timer(.25).timeout
	get_tree().quit(0 if errors.is_empty() else 1)
