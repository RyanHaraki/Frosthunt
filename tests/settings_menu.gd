extends SceneTree
# Exercise the actual buttons and saved file without changing the player's configuration.
const Settings=preload("res://scripts/mic_settings.gd")
class Inputs:
	var input_device="Default"
	var names=PackedStringArray(["Laptop","USB headset"])
	func get_input_device_list():return names

func _initialize():
	create_timer(20).timeout.connect(func():quit(1))
	run.call_deferred()

func click(button):
	await process_frame
	await process_frame
	assert(button.is_visible_in_tree())
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=button.get_global_rect().get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)

func escape():
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=KEY_ESCAPE
		event.pressed=down
		root.push_input(event,true)

func run():
	var path="user://menu-test-%d.cfg" % OS.get_process_id()
	var audio=Inputs.new()
	var game=load("res://hunt.tscn").instantiate()
	game.mic_settings=Settings.new(path,audio)
	root.add_child(game)
	current_scene=game
	await click(game.commands.get_node("Settings"))
	var panel=game.settings_panel
	assert(panel.visible and panel.rows.get_child_count()==3)
	await click(panel.rows.get_child(2))
	assert(game.mic_settings.preferred=="USB headset")
	assert(panel.rows.get_child(2).button_pressed)
	await click(panel.get_node("Back"))
	assert(game.commands.visible)
	game.start(0,0)
	await physics_frame
	escape()
	await click(game.pause_menu.get_node("Settings"))
	panel=game.pause_menu.settings
	assert(paused and panel.visible and panel.rows.get_child(2).button_pressed)
	audio.names.remove_at(1)
	panel.refresh()
	assert(panel.rows.get_child(0).button_pressed and game.mic_settings.preferred=="USB headset")
	await click(panel.rows.get_child(1))
	escape()
	assert(paused and not panel.visible and game.pause_menu.visible)
	escape()
	assert(not paused and not game.pause_menu.visible)
	var saved=Settings.new(path,audio)
	saved.load_settings()
	assert(saved.preferred=="Laptop")
	var voice=game.get_node("Voice")
	assert(voice._mic==null)
	voice._setup_input()
	voice._mic.stream=AudioStreamGenerator.new()
	voice.talk(true)
	assert(audio.input_device=="Laptop")
	voice.talk(false)
	await create_timer(.15).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Microphone menu passed. Main menu, pause, unplug, Escape, saved choice and voice activation.")
	quit()
