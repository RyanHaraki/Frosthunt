extends SceneTree

const Voice = preload("res://scripts/voice.gd")
var sent: Array[PackedByteArray] = []

func _initialize():
	run.call_deferred()
	create_timer(8).timeout.connect(func():quit(1))

func output_peak(output):
	var peak = Vector2.ZERO
	for sample in output.get_buffer(output.get_frames_available()):
		peak = peak.max(sample.abs())
	return peak

func measure_tone(voice, output, hz, radio):
	var data = PackedByteArray()
	for i in Voice.PACKET_SIZE:
		var sample = 0.08 * sin(TAU * hz * i / Voice.RATE)
		data.append(128 + roundi(signf(sample) * log(1.0 + 255.0 * absf(sample)) * 127.0 / log(256.0)))
	output.clear_buffer()
	voice.hear(3, Vector3.FORWARD, data, radio)
	await create_timer(0.18).timeout
	var energy = 0.0
	for frame in output.get_buffer(output.get_frames_available()):
		energy += frame.x * frame.x
	return sqrt(energy / (AudioServer.get_mix_rate() * 0.04))

func check_bursts(voice, output):
	# Inject silent samples so the only audible signal is receiver noise.
	var silence = PackedByteArray()
	silence.resize(Voice.PACKET_SIZE)
	silence.fill(128)
	output.clear_buffer()
	voice.hear(3, Vector3.FORWARD, silence, true)
	await create_timer(0.25).timeout
	var opening = output_peak(output).x
	var speaker = voice._speakers[3]
	speaker.set_meta("last_packet", Time.get_ticks_msec() - 150)
	voice.move_speaker(3, Vector3.FORWARD, true)
	await create_timer(0.12).timeout
	assert(output_peak(output).x < 0.00001)
	speaker.set_meta("last_packet", Time.get_ticks_msec() - 235)
	voice.move_speaker(3, Vector3.FORWARD, true)
	await create_timer(0.23).timeout
	var closing = output_peak(output).x
	print("Radio opening and closing peaks ", [opening, closing])
	assert(opening > 0.01 and closing > 0.01)
	# Repeated physics updates during the same gap must not replay the burst.
	speaker.set_meta("last_packet", Time.get_ticks_msec() - 260)
	voice.move_speaker(3, Vector3.FORWARD, true)
	await create_timer(0.23).timeout
	assert(output_peak(output).x < 0.00001)
	# Reuse the same speaker for a new transmission, then switch to proximity.
	voice.hear(3, Vector3.FORWARD, silence, true)
	await create_timer(0.25).timeout
	assert(output_peak(output).x > 0.01)
	speaker.set_meta("last_packet", Time.get_ticks_msec() - 235)
	voice.move_speaker(3, Vector3.FORWARD, false)
	await create_timer(0.23).timeout
	assert(output_peak(output).x < 0.00001)
	voice.remove_speaker(3)
	voice.hear(3, Vector3.FORWARD, silence, false)
	await create_timer(0.25).timeout
	voice._speakers[3].set_meta("last_packet", Time.get_ticks_msec() - 235)
	voice.move_speaker(3, Vector3.FORWARD, false)
	await create_timer(0.23).timeout
	assert(output_peak(output).x < 0.00001)
	voice.remove_speaker(3)
	return true

func run():
	var camera = Camera3D.new()
	root.add_child(camera)
	var output = AudioEffectCapture.new()
	output.buffer_length = 0.5
	AudioServer.add_bus_effect(0, output)
	var initial_buses = AudioServer.bus_count
	var voice = Voice.new()
	root.add_child(voice)
	voice.packet.connect(func(data):sent.append(data))
	voice.talk(false)
	assert(voice._mic == null)
	var frames = PackedVector2Array()
	frames.resize(1920)
	voice._send_frame(frames)
	assert(sent.is_empty() and not voice.transmitting)
	for i in frames.size():
		frames[i] = Vector2.ONE * (0.22 * sin(TAU * 440 * i / 48000.0))
	voice._send_frame(frames)
	assert(voice.transmitting and sent.size() == 1 and sent[0].size() == Voice.PACKET_SIZE)
	var error = 0.0
	for i in Voice.PACKET_SIZE:
		var actual = voice._levels[sent[0][i]].x
		error = maxf(error, absf(actual - frames[3 * i + 1].x))
	assert(error < 0.006)
	voice.hear(3, Vector3.FORWARD, PackedByteArray())
	assert(voice._speakers.is_empty())
	voice.hear(3, Vector3.FORWARD, sent[0])
	var speaker = voice._speakers[3]
	var playback = speaker.get_stream_playback()
	assert(speaker.max_distance == 40.0 and playback != null)
	var available = playback.get_frames_available()
	voice.hear(3, Vector3.FORWARD, sent[0])
	assert(playback.get_frames_available() <= available - Voice.PACKET_SIZE)
	voice.move_speaker(3, Vector3.LEFT)
	assert(speaker.global_position == Vector3.LEFT)
	await create_timer(0.2).timeout
	assert(playback.get_frames_available() > available)
	var near = output_peak(output)
	assert(near.x > near.y and near.y > 0.0 and near.x <= 0.72)
	voice.remove_speaker(3)
	voice.hear(3, Vector3.LEFT * 30.0, sent[0])
	await create_timer(0.2).timeout
	var far = output_peak(output)
	assert(far.x > 0.05 and far.x < near.x)
	print("Mixed channels near ", near, ", far ", far)
	voice.hear(3, Vector3.LEFT * 320.0, sent[0], true)
	await create_timer(0.2).timeout
	var radio = output_peak(output)
	print("Radio channels at 320 m ", radio)
	assert(radio.x > far.x and is_equal_approx(radio.x, radio.y))
	var mid = await measure_tone(voice, output, 1200., true)
	var bass = await measure_tone(voice, output, 100., true)
	var treble = await measure_tone(voice, output, 6000., true)
	var hiss = await measure_tone(voice, output, 0., true)
	print("Radio mid, bass, treble, hiss ", [mid,bass,treble,hiss])
	assert(mid > 0.025 and maxf(bass, treble) < mid * 0.35)
	assert(hiss > 0.0001 and hiss < mid * 0.08)
	await create_timer(0.1).timeout
	assert(output_peak(output).length() < 0.00001)
	voice._speakers[3].set_meta("last_packet", Time.get_ticks_msec() - 150)
	voice.move_speaker(3, Vector3.LEFT)
	assert(voice._speakers[3].max_distance == Voice.RANGE_METERS)
	assert(voice._speakers[3].bus == voice._voice_bus)
	assert(await measure_tone(voice, output, 0., false) < 0.00001)
	assert(await measure_tone(voice, output, 100., false) > bass * 3.0)
	voice.remove_speaker(3)
	assert(voice._speakers.is_empty())
	assert(await check_bursts(voice, output))
	# A low-level microphone must open the gate. Three loud speakers must share one ceiling.
	var quiet = frames.duplicate()
	for i in quiet.size():
		quiet[i] *= 0.02
	voice._send_frame(quiet)
	assert(sent.size() == 2)
	for id in [3, 4, 5]:
		voice.hear(id, Vector3.LEFT, sent[0])
	await create_timer(0.20).timeout
	var chorus = output_peak(output)
	assert(chorus.x > 0.60 and chorus.x <= 0.72)
	print("Three speakers ", chorus)
	voice.reset()
	# Feed a synthetic tone into the real muted input bus without opening a microphone.
	var buses = AudioServer.bus_count
	voice._setup_input()
	assert(AudioServer.is_bus_mute(buses))
	var tone = AudioStreamGenerator.new()
	tone.mix_rate = 48000
	voice._mic.stream = tone
	voice.talk(true)
	for i in 5:
		voice._mic.get_stream_playback().push_buffer(frames)
	sent.clear()
	for i in 24:
		await create_timer(0.015).timeout
		voice.talk(true)
	assert(sent.size() >= 4)
	assert(output_peak(output).length() < 0.00001)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	voice.reset()
	assert(not voice._mic.playing and not voice.transmitting)
	await create_timer(0.1).timeout
	voice.free()
	assert(AudioServer.bus_count == initial_buses)
	print("Voice audio passed. Max sample error ", error, ", captured packets ", sent.size())
	quit()
