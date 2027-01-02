extends RefCounted

const DEFAULT := "Default"
var preferred := DEFAULT
var _path: String
var _audio: Object

func _init(path: String = "user://settings.cfg", audio: Object = AudioServer) -> void:
	_path = path
	_audio = audio

func load_settings() -> void:
	preferred = DEFAULT
	var settings := ConfigFile.new()
	if settings.load(_path) == OK:
		var saved = settings.get_value("audio", "microphone", DEFAULT)
		if saved is String and not saved.is_empty():
			preferred = saved

func devices() -> PackedStringArray:
	var names := PackedStringArray([DEFAULT])
	for device in _audio.get_input_device_list():
		if not device.is_empty() and not names.has(device):
			names.append(device)
	return names

func select_device(device: String) -> bool:
	if not devices().has(device):
		return false
	# Preserve other settings if the menu changes them during this session.
	var settings := ConfigFile.new()
	var err := settings.load(_path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		return false
	settings.set_value("audio", "microphone", device)
	if settings.save(_path) != OK:
		return false
	preferred = device
	return true

# CoreAudio can assign a new numeric device ID when a headset reconnects.
func base_name(device: String) -> String:
	var start := device.rfind(" (")
	if start > 0 and device.ends_with(")") and device.substr(start+2,device.length()-start-3).is_valid_int():
		return device.left(start)
	return device

func resolve(available: PackedStringArray) -> String:
	if available.has(preferred):
		return preferred
	if OS.has_feature("macos"):
		var name := base_name(preferred)
		var match_name := ""
		for candidate in available:
			if candidate != DEFAULT and base_name(candidate) == name:
				if not match_name.is_empty():
					return DEFAULT
				match_name = candidate
		if not match_name.is_empty():
			return match_name
	return DEFAULT

func apply() -> void:
	# Recheck on each push to talk. A disconnected headset can return later.
	var device := resolve(devices())
	if _audio.input_device != device:
		_audio.input_device = device
