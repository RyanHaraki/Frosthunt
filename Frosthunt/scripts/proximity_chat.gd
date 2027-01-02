extends "res://scripts/voice.gd"

var hunt
var held=false
var indicator=TextureRect.new()
var listening={}

func _ready() -> void:
	super._ready()
	hunt=get_parent()
	indicator.texture=preload("res://textures/ui/microphone.svg")
	indicator.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	indicator.position=Vector2(1212,596)
	indicator.size=Vector2(36,36)
	indicator.draw.connect(draw_mic_status)
	hunt.ui.add_child(indicator)
	indicator.mouse_filter=Control.MOUSE_FILTER_IGNORE
	indicator.hide()
	packet.connect(send_voice)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		held=false

func _input(event):
	if event is InputEventKey and event.keycode==KEY_V and not event.echo:
		var down=event.pressed and can_talk()
		if down==held:return
		held=down
		if not hunt.radio_on:return
		var me=hunt.players[multiplayer.get_unique_id()]
		if multiplayer.is_server():route_key(1,me.life,down)
		else:submit_key.rpc_id(1,me.life,down)

# Only V transitions use reliable delivery. Voice packets remain independent of the key.
@rpc("any_peer","call_remote","reliable")
func submit_key(life:int,down:bool):
	if multiplayer.is_server():route_key(multiplayer.get_remote_sender_id(),life,down)

func radio_path(source,listener):
	return linked(source,listener) and listener.p.distance_squared_to(source.p)>12.*12.

func route_key(id:int,life:int,down:bool):
	if not hunt.playing or hunt.closing:return
	var source=hunt.players.get(id)
	if not source or source.hp<=0 or source.life!=life or not source.get("radio",false):return
	for peer in hunt.players:
		var listener=hunt.players[peer]
		if peer==id or listener.hp<=0 or not radio_path(source,listener):continue
		sound_clue(listener,"radio_noise",30.)
		if peer==1:receive_key(id,life,down)
		else:receive_key.rpc_id(peer,id,life,down)

@rpc("authority","call_remote","reliable")
func receive_key(id:int,life:int,down:bool):
	if hunt.closing or hunt.replay_offered or not audible(id,life) or not on_radio(id):return
	play_squelch(down)

func can_talk():
	if not hunt.playing or hunt.closing or hunt.replay_offered or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:return false
	var me=hunt.players.get(multiplayer.get_unique_id())
	return me and me.hp>0 and not hunt.pause_menu.visible and not hunt.exam.visible and not hunt.debug_panel.opened and not hunt.chat.entry.visible

func _physics_process(_dt):
	if held and not can_talk():held=false
	talk(held)
	indicator.visible=held
	if held:
		indicator.modulate.a=.72 if transmitting or unavailable else .48
		indicator.queue_redraw()
	for id in listening.keys():
		if hunt.closing or not _speakers.has(id) or not audible(id,listening[id]):
			remove_speaker(id)
			listening.erase(id)
		else:move_speaker(id,mouth(hunt.players[id]),on_radio(id))

func _process(_dt):
	# Use active playback so a silent push-to-talk key never identifies a hunter.
	for id in hunt.others:
		var speaker=_speakers.get(id)
		var active=speaker and listening.has(id) and audible(id,listening[id]) and hunt.cam.global_position.distance_to(speaker.global_position)<RANGE_METERS
		hunt.others[id].show_voice(active,hunt.cam,hunt.valley)

func draw_mic_status():
	if unavailable:
		indicator.draw_line(Vector2(5,5),Vector2(31,31),Color("18160e"),5.,true)
		indicator.draw_line(Vector2(5,5),Vector2(31,31),Color("fff1c9"),2.5,true)

func mouth(u):
	return u.p+Vector3.UP*(1. if u.low else 1.6)

func linked(source,listener):
	return source.get("radio",false) and listener.get("radio",false)

func in_range(source,listener):
	return listener and listener.hp>0 and (linked(source,listener) or source.p.distance_squared_to(listener.p)<RANGE_METERS*RANGE_METERS)

func on_radio(id):
	# Keep directional cues while a nearby voice is still at full volume.
	return radio_path(hunt.players[id],hunt.players[multiplayer.get_unique_id()])

func audible(id,life):
	var source=hunt.players.get(id)
	return source and source.life==life and source.hp>0 and in_range(source,hunt.players.get(multiplayer.get_unique_id()))

func send_voice(data:PackedByteArray):
	if not held or not can_talk():return
	var life=hunt.players[multiplayer.get_unique_id()].life
	if multiplayer.is_server():route(1,life,data)
	else:submit.rpc_id(1,life,data)

@rpc("any_peer","call_remote","unreliable",3)
func submit(life:int,data:PackedByteArray):
	if multiplayer.is_server():route(multiplayer.get_remote_sender_id(),life,data)

func route(id:int,life:int,data:PackedByteArray):
	if not hunt.playing or hunt.closing or data.size()!=PACKET_SIZE:return
	var source=hunt.players.get(id)
	if not source or source.hp<=0 or source.life!=life:return
	# Permit short network bursts, but bound each speaker's sustained traffic.
	var now=Time.get_ticks_msec()
	var due=maxi(source.get("voice_due",0),now-3*FRAME_MS)
	if due>now:return
	source.voice_due=due+FRAME_MS
	# Leave a fixed sound clue. Refresh it while the hunter keeps speaking.
	sound_clue(source,"voice_noise",RANGE_METERS)
	var recipients=[]
	var peers=multiplayer.get_peers()
	for peer in hunt.players:
		var listener=hunt.players[peer]
		if peer==id or not in_range(source,listener):continue
		if linked(source,listener):sound_clue(listener,"radio_noise",30.)
		if peer==1:receive(id,life,data)
		elif peer in peers:recipients.append(peer)
	if recipients.is_empty():return
	# One relay frame suffices when all other guests can hear the voice.
	if recipients.size()==peers.size():receive.rpc(id,life,data)
	elif recipients.size()==peers.size()-1 and id!=1:receive.rpc_id(-id,id,life,data)
	else:
		for peer in recipients:receive.rpc_id(peer,id,life,data)

func sound_clue(u,key,radius):
	var pulse=u.get(key)
	if not pulse or pulse.life!=u.life or hunt.elapsed>=pulse.until:
		u[key]={origin=u.p,until=hunt.elapsed+.32,life=u.life,listeners={},radius=radius}

@rpc("authority","call_remote","unreliable",3)
func receive(id:int,life:int,data:PackedByteArray):
	if hunt.closing or hunt.replay_offered or id==multiplayer.get_unique_id() or data.size()!=PACKET_SIZE:return
	if not audible(id,life):return
	listening[id]=life
	hear(id,mouth(hunt.players[id]),data,on_radio(id))
