
var menu_tested=false
func _process(_dt):
	if menu_tested:return
	menu_tested=true
	var errors=[]
	commands.get_node("Multiplayer").pressed.emit()
	if not network_menu.visible or commands.visible:errors.append("multiplayer")
	network_menu.get_node("Join hunt").pressed.emit()
	if lan_only.button_pressed or not InvitePeer.valid_code("K7M4RX") or InvitePeer.valid_code("000000"):errors.append("invite defaults")
	ip.text="invalid"
	connect_button.pressed.emit()
	if playing or join_status.text.is_empty():errors.append("invite validation")
	back()
	if not network_menu.visible:errors.append("back from join")
	network_menu.get_node("Host hunt").pressed.emit()
	if hunt_mode!=1 or not reserves.visible:errors.append("host reserve")
	reserves.get_node("Frostpine Valley").pressed.emit()
	if not quarry.visible or quarry.mask!=3 or playing:errors.append("host animal list")
	quarry.rows.get_node("Utahraptor").button_pressed=false
	if quarry.mask!=2:errors.append("herbivore only")
	quarry.rows.get_node("Parasaurolophus").button_pressed=false
	quarry.launch.pressed.emit()
	if not quarry.launch.disabled or playing:errors.append("empty hunt")
	quarry.rows.get_node("Utahraptor").button_pressed=true
	if quarry.mask!=1 or quarry.launch.disabled:errors.append("raptor only")
	quarry.previous.pressed.emit()
	if not reserves.visible or hunt_mode!=1:errors.append("back from animals")
	back()
	if not network_menu.visible:errors.append("back from host")
	back()
	commands.get_node("Hunt solo").pressed.emit()
	if not reserves.visible or hunt_mode!=0:errors.append("solo reserve")
	if valley.RESERVES.keys()!=[0,4,5,6] or reserves.get_child_count()!=5:errors.append("reserve list")
	for place in ["Blackwater Basin","The Frozen Frontier","The Ashlands"]:
		reserves.get_node(place).pressed.emit()
		if place=="Blackwater Basin":
			if not quarry.visible or quarry.mask!=5 or quarry.rows.get_child_count()!=2:errors.append("Basin animal list")
			quarry.rows.get_node("Utahraptor").button_pressed=false
			if quarry.mask!=4 or quarry.launch.disabled:errors.append("Spinosaurus alone")
		elif not quarry.visible or quarry.mask!=1 or quarry.rows.get_child_count()!=1:errors.append(place+" animal list")
		if place!="The Ashlands":back()
	quarry.launch.pressed.emit()
	if not playing or valley.reserve!=valley.ASHLANDS:errors.append("launch Ashlands")
	var esc=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	get_viewport().push_input(esc,true)
	if not pause_menu.visible:errors.append("pause")
	get_viewport().push_input(esc,true)
	if get_tree().paused or pause_menu.visible:errors.append("escape resume")
	draw_gear(1,0)
	players[1].ammo=0
	players[1].reload=1.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if hud.visible or not hud.text.is_empty():errors.append("reload message")
	get_viewport().push_input(esc,true)
	pause_menu.get_node("Main menu").pressed.emit()
	if not closing or get_tree().paused:errors.append("exit")
	print("menu errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
