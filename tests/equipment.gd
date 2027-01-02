var checked=false
func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var u=players[1]
	var keypress=InputEventKey.new()
	keypress.keycode=KEY_7
	keypress.pressed=true
	hunt_input(keypress)
	if gear!=2:errors.append("binoculars")
	var mouse=InputEventMouseButton.new()
	mouse.pressed=true
	mouse.button_index=MOUSE_BUTTON_WHEEL_DOWN
	zoom=5
	hunt_input(mouse)
	if zoom!=4 or preview!=-1 or overlay.inventory_until>elapsed:errors.append("wheel zoom")
	for i in 3:hunt_input(mouse)
	if zoom!=3 or preview!=-1:errors.append("minimum zoom")
	mouse.button_index=MOUSE_BUTTON_WHEEL_UP
	for i in 7:hunt_input(mouse)
	if zoom!=8 or preview!=-1:errors.append("maximum zoom")
	mouse.button_index=MOUSE_BUTTON_WHEEL_DOWN
	mouse.button_mask=MOUSE_BUTTON_MASK_RIGHT
	hunt_input(mouse)
	if zoom!=7 or preview!=-1:errors.append("right button zoom")
	keypress.keycode=KEY_B
	hunt_input(keypress)
	if gear!=0:errors.append("stow binoculars")
	mouse.button_mask=0
	mouse.button_index=MOUSE_BUTTON_WHEEL_UP
	hunt_input(mouse)
	if preview!=8:errors.append("radio last")
	mouse.button_index=MOUSE_BUTTON_LEFT
	hunt_input(mouse)
	if not radio_held or radio_on:errors.append("wheel select without switching on")
	hunt_input(mouse)
	if not radio_on or not consumed_click:errors.append("power on")
	handset.advance(.12,elapsed,0.,0.,radio_held,radio_on)
	if not is_equal_approx(handset.power,.5):errors.append("LCD opening")
	handset.advance(.14,elapsed,0.,0.,radio_held,radio_on)
	keypress.keycode=KEY_Z
	hunt_input(keypress)
	if radio_held or not radio_on:errors.append("stow powered radio")
	handset.advance(.3,elapsed,0.,0.,radio_held,radio_on)
	if handset.power!=1. or handset.lift!=0.:errors.append("LCD reset on stow")
	keypress.keycode=KEY_1
	hunt_input(keypress)
	if not radio_on or gear!=1:errors.append("radio with weapon")
	keypress.keycode=KEY_Z
	hunt_input(keypress)
	if not radio_held or gear!=0:errors.append("shortcut")
	elapsed+=.3
	hunt_input(mouse)
	if radio_on or not projectiles.is_empty():errors.append("power off")
	handset.advance(.075,elapsed,0.,0.,radio_held,radio_on)
	if not is_equal_approx(handset.power,.5):errors.append("LCD closing")
	handset.advance(.1,elapsed,0.,0.,radio_held,radio_on)
	if handset.power!=0.:errors.append("LCD off")
	keypress.keycode=KEY_9
	hunt_input(keypress)
	if radio_held:errors.append("number stow")
	mouse.button_index=MOUSE_BUTTON_WHEEL_UP
	hunt_input(mouse)
	hunt_input(mouse)
	if preview!=7:errors.append("caller before radio")
	hunt_input(mouse)
	if preview!=6:errors.append("binoculars before caller")
	mouse.button_index=MOUSE_BUTTON_WHEEL_DOWN
	hunt_input(mouse)
	mouse.button_index=MOUSE_BUTTON_LEFT
	hunt_input(mouse)
	if not caller_open or selected_item()!=7 or u.has("last_call"):errors.append("equip caller without calling")
	mouse.pressed=false
	_input(mouse)
	keypress.keycode=KEY_7
	hunt_input(keypress)
	if caller_open or gear!=2:errors.append("switch to binoculars")
	hunt_input(keypress)
	mouse.button_index=MOUSE_BUTTON_WHEEL_DOWN
	mouse.pressed=true
	hunt_input(mouse)
	if gear!=0 or preview!=0:errors.append("preview wrap")
	for i in 4:hunt_input(mouse)
	mouse.button_index=MOUSE_BUTTON_LEFT
	hunt_input(mouse)
	if not consumed_click or slot!=4 or gear!=1 or not projectiles.is_empty():errors.append("equip")
	raised=1.
	u.cd=0. # Start with the Tommy Gun fully drawn.
	mouse.pressed=false
	_input(mouse)
	mouse.pressed=true
	mouse.button_index=MOUSE_BUTTON_WHEEL_UP
	mouse.button_mask=MOUSE_BUTTON_MASK_RIGHT
	hunt_input(mouse)
	if preview!=-1:errors.append("wheel while raising sights")
	mouse.button_mask=0
	aim=1.
	hunt_input(mouse)
	if preview!=-1:errors.append("wheel while aiming")
	aim=0.
	hunt_input(mouse)
	if preview!=3:errors.append("wheel after aim")
	mouse.button_index=MOUSE_BUTTON_RIGHT
	hunt_input(mouse)
	if preview!=-1 or overlay.inventory_until>elapsed or not consumed_aim or selected_item()!=4:
		errors.append("cancel preview")
	var rounds=u.ammo
	mouse.button_index=MOUSE_BUTTON_LEFT
	hunt_input(mouse)
	if u.ammo!=rounds-weapon.ammo_cost or slot!=4:errors.append("immediate shot after cancel")
	mouse.button_index=MOUSE_BUTTON_RIGHT
	mouse.pressed=false
	hunt_input(mouse)
	mouse.pressed=true
	hunt_input(mouse)
	if consumed_aim:errors.append("normal aim blocked")
	cycle_item(1)
	elapsed+=2.1
	if selected_item()!=4:errors.append("preview expiry")
	keypress.keycode=KEY_1
	hunt_input(keypress)
	if selected_item()!=0:errors.append("direct key")
	if not scanner.pulse(self):errors.append("scan")
	record_scan(1,u.life,0)
	elapsed+=9.99
	scanner.dismiss()
	if scanner.pulse(self):errors.append("early local scan")
	var ready=u.scan_ready
	record_scan(1,u.life,0)
	if ready!=u.scan_ready:errors.append("early host scan")
	elapsed+=.02
	if not scanner.pulse(self):errors.append("second scan")
	record_scan(1,u.life,0)
	if ready==u.scan_ready:errors.append("host second scan")
	var start=u.p
	var life=u.life
	toggle_map(true)
	map_click(overlay.MAP.get_center())
	if u.has("journey"):errors.append("unconfirmed travel")
	map_click(overlay.MAP.get_center()+Vector2(45,30))
	map_click(overlay.CONFIRM.get_center())
	var choice=overlay.destination
	queue_travel(1,Vector2.ZERO)
	elapsed+=2.99
	update_travel(u)
	if u.life!=life or u.p!=start or u.journey.destination!=choice:errors.append("early travel")
	elapsed+=.02
	update_travel(u)
	if u.life!=life+1 or u.has("journey"):errors.append("travel")
	queue_travel(1,Vector2.ZERO)
	u.hp=0
	elapsed+=4.
	update_travel(u)
	if u.has("journey") or u.life!=life+1:errors.append("dead travel")
	print("equipment errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
