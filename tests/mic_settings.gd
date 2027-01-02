extends SceneTree

const Settings = preload("res://scripts/mic_settings.gd")
const HEADSET := "Headset / USB (2)"

class Inputs:
	var names := PackedStringArray(["Default", "Laptop", HEADSET, "Laptop", ""])
	var input_device := "Default"
	func get_input_device_list() -> PackedStringArray:
		return names

func _initialize():
	create_timer(5).timeout.connect(func():quit(1))
	var path := "user://mic-test-%d.cfg" % OS.get_process_id()
	var audio := Inputs.new()
	var settings := Settings.new(path, audio)
	settings.load_settings()
	assert(settings.preferred == "Default")
	assert(settings.devices() == PackedStringArray(["Default", "Laptop", HEADSET]))
	assert(settings.select_device(HEADSET))
	assert(audio.input_device == "Default")
	var fresh := Settings.new(path, audio)
	fresh.load_settings()
	assert(fresh.preferred == HEADSET)
	fresh.apply()
	assert(audio.input_device == HEADSET)
	audio.names = PackedStringArray(["Laptop"])
	fresh.apply()
	assert(audio.input_device == "Default" and fresh.preferred == HEADSET)
	assert(not fresh.select_device("Missing"))
	if OS.has_feature("macos"):
		assert(fresh.resolve(PackedStringArray(["Headset / USB (5)"]))=="Headset / USB (5)")
		assert(fresh.resolve(PackedStringArray(["Headset / USB (5)","Headset / USB (6)"]))=="Default")
	audio.names.append(HEADSET)
	fresh.apply()
	assert(audio.input_device == HEADSET)
	var config := ConfigFile.new()
	config.set_value("display", "test", true)
	assert(config.save(path) == OK)
	assert(fresh.select_device("Default"))
	fresh.apply()
	assert(audio.input_device == "Default")
	assert(config.load(path) == OK and config.get_value("display", "test"))
	settings.load_settings()
	assert(settings.preferred == "Default")
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK)
	assert(Settings.new().devices()[0] == "Default")
	print("Microphone settings passed. Saved selection, reconnect, fallback, reset and device enumeration.")
	quit()
