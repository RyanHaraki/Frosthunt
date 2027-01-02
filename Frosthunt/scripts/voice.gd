extends Node

signal packet(data: PackedByteArray)

const RANGE_METERS := 40.0
const RATE := 16000
const FRAME_MS := 40
const PACKET_SIZE := RATE * FRAME_MS / 1000 # One μ-law byte per mono sample.
const RADIO_IDLE_MS := 220
const GATE := 0.0028

var mic_settings
var transmitting := false
var unavailable := false
var _mic: AudioStreamPlayer
var _capture: AudioEffectCapture
var _speakers := {}
var _voice_bus: StringName
var _radio_bus: StringName
var _radio_levels := PackedVector2Array()
var _static := RandomNumberGenerator.new()
var _held := false
var _last_input := 0
var _tail := 0
var _levels := PackedVector2Array()

func _ready() -> void:
	# Expand the 256 possible μ-law values once for all listeners.
	for code in 256:
		var sample := signi(code - 128) * (pow(256.0, absf(code - 128) / 127.0) - 1.0) / 255.0
		_levels.append(Vector2.ONE * clampf(sample, -1.0, 1.0))
		# A small radio amplifier compresses the loudest syllables.
		_radio_levels.append(Vector2.ONE * (0.38 * tanh(sample * 3.4)))

func _setup_input() -> void:
	# Capture before the mute, so the player never hears their own microphone.
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, "Microphone")
	AudioServer.set_bus_mute(index, true)
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.2
	AudioServer.add_bus_effect(index, _capture)
	_mic = AudioStreamPlayer.new()
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = AudioServer.get_bus_name(index)
	add_child(_mic)

func talk(active: bool) -> void:
	if not active:
		if _held:
			_mic.stop()
			_capture.clear_buffer()
			_held = false
			transmitting = false
			unavailable = false
			_tail = 0
		return
	if not _held:
		if mic_settings:mic_settings.apply()
		if not _mic:
			_setup_input()
		_held = true
		_last_input = Time.get_ticks_msec()
		_capture.clear_buffer()
		_mic.play()
		return
	var count := roundi(AudioServer.get_mix_rate() * PACKET_SIZE / RATE)
	# Discard old audio after a stall instead of bursting stale speech onto the network.
	var excess := _capture.get_frames_available() - count * 2
	if excess > 0:
		_capture.get_buffer(excess)
	while _capture.can_get_buffer(count):
		_send_frame(_capture.get_buffer(count))
	unavailable = Time.get_ticks_msec() - _last_input > 1500
	if unavailable:
		transmitting = false

func _send_frame(frames: PackedVector2Array) -> void:
	var mono := PackedFloat32Array()
	mono.resize(PACKET_SIZE)
	var energy := 0.0
	var start := 0
	for i in PACKET_SIZE:
		var end := roundi((i + 1) * frames.size() / float(PACKET_SIZE))
		var sample := 0.0
		for j in range(start, end):
			sample += frames[j].x + frames[j].y
		sample /= 2 * (end - start)
		mono[i] = sample
		energy += sample * sample
		start = end
	if energy > 0.0:
		_last_input = Time.get_ticks_msec()
	# Keep quiet consonants for 120 ms after speech falls below the gate.
	if energy >= GATE * GATE * PACKET_SIZE:
		_tail = 3
	elif _tail > 0 and energy > 0.0:
		_tail -= 1
	else:
		_tail = 0
		transmitting = false
		return
	var data := PackedByteArray()
	data.resize(PACKET_SIZE)
	for i in PACKET_SIZE:
		var sample := clampf(mono[i], -1.0, 1.0)
		data[i] = 128 + roundi(signf(sample) * log(1.0 + 255.0 * absf(sample)) * 127.0 / log(256.0))
	transmitting = true
	packet.emit(data)

# Boost only incoming chat. Limit the sum so simultaneous voices cannot overload the bus.
func _setup_output() -> void:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, "Proximity chat")
	_voice_bus = AudioServer.get_bus_name(index)
	var limiter := AudioEffectHardLimiter.new()
	limiter.pre_gain_db = 9.0
	limiter.ceiling_db = -3.0
	AudioServer.add_bus_effect(index, limiter)

# Filter only the receiver. Both paths feed the same voice limiter.
func _setup_radio() -> void:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, "Radio")
	_radio_bus = AudioServer.get_bus_name(index)
	AudioServer.set_bus_send(index, _voice_bus)
	var bass_cut := AudioEffectHighPassFilter.new()
	bass_cut.cutoff_hz = 380.0
	var treble_cut := AudioEffectLowPassFilter.new()
	treble_cut.cutoff_hz = 3100.0
	treble_cut.db = AudioEffectFilter.FILTER_24DB
	AudioServer.add_bus_effect(index, bass_cut)
	AudioServer.add_bus_effect(index, treble_cut)

# Keep one playback buffer when switching between the talker and the receiver.
func set_radio(speaker: AudioStreamPlayer3D, radio: bool) -> void:
	if radio == (speaker.max_distance == 0.0):
		return
	if radio and _radio_bus == &"":
		_setup_radio()
	speaker.set_meta("radio_open", false)
	speaker.bus = _radio_bus if radio else _voice_bus
	speaker.max_distance = 0.0 if radio else RANGE_METERS
	speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED if radio else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	speaker.panning_strength = 0.0 if radio else 1.0

# Fade both edges so the squelch never clicks. The closing burst trails off more slowly.
func _squelch(opening: bool) -> PackedVector2Array:
	var frames := PackedVector2Array()
	var count := PACKET_SIZE if opening else RATE * 65 / 1000
	frames.resize(count)
	for i in count:
		var t := float(i) / count
		var gain := smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.23, 1.0, t))
		frames[i] = Vector2.ONE * _static.randf_range(-0.060, 0.060) * gain
	return frames

func hear(id: int, position: Vector3, data: PackedByteArray, radio := false) -> void:
	if data.size() != PACKET_SIZE:
		return
	var speaker: AudioStreamPlayer3D = _speakers.get(id)
	if not speaker:
		if _voice_bus == &"":
			_setup_output()
		speaker = AudioStreamPlayer3D.new()
		speaker.bus = _voice_bus
		speaker.max_distance = RANGE_METERS
		speaker.unit_size = 14.0
		speaker.max_db = 6.0
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = RATE
		stream.buffer_length = 0.16
		speaker.stream = stream
		add_child(speaker)
		_speakers[id] = speaker
	set_radio(speaker, radio)
	speaker.global_position = position
	var now := Time.get_ticks_msec()
	var fresh := not speaker.has_stream_playback()
	if fresh:
		speaker.play()
	var playback := speaker.get_stream_playback() as AudioStreamGeneratorPlayback
	# One packet of lead time absorbs normal network and frame timing variation.
	var prefill := fresh or now - int(speaker.get_meta("last_packet", 0)) > 100
	var frames := PackedVector2Array()
	if radio and not speaker.get_meta("radio_open", false):
		# Use the existing 40 ms lead time instead of delaying the first word.
		frames = _squelch(true)
	elif prefill:
		frames.resize(PACKET_SIZE)
	if not playback.can_push_buffer(PACKET_SIZE + frames.size()):
		return
	speaker.set_meta("last_packet", now)
	if radio:
		speaker.set_meta("radio_open", true)
		for code in data:
			frames.append(_radio_levels[code] + Vector2.ONE * _static.randf_range(-0.005, 0.005))
	else:
		for code in data:
			frames.append(_levels[code])
	playback.push_buffer(frames)

func move_speaker(id: int, position: Vector3, radio := false) -> void:
	var speaker: AudioStreamPlayer3D = _speakers.get(id)
	if speaker:
		var idle := Time.get_ticks_msec() - int(speaker.get_meta("last_packet", 0))
		if idle > (360 if radio else 300):
			remove_speaker(id)
		else:
			set_radio(speaker, radio)
			speaker.global_position = position
			# Ignore ordinary packet jitter and short gaps between syllables.
			if radio and idle >= RADIO_IDLE_MS and speaker.get_meta("radio_open", false):
				var playback := speaker.get_stream_playback() as AudioStreamGeneratorPlayback
				if playback and playback.push_buffer(_squelch(false)):
					speaker.set_meta("radio_open", false)

func remove_speaker(id: int) -> void:
	if _speakers.has(id):
		_speakers[id].stop()
		_speakers[id].queue_free()
		_speakers.erase(id)

func reset() -> void:
	talk(false)
	for id in _speakers.keys():
		remove_speaker(id)

func _exit_tree() -> void:
	reset()
	if _mic:
		AudioServer.remove_bus(AudioServer.get_bus_index(_mic.bus))
	if _radio_bus != &"":
		AudioServer.remove_bus(AudioServer.get_bus_index(_radio_bus))
	if _voice_bus != &"":
		AudioServer.remove_bus(AudioServer.get_bus_index(_voice_bus))
