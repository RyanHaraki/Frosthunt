extends ColorRect

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color=Color("08090288")
	hide()

var settings=preload("res://scripts/ui/settings.gd").new()

func setup(game):
	add_child(settings)
	settings.setup(game,toggle_settings)
	settings.position=Vector2(445,216)

func toggle_settings():
	settings.visible=not settings.visible
	for button in get_children():
		if button is TextureButton:button.visible=not settings.visible

func open():
	if settings.visible:toggle_settings()
	get_parent().move_child(self,-1)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	show()
	# A host must keep simulating even before the first guest connects.
	get_tree().paused=multiplayer.multiplayer_peer is OfflineMultiplayerPeer

func resume():
	hide()
	get_tree().paused=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _input(event):
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if settings.visible:toggle_settings()
		else:resume()
