extends Control

const Bomber=preload("res://scripts/world/strike_bomber.gd")
const Blast=preload("res://scripts/world/strike_blast.gd")
const WARNING=preload("res://audio/boundary/warning.wav")
const INCOMING=preload("res://audio/boundary/incoming.wav")
const SIREN=preload("res://audio/boundary/siren.wav")
const JET=preload("res://audio/boundary/jet.wav")
const BOOM=preload("res://audio/boundary/detonation.wav")
const Cockpit=preload("res://scripts/world/strike_cockpit.gd")
const PILOTS=preload("res://audio/boundary/pilots.wav")
const GRACE=5.
const CABIN=1.9
const ALERT=CABIN+3.6
const PASS=ALERT+Bomber.IMPACT
var radio=AudioStreamPlayer.new()
var remaining=0.
var bearing=0.
var strikes={}
var eliminated={}

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(radio)

func stop_audio():
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
			child.stream=null

func warn(active):
	radio.stop()
	remaining=GRACE if active else 0.
	if active:
		radio.stream=WARNING
		radio.volume_db=-5.
		radio.play()
	queue_redraw()

func sound(stream,db,at=null):
	var player=AudioStreamPlayer.new() if at==null else AudioStreamPlayer3D.new()
	add_child(player)
	if at!=null:
		player.global_position=at
		player.unit_size=32.
		player.max_distance=650.
	player.stream=stream
	player.volume_db=db
	player.finished.connect(player.queue_free)
	player.play()

func launch(world,id,at,forward):
	if eliminated.has(id):return
	eliminated[id]=true
	var local=id==multiplayer.get_unique_id()
	var cabin=null
	if local:
		warn(false)
		cabin=Cockpit.new()
		world.add_child(cabin)
		cabin.setup()
		cabin.hide()
		sound(JET,-17.)
	var wing=Bomber.new()
	world.add_child(wing)
	wing.setup(at,forward)
	strikes[id]={mask=world.cam.cull_mask,cabin=cabin,wing=wing,at=at,dir=forward,time=0.,blast=null,local=local}
	queue_redraw()

func filming():
	var s=strikes.get(multiplayer.get_unique_id())
	return s!=null and s.time<PASS+3.8

func advance(game,dt):
	if remaining>0.:
		remaining=maxf(.01,remaining-dt)
		var back=game.valley.return_point(game.pos)-game.pos
		bearing=atan2(back.x,-back.z)+game.yaw
		queue_redraw()
	for id in strikes.keys():
		var s=strikes[id]
		var prev=s.time
		s.time+=dt
		var t=s.time
		var fly=t-ALERT
		if fly<8.:s.wing.advance(fly,s.at)
		if s.local and prev<CABIN and t>=CABIN:sound(PILOTS,-4.)
		if s.local and prev<ALERT and t>=ALERT:
			sound(INCOMING,-3.)
			sound(SIREN,-11.)
		if prev<ALERT+2.5 and fly>=2.5:sound(JET,-10.,null if s.local else s.at)
		if t>=PASS:
			if not s.blast:
				s.blast=Blast.new()
				game.add_child(s.blast)
				s.blast.setup(s.at)
				sound(BOOM,-1.,null if s.local else s.at)
			s.blast.advance(t-PASS)
		if s.local:
			queue_redraw()
			var cam=game.cam
			var wing=s.wing
			s.cabin.visible=t>=CABIN and t<ALERT
			game.mist.visible=t>=PASS
			cam.fov=68.
			if t<CABIN:
				# Track the wing from below its leading edge.
				cam.position=wing.global_position+wing.across*(43.-t*9.)+s.dir*42.-Vector3.UP*(31.+7.*t)
				cam.fov=45.
				cam.look_at(wing.global_position+wing.across*2.)
			elif t<ALERT:
				s.cabin.advance(t-CABIN,cam)
			elif t<PASS:
				# Look up along the hunter's heading. Clear dense canopy on forest maps.
				cam.position=s.at+Vector3.UP*1.67
				cam.cull_mask=Bomber.SKY_LAYER
				cam.fov=lerpf(47.,36.,smoothstep(3.6,4.45,fly))
				var focus=wing.global_position.lerp(s.at+Vector3.UP*Bomber.HEIGHT,.28)
				if fly>=Bomber.RELEASE:
					focus=focus.lerp(wing.payload.global_position,smoothstep(2.9,3.85,fly))
				focus.y=maxf(focus.y,cam.position.y+3.)
				if fly>4.65:focus+=s.dir*.25
				cam.look_at(focus)
			else:
				cam.cull_mask=s.mask
				var eye=s.at-s.dir*100.
				eye.y=maxf(game.valley.h(eye.x,eye.z)+32.,s.at.y+48.)
				cam.position=eye
				cam.look_at(s.at+Vector3.UP*34.)
				game.fall_camera=cam.transform
		if t>=PASS+9.:
			if s.local:s.cabin.queue_free()
			s.wing.queue_free()
			s.blast.queue_free()
			strikes.erase(id)

func _draw():
	var strike=strikes.get(multiplayer.get_unique_id())
	var font=ThemeDB.fallback_font
	var x=size.x*.5
	var y=size.y*.13
	if remaining>0.:
		draw_rect(Rect2(x-177,y-26,354,52),Color("100f0dd9"))
		draw_rect(Rect2(x-177,y+24,354*remaining/GRACE,2),Color("ff903e"))
		draw_string(font,Vector2(x-110,y+6),"RETURN TO RESERVE    %02d s"%ceili(remaining),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("ffe2b0"))
		draw_set_transform(Vector2(x-144,y),bearing)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-14),Vector2(11,10),Vector2(0,5),Vector2(-11,10)]),Color("ffb75c"))
	elif strike:
		if strike.time>=CABIN and strike.time<ALERT:
			var line="Not another one." if strike.time<CABIN+1.65 else "Let's get this motherfucker!"
			var base=Vector2(0,size.y*.87)
			draw_string_outline(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,6,Color.BLACK)
			draw_string(font,base,line,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,Color.WHITE)
		elif strike.time>=ALERT and strike.time<ALERT+2.7:
			draw_rect(Rect2(x-150,y-22,300,44),Color("300d06d9"))
			draw_string(font,Vector2(x-150,y+7),"TACTICAL NUKE INCOMING",HORIZONTAL_ALIGNMENT_CENTER,300,18,Color("ffdaa2"))
		elif strike.time>=PASS:
			draw_rect(Rect2(Vector2.ZERO,size),Color(1.,.94,.76,1.-smoothstep(PASS,PASS+.66,strike.time)))
