extends ColorRect

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color=Color("08090288")
	hide()

func open():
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
		resume()
