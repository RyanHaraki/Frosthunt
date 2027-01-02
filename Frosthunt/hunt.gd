extends Node3D
var practice
const R=preload("res://models/raptor/cinder/model.glb")
const PORT=28462
const InvitePeer=preload("res://scripts/invite_peer.gd")
const RELAY="wss://frosthunt-relay.ryanharaki1.workers.dev"
var lan_only=CheckBox.new()
var friendly_fire_option=CheckBox.new()
var friendly_fire=false
var invite_notice:Label
var notice_timer=Timer.new()
var copy_timer=Timer.new()
var invite_buttons=[]
var invite_code=""
var join_failure=""
var version_deadline=0
const WRONG_VERSION="You are on the wrong version of the game. Please download the latest version"

# Authenticate before any hunt RPCs. A different RPC table cannot reliably send errors.
func version_packet() -> PackedByteArray:
	return ("Frosthunt/"+str(ProjectSettings.get_setting("application/config/version"))).to_utf8_buffer()

func check_version(id):
	if multiplayer.is_server():
		multiplayer.send_auth(id,version_packet())
	else:
		version_deadline=Time.get_ticks_msec()+int(multiplayer.auth_timeout*1000)
		join_status.text="Checking game version…"

func receive_version(id,packet):
	if packet!=version_packet():
		if multiplayer.is_server():
			multiplayer.multiplayer_peer.disconnect_peer(id)
		else:
			join_failure=WRONG_VERSION
			cancel_join.call_deferred(multiplayer.multiplayer_peer)
		return
	if not multiplayer.is_server():
		version_deadline=0
		multiplayer.send_auth(id,packet)
		join_status.text="Joining hunt…"
	multiplayer.complete_auth(id)

func version_check_failed(id):
	if id==1 and not playing and connect_button.disabled:
		# Pre-v82 hosts accept the transport but never send a version greeting.
		if not join_failure and version_deadline and Time.get_ticks_msec()>=version_deadline:
			join_failure=WRONG_VERSION
		cancel_join.call_deferred(multiplayer.multiplayer_peer)

func cancel_join(peer):
	if playing or peer!=multiplayer.multiplayer_peer or not connect_button.disabled:return
	peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	set_connecting(false)
	join_status.text=join_failure if join_failure else "No response from host."

func relay_url():
	if OS.is_debug_build() and OS.has_environment("FROSTHUNT_RELAY"):
		return OS.get_environment("FROSTHUNT_RELAY")
	return RELAY

const UP=Vector3.UP
const PROJECTILE_RANGE=200.
var valley=preload("res://scripts/world/valley.gd").new()
var cam=Camera3D.new()
var gun=Node3D.new()
var gun_tuck=0.
var weapon_camera=Camera3D.new()
var weapon_view=SubViewport.new()
var weapon_image=TextureRect.new()
var flash=OmniLight3D.new()
var perimeter=preload("res://scripts/world/perimeter.gd").new()
var ui=CanvasLayer.new()
var menu=Control.new()
var ip=LineEdit.new()
var hud
var info
var center
var damage=ColorRect.new()
var playing=false
var players={}
var pack=[]
var models=[]
var others={}
const HUNTER=preload("res://scripts/hunters/hunter.gd")

func free_outfit():
	for i in HUNTER.MODELS.size():
		if players.values().all(func(u):return u.outfit!=i):return i
	return -1

# Reuse the existing equipment word so four players still fit in a single snapshot.
# 7 bits of loadout, radio in hand, two for outfit, aim and scan flags, ten for pitch, then caller and radio power.
func equipment_word(u):
	var angle=roundi((clampf(u.get("pitch",0.),-1.38,1.38)+1.38)*1023./2.76)
	return (u.gear+3*u.slot)|(int(u.get("radio_held",false))<<7)|(u.outfit<<8)|(int(u.get("aiming",false))<<10)|(int(u.get("scanning",false))<<11)|(angle<<12)|(int(u.get("calling",false))<<22)|(int(u.get("radio",false))<<23)

func unpack_equipment(u,word:int):
	u.gear=(word&127)%3
	u.slot=floori((word&127)/3.)
	u.radio_held=bool(word&128)
	u.radio=bool(word&(1<<23))
	u.outfit=(word>>8)&3
	u.aiming=bool(word&1024)
	u.scanning=bool(word&2048)
	u.calling=bool(word&(1<<22))
	u.pitch=((word>>12)&1023)*2.76/1023.-1.38

var pos=Vector3.ZERO
var yaw=0.
var pitch=0.
var step=0.
var aim=0.
var blink=MeshInstance3D.new()
var bolt_part
var kick=0.
var bolt_timer=0.
var tick=0
var elapsed=0.
var closing=false
var birds=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var bird_level=-3.
var basin_audio
var cue_rng=RandomNumberGenerator.new()
var epoch=-1
var last_hp=100.
var next_damage_flash=0.
var args=OS.get_cmdline_user_args()
var clips={"roar":preload("res://audio/raptors/roar.wav")}
func label(parent,txt,x,y,size,color=Color.WHITE):
	var l=Label.new()
	parent.add_child(l)
	l.text=txt
	l.position=Vector2(x,y)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("outline_size",4)
	l.add_theme_color_override("font_outline_color",Color("10191da0"))
	return l
var sightings=preload("res://scripts/ui/sightings.gd").new()
var debug_panel=preload("res://scripts/ui/field_debug.gd").new()
var overlay=preload("res://scripts/ui/overlay.gd").new()
var breath=1.
var recovering=false
var hud_bg=ColorRect.new()
var moving=0.
var projectiles=[]
var rack=false
@export var weapons:Array[WeaponProfile]=[
	preload("res://weapons/carbine.tres"),
	preload("res://weapons/barrett.tres"),
	preload("res://weapons/double.tres"),
	preload("res://weapons/pistol.tres"),
	preload("res://weapons/thompson.tres"),
	preload("res://weapons/plasma.tres")]
var optic=ColorRect.new()
var shell_count=0
var volley=0
var weapon:WeaponProfile
var view
var bolt_rest=Transform3D.IDENTITY
var shown_reload=0.
var reload_ammo=-1
var handling=preload("res://weapons/handling.gd").new()
var response=preload("res://weapons/response.gd").new()
const FLUX=preload("res://weapons/flux.gd")
var emitter
func load_view(profile):
	weapon=profile
	if is_instance_valid(view):
		gun.remove_child(view)
		view.queue_free()
	view=weapon.view_model.instantiate()
	gun.add_child(view)
	# Camera-relative arms and weapons must not project onto the terrain.
	for part in view.find_children("*","GeometryInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt_part=null if weapon.action_node.is_empty() else view.get_node_or_null(weapon.action_node)
	if bolt_part:bolt_rest=bolt_part.transform
	view.scale=Vector3.ONE*weapon.model_scale
	blink.position=weapon.muzzle
	rack=false
	kick=0.
	bolt_timer=0.
	handling.bind(view,weapon,bolt_part)
	emitter=null
	if weapon.energy_bolt:
		emitter=FLUX.new()
		emitter.mount(view,weapon.muzzle/weapon.model_scale,.76)
func gun_blocked(a:Vector3,b:Vector3,id:int)->bool:
	if b.y<=valley.h(b.x,b.z)+.06 or not valley.clear_line(a,b):return true
	for peer in players:
		var u=players[peer]
		if peer==id or u.hp<=0:continue
		var feet=u.p+UP*u.get("lift",0.)
		var near=Geometry3D.get_closest_points_between_segments(a,b,feet+UP*.23,feet+UP*(1.03 if u.low else 1.57))
		if near[0].distance_squared_to(near[1])<.36*.36:return true
	for d in pack:
		if d.hp>0 and d.p.distance_squared_to(a)<9. and Geometry3D.get_closest_point_to_segment(d.p+UP,a,b).distance_squared_to(d.p+UP)<.7*.7:return true
	return false

func resize_weapon_view():
	weapon_view.size=Vector2i(get_viewport().get_visible_rect().size*get_viewport().get_final_transform().get_scale()).max(Vector2i(2,2))

func sync_weapon_visibility():
	weapon_image.visible=gun.visible or device.visible or handset.visible
	flash.visible=gun.visible
	weapon_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if weapon_image.visible else SubViewport.UPDATE_DISABLED

func prepare_weapons():
	add_child(plasma_fx)
	weapons=weapons.duplicate()
	for i in range(weapons.size()-1,-1,-1):
		var w=weapons[i]
		if not w or not w.view_model or not w.valid_action():
			push_warning("Invalid weapon profile in slot "+str(i+1))
			weapons.remove_at(i)
	if weapons.is_empty():weapons.append(preload("res://weapons/carbine.tres"))
	if weapons.size()>9:weapons.resize(9)
	# Keep sights in camera space at their authored scale, even kilometres
	# from the world origin. Only the world camera sees the muzzle light.
	weapon_view.own_world_3d=true
	weapon_view.transparent_bg=true
	weapon_view.msaa_3d=get_viewport().msaa_3d
	weapon_view.gui_disable_input=true
	add_child(weapon_view)
	weapon_camera.near=cam.near
	weapon_camera.far=6.
	weapon_view.add_child(weapon_camera)
	weapon_view.add_child(gun)
	device.hide()
	weapon_view.add_child(device)
	device.visibility_changed.connect(sync_weapon_visibility)
	handset.hide()
	weapon_view.add_child(handset)
	handset.visibility_changed.connect(sync_weapon_visibility)
	add_child(weapon_image)
	weapon_image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapon_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	weapon_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	weapon_image.texture=weapon_view.get_texture()
	get_viewport().size_changed.connect(resize_weapon_view)
	resize_weapon_view()
	gun.visibility_changed.connect(sync_weapon_visibility)
	cam.add_child(flash)
	flash.light_color=Color.ORANGE
	flash.light_energy=0
	var glow=QuadMesh.new()
	glow.size=Vector2(.37,.37)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://weapons/burst.gdshader")
	glow.material=mat
	blink.mesh=glow
	blink.rotation.x=0.
	blink.position=Vector3(0,.022,-1.01)
	blink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(blink)
	blink.hide()
	load_view(weapons[0])
const TRAVEL_DELAY=3.
func map_click(point):
	if overlay.MAP.has_point(point) and valley.in_crater(overlay.world(point)):
		if overlay.travel_until<=0.:
			overlay.destination=null
			overlay.travel_notice="Crater closed. Select the rim."
			overlay.travel_notice_until=elapsed+2.
		return
	overlay.travel_notice_until=0.
	if debug_panel.flags[5] and overlay.MAP.has_point(point) and multiplayer.is_server() and not practice:
		var u=players.get(1)
		if not u or u.hp<=0:return
		var target=overlay.world(point)
		u.erase("journey")
		overlay.travel_until=0.
		consumed_click=true
		var at=landing(Vector3(target.x,0,target.y),0.,true)
		if at==null:
			travel_failed()
			return
		toggle_map(false)
		arrive(u,at)
		return
	if overlay.travel_until>0.:return
	if overlay.MAP.has_point(point):
		overlay.destination=overlay.world(point)
	elif overlay.destination!=null and overlay.CONFIRM.has_point(point):
		overlay.travel_until=elapsed+TRAVEL_DELAY
		if multiplayer.is_server():queue_travel(1,overlay.destination)
		else:travel.rpc_id(1,overlay.destination)

func toggle_map(on):
	radio_held=false
	caller_open=false
	preview=-1
	overlay.inventory_until=0.
	if overlay.travel_until<=0.:overlay.destination=null
	overlay.opened=on
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if on or debug_panel.opened else Input.MOUSE_MODE_CAPTURED
# Keep tablet trips local. Only new hunters can search the entire reserve.
const TRAVEL_REACH=96.
func landing(point,radius,local_only=false):
	# Search outward from the requested spot. High plateaus need a wider
	# search than the live-animal buffer. Never fall back to a blocked cell.
	for i in 620:
		var offset=Vector3.ZERO if i==0 else Vector3.FORWARD.rotated(UP,i*2.399963)*(4.+i*1.7)
		if local_only and offset.length()>TRAVEL_REACH:return null
		var p=valley.walk(point+offset)
		if local_only and Vector2(p.x-point.x,p.z-point.z).length()>TRAVEL_REACH:continue
		if p.y<20.25 or not valley.accessible(p):continue
		var safe=true
		for d in pack:
			if d.hp>0 and d.p.distance_to(p)<radius:
				safe=false
				break
		if safe and not occupied(p) and valley.can_land(p):return p
	# A large body of water can cover the entire search radius.
	for x in range(-int(valley.extent*.9),int(valley.extent*.9)+1,150):
		for z in range(-int(valley.extent*.9),int(valley.extent*.9)+1,150):
			var site=valley.walk(Vector3(x,0,z))
			if site.y<20.85 or occupied(site) or not valley.accessible(site):continue
			if pack.all(func(d):return d.hp<=0 or d.p.distance_to(site)>=radius) and valley.can_land(site):return site
	# A crowded spawn can relax animal spacing, never terrain safety.
	if radius>0.:return landing(point,0.)
	return null
func occupied(at,clearance=.72):
	for u in players.values():
		if u.hp>0 and absf(at.y-u.p.y)<1.8 and Vector2(at.x-u.p.x,at.z-u.p.z).length()<clearance:return true
	return false

func group_spawn():
	# Prefer the host, then any living teammate with safe ground nearby.
	for leader in players.values():
		if leader.hp<=0:continue
		for i in 64:
			var offset=Vector3.RIGHT.rotated(UP,i*2.399963)*(2.3+floori(i/8.)*1.6)
			var point=valley.walk(leader.p+offset,true)
			if absf(point.y-leader.p.y)>1.6 or occupied(point,1.8):continue
			if pack.any(func(d):return d.hp>0 and d.p.distance_squared_to(point)<35.*35.):continue
			if not valley.can_land(point) or not valley.clear_line(leader.p+UP,point+UP):continue
			if valley.hunter_move(leader.p,point).distance_to(point)<.15:return point
	return null

func spawn_point():
	if not players.is_empty():
		var close=group_spawn()
		if close!=null:return close
	for i in 200:
		var p=valley.walk(Vector3(randf_range(40-valley.extent,valley.extent-40),0,randf_range(40-valley.extent,valley.extent-40)))
		var dist=5000.
		for d in pack:
			if d.hp>0:dist=min(dist,p.distance_to(d.p))
		if valley.accessible(p) and dist>valley.sight+10. and dist<275 and p.y>20.85 and not valley.hidden(p):
			var ok=true
			for n in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
				if abs(valley.floor_at(p+n*3.).y-p.y)>1.32:ok=false
			if ok and not occupied(p) and valley.clear_line(p+UP,p+UP+Vector3.FORWARD*5.) and valley.can_land(p):return p
	return landing(Vector3.ZERO,205)
func queue_travel(id,w):
	if practice:return
	if not players.has(id) or not w.is_finite() or abs(w.x)>valley.extent or abs(w.y)>valley.extent:return
	if valley.in_crater(w):return
	var u=players[id]
	if u.hp<=0 or restrained(u) or u.has("journey"):return
	u.journey={destination=w,until=elapsed+TRAVEL_DELAY,life=u.life}

func update_travel(u,id=1):
	if not u.has("journey"):return
	var trip=u.journey
	if u.life!=trip.life or u.hp<=0:
		u.erase("journey")
		return
	if elapsed<trip.until:return
	u.erase("journey")
	var w=trip.destination
	var at=landing(Vector3(w.x,0,w.y),65.,true)
	if at!=null:arrive(u,at)
	elif id==1:travel_failed()
	else:travel_failed.rpc_id(id)

@rpc("authority","reliable")
func travel_failed():
	overlay.travel_until=0.
	overlay.destination=null
	overlay.travel_notice="No safe ground nearby."
	overlay.travel_notice_until=elapsed+2.

func arrive(u,at):
	reset_jump(u)
	u.p=at
	u.life+=1
	u.noise=0.
	u.stamp=Time.get_ticks_msec()
@rpc("any_peer","reliable")
func travel(w:Vector2):
	if multiplayer.is_server():queue_travel(multiplayer.get_remote_sender_id(),w)
var menu_scene:PackedScene
func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		quit_game()

func quit_game():
	# A pending scene change must never block an OS quit request.
	closing=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for a in get_children():
		if a is AudioStreamPlayer or a is AudioStreamPlayer3D:
			a.stop()
			a.stream=null
	perimeter.stop_audio()
	if basin_audio:basin_audio.stop_all()
	# Menu ambience also needs a mixer tick to release stopped streams.
	var tree=get_tree()
	tree.create_timer(.12,true,false,true).timeout.connect(tree.quit)

var commands=Control.new()
var mic_settings=preload("res://scripts/mic_settings.gd").new()
var settings_panel=preload("res://scripts/ui/settings.gd").new()
var page=Control.new()
var guide=Control.new()
var join_panel=Control.new()
var rim=OmniLight3D.new()
const AMBER=Color("e6c685")
var section_title:Label
var reserves=Control.new()
var hunt_mode=0
var network_menu=Control.new()
var pause_menu=preload("res://scripts/ui/pause_menu.gd").new()
var death_menu=ColorRect.new()
var again_button:TextureButton
var death_title:Label
var death_score:Label
var inspect_button:Button
var join_status:Label
var connect_button:TextureButton

func command(parent,texture,caption,x,y,callback):
	var b=TextureButton.new()
	b.name=caption
	b.texture_normal=texture
	b.position=Vector2(x,y)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	b.mouse_entered.connect(func():b.modulate=Color(1.37,1.28,1.13))
	b.mouse_exited.connect(func():b.modulate=Color.WHITE)
	parent.add_child(b)
	return b

func show_section(section):
	for panel in [commands,network_menu,page,join_panel,reserves,settings_panel]:
		panel.visible=panel==section
	section_title.text="F R O S T P I N E     V A L L E Y"
	if section==network_menu or section==join_panel:section_title.text="M U L T I P L A Y E R"
	if section==settings_panel:section_title.text="S E T T I N G S"
	if section==reserves:section_title.text="S E L E C T    R E S E R V E"
	info.text=""
	if section==join_panel:
		join_status.text=""
		ip.grab_focus()

func back():
	if not playing and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	set_connecting(false)
	show_section(network_menu if join_panel.visible or (reserves.visible and hunt_mode==1) else commands)

func set_connecting(busy):
	version_deadline=0
	ip.editable=not busy
	connect_button.disabled=busy
	connect_button.self_modulate=Color(.55,.55,.55) if busy else Color.WHITE

func join_form():
	var plate=TextureRect.new()
	plate.texture=preload("res://textures/ui/plate.png")
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.position=Vector2(72,216)
	plate.size=Vector2(390,200)
	plate.modulate=Color(.62,.61,.56)
	join_panel.add_child(plate)
	var frame=Panel.new()
	plate.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge=StyleBoxFlat.new()
	edge.draw_center=false
	edge.set_border_width_all(2)
	edge.border_color=Color("ad9058")
	frame.add_theme_stylebox_override("panel",edge)
	var heading=TextureRect.new()
	heading.texture=preload("res://textures/ui/command2.png")
	heading.position=plate.position
	join_panel.add_child(heading)
	label(join_panel,"INVITE CODE OR LOCAL IP",95,293,14,AMBER)
	join_panel.add_child(ip)
	ip.position=Vector2(95,319)
	ip.size=Vector2(344,48)
	ip.placeholder_text="K7M4RX"
	ip.add_theme_font_size_override("font_size",21)
	ip.add_theme_color_override("font_color",Color("ffedc0"))
	ip.add_theme_color_override("font_placeholder_color",Color("95856c"))
	ip.add_theme_color_override("caret_color",AMBER)
	ip.add_theme_color_override("selection_color",Color("795b2d"))
	for state in ["normal","focus","read_only"]:
		var box=StyleBoxFlat.new()
		box.bg_color=Color("130f0ac9")
		box.border_color=AMBER if state=="focus" else Color("826a44")
		box.set_border_width_all(1)
		box.content_margin_left=14
		box.content_margin_right=14
		ip.add_theme_stylebox_override(state,box)
	ip.text_submitted.connect(func(_v):start(2))
	join_status=label(join_panel,"",95,371,14,AMBER)
	join_status.size.x=344
	join_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	ip.text_changed.connect(func(_v):join_status.text="")
	connect_button=command(join_panel,preload("res://textures/ui/connect.png"),"Connect",72,424,start.bind(2))
	command(join_panel,preload("res://textures/ui/back.png"),"Back",72,493,back)

func select_reserve(mode):
	hunt_mode=mode
	show_section(reserves)

func reserve_list():
	for i in valley.RESERVES:
		var entry=valley.RESERVES[i]
		var row=Button.new()
		reserves.add_child(row)
		row.name=entry[0]
		row.position=Vector2(72,207+row.get_index()*64)
		row.size=Vector2(390,60)
		row.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		row.pressed.connect(func():start(hunt_mode,i))
		for state in ["normal","hover","pressed","focus"]:
			var surface=StyleBoxTexture.new()
			surface.texture=preload("res://textures/ui/plate.png")
			surface.modulate_color=Color(.61,.61,.56) if state=="normal" else Color(1.2,1.07,.81)
			row.add_theme_stylebox_override(state,surface)
		var outline=Panel.new()
		row.add_child(outline)
		outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var border=StyleBoxFlat.new()
		border.draw_center=false
		border.border_color=Color("b49353")
		border.set_border_width_all(1)
		outline.add_theme_stylebox_override("panel",border)
		var atlas=TextureRect.new()
		atlas.texture=valley.map_image(i)
		atlas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		atlas.position=Vector2(6,6)
		atlas.size=Vector2(48,48)
		row.add_child(atlas)
		label(row,entry[1].to_upper(),68,0,11,AMBER)
		label(row,entry[0],68,13,20,Color("fff0c9"))
		label(row,entry[2],68,38,14,Color("dfcfaa"))
		for child in row.get_children():child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	command(reserves,preload("res://textures/ui/back.png"),"Back",72,465,back)

func lobby():
	mic_settings.load_settings()
	menu.size=Vector2(1280,720)
	var shade=ColorRect.new()
	shade.size=menu.size
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("res://shaders/shadow.gdshader")
	menu.add_child(shade)
	var title=TextureRect.new()
	menu.add_child(title)
	title.texture=preload("res://textures/ui/title.png")
	title.position=Vector2(43,65)
	section_title=label(menu,"F R O S T P I N E     V A L L E Y",74,179,16,AMBER)
	section_title.size.x=390
	section_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for x in [63,397]:
		var rule=ColorRect.new()
		menu.add_child(rule)
		rule.color=Color("aa8b53")
		rule.position=Vector2(x,191)
		rule.size=Vector2(73,1)
	for panel in [commands,network_menu,page,join_panel,reserves,settings_panel]:menu.add_child(panel)
	command(commands,preload("res://textures/ui/command0.png"),"Hunt solo",72,216,select_reserve.bind(0))
	command(commands,preload("res://textures/ui/command5.png"),"Shooting range",72,285,start_range)
	command(commands,preload("res://textures/ui/multiplayer.png"),"Multiplayer",72,354,show_section.bind(network_menu))
	command(commands,preload("res://textures/ui/command3.png"),"Field guide",72,423,show_section.bind(page))
	settings_panel.setup(self,back)
	settings_panel.position=Vector2(72,216)
	command(commands,preload("res://textures/ui/settings.png"),"Settings",72,492,show_section.bind(settings_panel))
	command(commands,preload("res://textures/ui/command4.png"),"Quit",72,561,quit_game)
	command(network_menu,preload("res://textures/ui/command1.png"),"Host hunt",72,216,select_reserve.bind(1))
	command(network_menu,preload("res://textures/ui/command2.png"),"Join hunt",72,285,show_section.bind(join_panel))
	command(network_menu,preload("res://textures/ui/back.png"),"Back",72,354,back)
	lan_only.text="Host on local network only"
	friendly_fire_option.text="Allow friendly fire"
	# The default empty checkbox disappears against the lobby shadows.
	var box=Image.create(16,16,false,Image.FORMAT_RGBA8)
	box.fill(AMBER)
	box.fill_rect(Rect2i(1,1,14,14),Color("19160e"))
	var unchecked=ImageTexture.create_from_image(box)
	for option in [lan_only,friendly_fire_option]:
		network_menu.add_child(option)
		option.position=Vector2(83,430 if option==lan_only else 466)
		option.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		option.add_theme_icon_override("unchecked",unchecked)
		option.add_theme_color_override("font_color",AMBER)
		option.add_theme_font_size_override("font_size",17)
	join_form()
	reserve_list()
	var frame=Panel.new()
	page.add_child(frame)
	frame.position=Vector2(65,238)
	frame.size=Vector2(410,375)
	var panel=StyleBoxFlat.new()
	panel.bg_color=Color("1c1b11f6")
	panel.border_color=Color("ad9058")
	panel.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel",panel)
	page.add_child(guide)
	label(guide,"FIELD GUIDE",93,256,23,AMBER)
	var list=[["Move / sprint / jump","WASD / Shift / Space"],["Toggle crouch","C" if OS.has_feature("macos") else "C / Ctrl"],["Draw / stow weapon","1" if weapons.size()==1 else "1 – "+str(weapons.size())],["Binoculars",str(weapons.size()+1)+" / B"],["Caller / select / call",str(weapons.size()+2)+" / Wheel / Left click"],["Cycle / equip","Wheel / Left click"],["Zoom binoculars","Wheel"],["LiDAR (10 s)","T"],["Voice (multiplayer)","Hold V"],["Aim / fire","Right / left click"],["Steady aim","Hold Shift"],["Reload","R"],["Map / travel","M / Pick / Confirm"],["Examine body","E"],["Scores / pause","Tab / Esc"]]
	if weapons.size()<=6:
		list.remove_at(2)
		for k in range(weapons.size()-1,-1,-1):list.insert(2,[weapons[k].title.left(17),str(k+1)])
	for j in list.size():
		label(guide,list[j][0],94,282+j*15,16,Color("e6cfaa"))
		label(guide,list[j][1],286,282+j*15,16)
	label(guide,"Tall grass rustling 2 • jerry.berumen • edited",76,656,13,Color("e6cfaa"))
	label(guide,"freesound.org/s/542254/   •   creativecommons.org/licenses/by/4.0/",76,674,12)
	command(page,preload("res://textures/ui/back.png"),"Back",74,589,back)
	info=label(menu,"",76,627,15,AMBER)
	show_section(commands)
	ui.add_child(pause_menu)
	command(pause_menu,preload("res://textures/ui/resume.png"),"Resume",445,249,pause_menu.resume)
	command(pause_menu,preload("res://textures/ui/settings.png"),"Settings",445,327,pause_menu.toggle_settings)
	pause_menu.setup(self)
	command(pause_menu,preload("res://textures/ui/main_menu.png"),"Main menu",445,405,leave)
	ui.add_child(death_menu)
	death_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_menu.color=Color("08090288")
	death_menu.hide()
	death_title=label(death_menu,"",0,194,36,Color("fff0c9"))
	death_score=label(death_menu,"",0,251,20,AMBER)
	for line in [death_title,death_score]:
		line.size.x=1280
		line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	again_button=command(death_menu,preload("res://textures/ui/hunt_again.png"),"Hunt again",445,316,hunt_again)
	command(death_menu,preload("res://textures/ui/main_menu.png"),"Main menu",445,394,leave)
	invite_notice=label(ui,"",0,68,22,AMBER)
	invite_notice.size.x=1280
	invite_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	invite_notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for timer in [notice_timer,copy_timer]:
		timer.one_shot=true
		add_child(timer)
	notice_timer.timeout.connect(func():invite_notice.text="")
	copy_timer.timeout.connect(func():update_invite("INVITE    %s      •      Copy code" % invite_code))
	for sheet in [pause_menu,death_menu]:
		sheet.visibility_changed.connect(func():invite_notice.visible=not pause_menu.visible and not death_menu.visible)
		var copy=Button.new()
		sheet.add_child(copy)
		copy.name="Invite"
		copy.position=Vector2(445,150 if sheet==pause_menu else 477)
		copy.size=Vector2(390,48)
		copy.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		copy.add_theme_font_size_override("font_size",19)
		copy.add_theme_color_override("font_color",AMBER)
		for state in ["normal","hover","pressed","disabled"]:
			var style=StyleBoxTexture.new()
			style.texture=preload("res://textures/ui/plate.png")
			style.modulate_color=Color(.6,.56,.5) if state!="hover" else Color.WHITE
			copy.add_theme_stylebox_override(state,style)
		copy.hide()
		copy.pressed.connect(copy_invite)
		invite_buttons.append(copy)
	inspect_button=invite_buttons.back().duplicate(0)
	death_menu.add_child(inspect_button)
	inspect_button.name="Inspect"
	inspect_button.position.y=537
	inspect_button.text="E    Inspect wounds"
	inspect_button.pressed.connect(inspect_own_wounds)
	add_child(rim)
	rim.position=valley.ground(1.,11.)+UP*3.4
	rim.light_color=Color("ffc989")
	rim.light_energy=.38
	rim.omni_range=4.3

var gait=preload("res://scripts/raptors/gait.gd").new()
var anatomy=preload("res://scripts/raptors/anatomy.gd").new()
var mist=preload("res://scripts/world/mist.gd").new()
var exam=preload("res://scripts/ui/exam.gd").new()
var remains=[]
var fall_serial=0
const TACTICS=preload("res://scripts/raptors/tactics.gd")
var nearest
# Snapshots replace the player dictionary. Keep final reports separately.
var hunter_reports={}
const IMPACT=preload("res://scripts/impact.gd")
# Reliable hit updates are independent of the replaceable position snapshots.
var hunter_marks={}

@rpc("authority","call_local","reliable")
func surface_hits(id,human,hits):
	if closing or replay_offered:return
	if human:
		if practice:
			if practice.actor:practice.actor.set_hits(hits)
			return
		hunter_marks[id]=hits
		if others.has(id):others[id].set_hits(hits)
	else:
		models[id].get_node("Cinder").set_hits(hits)


@rpc("authority","reliable")
func hunter_report(id,report):
	if not closing and not replay_offered:hunter_reports[id]=report

func inspect_own_wounds():
	var report=hunter_reports.get(multiplayer.get_unique_id())
	if not report or not death_menu.visible or replay_offered:return
	ui.move_child(exam,-1)
	exam.open(report)

var sounds=[preload("res://audio/movement/foot0.wav"),preload("res://audio/movement/foot1.wav"),preload("res://audio/movement/foot2.wav")]
func close_exam():
	exam.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if death_menu.visible else Input.MOUSE_MODE_CAPTURED
func update_bodies(dt):
	nearest=null
	var near=3.5
	for body in remains.duplicate():
		body.ttl-=dt
		var r=body.model
		var point=r.get_node("Core").global_position
		var dist=pos.distance_to(point)
		if body.ttl<0 and dist>7 and not players.values().any(func(u):return u.p.distance_to(point)<7.):
			r.queue_free()
			body.rag.queue_free()
			remains.erase(body)
			continue
		r.visible=dist<valley.sight+9.
		if body.rag.is_physics_processing():fold_jaw(r)
		if dist<near:
			nearest=body
			near=dist
	for id in hunter_reports:
		if id==multiplayer.get_unique_id() or not players.has(id) or players[id].hp>0:continue
		var actor=others.get(id)
		if not actor or not actor.rag:continue
		var hips=actor.sk.global_transform*actor.sk.get_bone_global_pose(actor.bones.Hips).origin
		var dist=pos.distance_to(hips)
		if dist<near:
			nearest=hunter_reports[id]
			near=dist
func fold_jaw(r):
	r.get_node("Cinder").sync()
func die(d,owner,cause):
	if d.dead>0:return
	d.hp=0.
	if d.has("maul"):release_pin(d)
	d.dead=42.
	if not d.wounds.is_empty() and not d.has("vapor"):
		trails.put(d.p,d.a,clampf(.29+sqrt(d.wounds[-1].bleed)*.13,.32,.86),1.,trails.rng.randf(),elapsed)
	if practice:practice.cause=cause
	elif players.has(owner):
		players[owner].score+=1
		if owner==1:confirm(1,true,0)
		else:confirm.rpc_id(owner,1,true,0)
	var r=models[d.id]
	var pose={}
	for child in r.get_children():pose[str(child.name)]=child.transform
	var vel=Vector3.FORWARD.rotated(UP,d.a)*d.speed
	fall_serial+=1
	hunt_event(fallen,d.id,r.transform,pose,vel,fall_serial,d.wounds,cause,180.,d.get("vapor",0))
@rpc("authority","call_local","reliable")
func fallen(index,at,pose,vel,serial,wounds,cause,ttl,vapor=0,marks=null):
	var r=models[index] if vapor else raptor(self)
	r.transform=at
	for n in r.get_children():
		if pose.has(str(n.name)):n.transform=pose[str(n.name)]
	if vel!=null:
		# The reliable death event retires this life for every hunter.
		# Replayed bodies (null velocity) may share a slot with a new animal.
		scanner.contacts.erase(Vector2i(0,index))
		sightings.clear_marker(index)
		trails.retire(index)
		pack[index].hp=0.
		models[index].hide()
		models[index].get_node("Cinder").set_hits([])
		if vapor:
			plasma_fx.disintegrate(r,vapor==2)
			return
		if at.origin.distance_to(pos)<35:play_clip("foot",at.origin,false,-1,.57)
	fold_jaw(r)
	if marks==null:marks=IMPACT.recent(wounds)
	r.get_node("Cinder").set_hits(marks)
	var rag=preload("res://scripts/raptors/fall.gd").new()
	add_child(rag)
	if vel!=null:
		rag.setup(r,valley,vel)
		# Only the residual impulse survives into the fall. Delayed bleeding
		# must never replay an old shot.
		var momentum=Vector3.ZERO
		for w in wounds:
			if cause=="Blood loss" or w.age>=.16 or not w.has("contact"):continue
			var c=w.contact
			var impact=c[2]*(1.-w.age/.16)
			momentum+=impact
			rag.strike(c[0],c[1],impact)
		if cause!="Blood loss":rag.shove(momentum)
	else:rag.set_physics_process(false)
	remains.append({serial=serial,marks=marks,model=r,rag=rag,wounds=wounds,cause=cause,ttl=ttl,index=index})
func bleed(d,dt):
	if d.wounds.is_empty():return
	var killer=blood_loss(d,dt)
	if d.hp<=0:die(d,killer,"Blood loss")

func bleed_hunter(u,dt):
	if u.hp<=0 or u.wounds.is_empty():return
	blood_loss(u,dt)
	if u.hp<=0:down_hunter(u,Vector3.ZERO,"Blood loss")

func blood_loss(d,dt):
	var worst=0.
	var flow=0.
	var weighted_side=0.
	var killer=0
	for w in d.wounds:
		w.age+=dt
		if w.has("burn_radius"):continue
		var rate=w.bleed
		if w.organs.is_empty():rate*=1.-smoothstep(3.,14.,w.age)
		var lost=minf(d.hp,rate*dt)
		if w.get("bleed_limit",-1.)>=0.:
			lost=minf(lost,maxf(0.,w.bleed_limit-w.lost))
			if lost<=0.:continue
		var external=.56 if not w.organs.is_empty() else 1.
		if w.exit:external+=.32
		if "Heart" in w.organs:external=.88
		if w.parts.any(func(region):return region.begins_with("Thigh") or region.begins_with("Shin")):external*=1.23
		flow+=lost*external
		weighted_side+=w.entry.x*lost*external
		w.lost+=lost
		d.hp-=lost
		if rate>worst:
			worst=rate
			killer=w.owner
	d.bleeding=flow>.001*dt
	if flow>0.:trails.bleed_mark(d,flow/dt,weighted_side/flow,dt,elapsed)
	return killer
func _ready():
	get_tree().auto_accept_quit=true
	# Retain the scene across exits, including a local build replacement.
	if not get_tree().has_meta("lobby_scene"):
		get_tree().set_meta("lobby_scene",load("res://hunt.tscn"))
	menu_scene=get_tree().get_meta("lobby_scene")
	add_child(valley)
	valley.setup()
	add_child(trails)
	trails.setup(valley)
	add_child(foot_spray)
	add_child(debris)
	debris.setup(valley)
	add_child(cam)
	cam.near=.025
	cam.add_child(scanner)
	scanner.arms=handling.arms
	scanner.setup(valley,trails)
	trails.scanner=scanner
	cam.position=valley.ground(0,15.7)+UP*1.20
	cam.fov=54.
	cam.rotation.x=.012
	prepare_weapons()
	gun.hide()
	# Grade the world before drawing the HUD, map, sights and examination.
	var finish_layer=CanvasLayer.new()
	add_child(finish_layer)
	var grade=ColorRect.new()
	finish_layer.add_child(grade)
	grade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade.material=ShaderMaterial.new()
	grade.material.shader=preload("res://shaders/grade.gdshader")
	ui.layer=2
	add_child(ui)
	ui.add_child(perimeter)
	perimeter.warm_shaders(valley)
	overlay.game=self
	debug_panel.setup(self)
	ui.add_child(damage)
	damage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	damage.color=Color(1,.07,.02,0)
	ui.add_child(hud_bg)
	hud_bg.position=Vector2(28,573)
	hud_bg.color=Color("0b171be0")
	hud_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud=label(ui,"",45,584,17)
	hud.add_theme_color_override("font_color",Color("f6e9cf"))
	center=label(ui,"",0,343,24)
	center.size.x=1280
	center.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(menu)
	lobby()
	ui.add_child(glass)
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter=Control.MOUSE_FILTER_IGNORE
	glass.material=ShaderMaterial.new()
	glass.material.shader=preload("res://shaders/glasses.gdshader")
	glass.hide()
	ui.add_child(optic)
	optic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	optic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	optic.material=ShaderMaterial.new()
	optic.material.shader=preload("res://weapons/scope.gdshader")
	optic.hide()
	ui.add_child(overlay)
	ui.add_child(chat)
	var voice=preload("res://scripts/proximity_chat.gd").new()
	voice.name="Voice"
	voice.mic_settings=mic_settings
	add_child(voice)
	cue_rng.randomize()
	wind.bus=&"World"
	birds.bus=&"World"
	add_child(wind)
	var sound=preload("res://audio/ambient/forest.wav")
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=int(sound.get_length()*sound.mix_rate)
	wind.stream=sound
	wind.volume_db=14
	if DisplayServer.get_name()!="headless":wind.play()
	add_child(birds)
	var field=preload("res://audio/ambient/valley.wav")
	field.loop_mode=AudioStreamWAV.LOOP_FORWARD
	field.loop_end=int(field.get_length()*field.mix_rate)
	birds.stream=field
	birds.volume_db=-3.
	if DisplayServer.get_name()!="headless":birds.play(randf_range(0.,42.))
	multiplayer.server_relay=false
	multiplayer.auth_timeout=5.0
	multiplayer.auth_callback=receive_version
	multiplayer.peer_authenticating.connect(check_version)
	multiplayer.peer_authentication_failed.connect(version_check_failed)
	multiplayer.peer_connected.connect(connected)
	multiplayer.peer_disconnected.connect(func(id):players.erase(id);route_clients.erase(id);awaiting_replay.erase(id))
	multiplayer.server_disconnected.connect(func():
		if not playing and connect_button.disabled:
			cancel_join.call_deferred(multiplayer.multiplayer_peer)
		else:leave()
	)
	multiplayer.connection_failed.connect(func():cancel_join.call_deferred(multiplayer.multiplayer_peer))
	spawn_pack()
	anatomy.prepare(models[0])
	cam.add_child(mist)
	mist.update(valley)
	ui.add_child(debug_panel)
	ui.add_child(exam)
	exam.setup(self)
	pack[0].p=valley.floor_at(Vector3(2.28,0,11.7))
	pack[0].a=2.025
	if multiplayer.multiplayer_peer is InvitePeer:
		watch_invite(multiplayer.multiplayer_peer)
	if get_tree().has_meta("replay_map"):
		var reserve=get_tree().get_meta("replay_map")
		get_tree().remove_meta("replay_map")
		# The network session outlives the scene. Poll only with a live RPC target.
		get_tree().multiplayer_poll=true
		if multiplayer.is_server():
			# Reuse the existing peer. Only the hunt state is new.
			friendly_fire=get_tree().get_meta("replay_friendly_fire",false)
			get_tree().remove_meta("replay_friendly_fire")
			start(0,reserve)
			for peer in multiplayer.get_peers():
				awaiting_replay[peer]=true
				offer_replay.rpc_id(peer)
		else:
			menu.hide()
			center.text="Starting hunt…"
			replay_ready.rpc_id(1)
		return
	if get_tree().has_meta("invite_end"):
		show_section(join_panel)
		join_status.text=get_tree().get_meta("invite_end")
		get_tree().remove_meta("invite_end")
	if get_tree().has_meta("started"):return
	get_tree().set_meta("started",true)
	if "range" in args:start_range()
	elif "host" in args:
		lan_only.button_pressed=true
		friendly_fire_option.button_pressed="friendly_fire" in args
		start(1,launch_reserve())
	elif "join" in args:
		ip.text="127.0.0.1"
		start(2)
	elif "solo" in args:start(0,launch_reserve())
func raptor(parent:Node3D,live=false):
	var r=R.instantiate()
	parent.add_child(r)
	var rig=preload("res://scripts/raptors/cinder.gd").new()
	rig.attach(r,valley.reserve)
	if not live:rig.set_dead()
	return r

var territories=preload("res://scripts/raptors/territories.gd").new()
func spawn_pack():
	# The lobby and range need models but no live feeding sites.
	dens.resize(24)
	territories.feeding.resize(24)
	territories.feeding.fill(Vector3.ZERO)
	for i in 24:
		models.append(raptor(self,true))
		pack.append(beast(i))
# Six hunting pairs share feeding grounds. Other raptors roam independently.
var dens=PackedVector2Array()
@rpc("authority","call_remote","unreliable")
func herd_clock(seconds:float):
	if valley.reserve==valley.FRONTIER and valley.district:
		valley.district.herd_time=seconds

var wildlife
var snow_tracks
@rpc("authority","call_remote","unreliable_ordered",2)
func fauna_frame(data:PackedFloat32Array):
	if wildlife:wildlife.receive(data)

@rpc("authority","call_remote","reliable")
func wildlife_fall(id,k,at,rotations,velocity,shot,offset,vapor=0,marks=[]):
	if not wildlife or wildlife.lost.has(id):return
	if not wildlife.animals.has(id):
		# A reliable kill can arrive after an empty wildlife snapshot.
		# Keep the temporary rig through one draw so its skin is ready.
		wildlife.spawn(id,k,at.origin)
		if vapor and DisplayServer.get_name()!="headless":
			var temp=wildlife.animals[id]
			wildlife.animals.erase(id)
			wildlife.lost[id]=true
			scanner.contacts.erase(Vector2i(1,id))
			temp.node.transform=at
			temp.node.hide()
			wildlife.apply_pose(temp.rig,rotations)
			await RenderingServer.frame_post_draw
			if is_instance_valid(temp.node):
				plasma_fx.disintegrate(temp.node,vapor==2)
				temp.node.queue_free()
			return
	var a=wildlife.animals[id]
	a.node.transform=at
	a.velocity=velocity
	wildlife.apply_pose(a.rig,rotations)
	finish_wildlife(id,shot,offset,vapor,marks)

func finish_wildlife(id,shot,offset,vapor,marks):
	scanner.contacts.erase(Vector2i(1,id))
	if vapor:plasma_fx.disintegrate(wildlife.animals[id].node,vapor==2)
	wildlife.strike(id,shot,offset,vapor!=0,marks)

@rpc("authority","call_remote","reliable")
func wildlife_rest(id,at,rotations):
	if not wildlife or not wildlife.remains.has(id):return
	var rag=wildlife.remains[id]
	rag.freeze_pose()
	rag.model.transform=at
	wildlife.apply_pose(rag.rig,rotations)

func send_rest(id,at,rotations):
	guest_event(wildlife_rest,id,at,rotations)

func set_reserve(index,anchors):
	valley.load_ground(index)
	if basin_audio and (basin_audio.volcanic!=(index==valley.ASHLANDS) or basin_audio.frozen!=(index==valley.FRONTIER)) and valley.district:
		basin_audio.queue_free()
		basin_audio=null
	if valley.district and not basin_audio:
		basin_audio=preload("res://scripts/world/basin_audio.gd").new()
		basin_audio.frozen=index==valley.FRONTIER
		basin_audio.volcanic=index==valley.ASHLANDS
		add_child(basin_audio)
	elif not valley.district and basin_audio:
		basin_audio.queue_free()
		basin_audio=null
		if DisplayServer.get_name()!="headless":
			wind.play()
			birds.play()
	if snow_tracks:
		snow_tracks.queue_free()
		snow_tracks=null
	if index==valley.FRONTIER:
		# Do not carry the menu forest ambience into the winter clearing.
		wind.stop()
		birds.stop()
		snow_tracks=preload("res://scripts/world/snow_tracks.gd").new()
		add_child(snow_tracks)
	if wildlife:
		wildlife.queue_free()
		wildlife=null
	if valley.district and not wildlife:
		wildlife=preload("res://scripts/world/fauna.gd").new()
		add_child(wildlife)
		wildlife.setup(valley)
		wildlife.resting.connect(send_rest)
		wildlife.wading.connect(runner_step)
	dens=anchors
	pack.resize(dens.size())
	for i in range(dens.size(),models.size()):models[i].hide()
	var surface=trails.multimesh.mesh.material
	surface.set_shader_parameter("relief",valley.relief)
	surface.set_shader_parameter("cell_size",valley.CELL)
	surface.set_shader_parameter("is_frozen",valley.reserve==valley.FRONTIER)
	territories.setup(valley,dens)
	for i in pack.size():
		models[i].get_node("Cinder").apply_coat(valley.reserve)
		pack[i]=beast(i)

func beast(i):
	var anchor=dens[i]
	var feed=territories.feeding[i]
	if feed.is_finite() and (i>=valley.paired or not valley.accessible(valley.ground(anchor.x,anchor.y))):
		anchor=Vector2(feed.x,feed.z)
	var p=feed
	for j in 80:
		var radius=(16. if i<valley.paired else 63.)+max(0,j-22)*6.
		p=valley.walk(Vector3(anchor.x,0,anchor.y)+Vector3.FORWARD.rotated(UP,randf()*TAU)*randf_range(3,radius))
		if j<22 and feed.is_finite() and absf(p.y-feed.y)>24.:continue
		if p.y>20.34 and valley.accessible(p) and players.values().all(func(u):return u.p.distance_to(p)>valley.sight+10.):break
		p=feed
	return {activity=0,p=p,waypoint=p,steering=Vector3.ZERO,home=p,a=randf()*TAU,hp=100,wounds=[],mobility=1.,goal=p,mem=0.,speed=0.,cool=0.,charge=0.,side=1 if i%2 else -1,arc=randf_range(.075,.155),steer=0.,phase=0.,dead=0.,cry=0.,id=i,partner=(i^1) if i<valley.paired else -1,prey=0,life=0,fury=0.,lunge=0.,reaction=0.,stun=0.,avoid=0.,veer=1,traces={},look=0.,pause9=0.,track=Vector3.ZERO,fresh=0.,attack=-1,check=0.,commit=0.,hunt=TACTICS.new(),print_step=0,last_print=Vector3.INF,print_gap=0.,last_drop=Vector3.INF,drop_gap=0.,drip=.16,since_drop=1.,sneak=0.,flinch=Vector3.ZERO,flinch_time=0.}
var survey=preload("res://scripts/world/survey.gd").new()
@rpc("authority","call_remote","reliable")
func initial_survey(index:int,anchors:PackedVector2Array,points:PackedVector3Array,prints:PackedFloat32Array,owners:PackedInt32Array):
	if not valley.RESERVES.has(index):return
	if owners.size()!=points.size() or not trails.survey_marks.is_empty() or points.size()!=anchors.size() or anchors.size()!=valley.SETTINGS.get(index,[2000.,24,12])[1]:return
	if not multiplayer.is_server():set_reserve(index,anchors)
	survey.points=points
	survey.prints=prints
	sightings.load_survey(points,owners)
	trails.owners=owners.duplicate()
	trails.load_survey(prints)
	territories.place_remains(points)
func launch_reserve():
	for arg in args:
		if arg.begins_with("map="):
			var id=int(arg.trim_prefix("map="))
			if valley.RESERVES.has(id):return id
	return 0

func start_range():
	if playing:return
	connected(1)
	begin()
	practice=preload("res://scripts/ui/range.gd").new()
	ui.add_child(practice)
	practice.setup(self)
	draw_gear(1,0)

func watch_invite(net):
	net.failed.connect(invite_failed)
	if multiplayer.is_server():
		net.invite_ready.connect(show_invite)
		if net.is_ready():show_invite(net.code)
		else:update_invite("Connecting…")

func update_invite(text):
	for button in invite_buttons:
		button.visible=true
		button.disabled=invite_code.is_empty()
		button.text=text

func show_invite(value):
	invite_code=value
	update_invite("INVITE    %s      •      Copy code" % value)
	invite_notice.text="INVITE    %s      •      Esc for menu" % value
	notice_timer.start(9.)

func copy_invite():
	if invite_code.is_empty():return
	DisplayServer.clipboard_set(invite_code)
	update_invite("INVITE    %s      •      Copied" % invite_code)
	copy_timer.start(1.4)

func invite_failed(reason):
	if multiplayer.is_server():
		invite_code=""
		update_invite(reason)
		invite_notice.text=reason
		copy_timer.stop()
		notice_timer.start(7.)
	else:
		join_failure=reason
		if playing:get_tree().set_meta("invite_end",reason)

func start(mode,index=0):
	if playing or (mode==2 and connect_button.disabled):return
	if mode!=0:
		var net
		var err
		var address=ip.text.strip_edges()
		join_failure=""
		if (mode==1 and lan_only.button_pressed) or (mode==2 and address.is_valid_ip_address()):
			net=ENetMultiplayerPeer.new()
			err=net.create_server(PORT,3) if mode==1 else net.create_client(address,PORT)
		else:
			if mode==2 and not InvitePeer.valid_code(address.to_upper()):
				join_status.text="Enter a six-character code or local IP."
				ip.grab_focus()
				return
			net=InvitePeer.new()
			err=net.host(relay_url()) if mode==1 else net.join(relay_url(),address)
		if err!=OK:
			if mode==2:join_status.text=error_string(err)
			else:info.text=error_string(err)
			return
		multiplayer.multiplayer_peer=net
		if net is InvitePeer:watch_invite(net)
		if mode==2:
			set_connecting(true)
			join_status.text="Connecting…"
			return
		friendly_fire=friendly_fire_option.button_pressed
	valley.load_ground(index)
	set_reserve(index,territories.roll_dens(valley))
	survey.build(pack,valley,tracking,territories.feeding)
	initial_survey(index,dens,survey.points,survey.prints,PackedInt32Array(range(pack.size())))
	connected(1)
	begin()
func connected(id):
	if multiplayer.is_server():
		if players.has(id):return
		var outfit=free_outfit()
		if outfit<0:return
		hunter_reports.erase(id)
		hunter_marks.erase(id)
		players[id]={outfit=outfit,p=spawn_point(),a=0.,hp=100.,wounds=[],mobility=1.,drip=.16,since_drop=1.,last_drop=Vector3.INF,drop_gap=0.,score=0,gear=0,slot=0,reserve=stock(),ammo=weapons[0].fresh_ammo(),cd=0.,reload=0.,death_impulse=Vector3.ZERO,life=0,noise=0.,low=false,stamp=Time.get_ticks_msec()}
		print("Hunter count ",players.size())
		if id!=1:
			initial_survey.rpc_id(id,valley.reserve,dens,survey.points,survey.prints,trails.owners)
			send_history(id)
			for d in pack:
				if d.hp>0 and d.wounds:surface_hits.rpc_id(id,d.id,false,IMPACT.recent(d.wounds))
			for peer in hunter_marks:
				if players.has(peer):surface_hits.rpc_id(id,peer,true,hunter_marks[peer])
			for peer in hunter_reports:
				if players.has(peer):hunter_report.rpc_id(id,peer,hunter_reports[peer])
			for body in remains:
				var pose={}
				for part in body.model.get_children():pose[str(part.name)]=part.transform
				fallen.rpc_id(id,body.index,body.model.transform,pose,null,body.serial,body.wounds,body.cause,body.ttl,0,body.marks)
func begin():
	rim.hide()
	cam.rotation=Vector3.ZERO
	cam.fov=74.
	menu.hide()
	playing=true
	gun.show()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
@rpc("any_peer","reliable")
func depart():
	players.erase(multiplayer.get_remote_sender_id())
var awaiting_replay={}
var replay_offered=false
var replay_requested=false

# Connected guests on the previous death screen have no player in this hunt.
# Keep the single broadcast path when everyone has joined.
func hunt_event(action:Callable,...args:Array):
	if awaiting_replay.is_empty():
		rpc.callv([action.get_method()]+args)
	else:
		action.callv(args)
		send_active(action,args)

func guest_event(action:Callable,...args:Array):
	if awaiting_replay.is_empty():
		rpc.callv([action.get_method()]+args)
	else:
		send_active(action,args)

func send_active(action:Callable,args:Array):
	for peer in multiplayer.get_peers():
		if players.has(peer):rpc_id.callv([peer,action.get_method()]+args)

func hunt_again():
	if closing or replay_requested:return
	if multiplayer.is_server():
		if not players.has(1) or players.values().any(func(u):return u.hp>0):return
		reload_hunt()
	elif replay_offered:
		reload_hunt()
	elif death_menu.visible:
		replay_requested=true
		again_button.disabled=true
		again_button.hide()
		death_title.text="WAITING FOR HOST"

@rpc("authority","reliable")
func offer_replay():
	if closing:return
	replay_offered=true
	perimeter.stop_audio()
	perimeter.hide()
	inspect_button.hide()
	if exam.visible:close_exam()
	if replay_requested:
		reload_hunt()
		return
	# The last death snapshot can arrive after the reliable offer on LAN.
	death_title.text="NEW HUNT READY"
	again_button.show()
	ui.move_child(death_menu,-1)
	death_menu.show()
	pause_menu.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func reload_hunt():
	if closing:return
	closing=true
	again_button.disabled=true
	get_tree().set_meta("replay_map",valley.reserve)
	if multiplayer.is_server():get_tree().set_meta("replay_friendly_fire",friendly_fire)
	get_tree().paused=false
	return_to_menu.call_deferred()

@rpc("any_peer","reliable")
func replay_ready():
	if not multiplayer.is_server():return
	var peer=multiplayer.get_remote_sender_id()
	if awaiting_replay.erase(peer):connected(peer)

func leave():
	if closing:return
	get_tree().paused=false
	closing=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if multiplayer.multiplayer_peer is InvitePeer:multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	return_to_menu.call_deferred()
func return_to_menu():
	if not is_inside_tree():return
	# change_scene_to_packed removes the old node before the new one is ready.
	# Keep incoming packets queued in the peer across that gap.
	if get_tree().has_meta("replay_map"):get_tree().multiplayer_poll=false
	if not menu_scene or get_tree().change_scene_to_packed(menu_scene)!=OK:
		get_tree().multiplayer_poll=true
		quit_game()
# 0 empty hands, 1 carbine, 2 field glasses
var glass=ColorRect.new()
var gear=0
var previous_gear=0
var raised=0.
var zoom=4
var range_m=0
var slot=0
var auto_wait=0.
var pending_gear=-1
var pending_slot=-1
var preview=-1
var consumed_click=false
var consumed_aim=false
var crouched=false
var handset=preload("res://scripts/ui/field_radio.gd").new()
var radio_held=false
var radio_on:bool:
	get:
		var me=players.get(multiplayer.get_unique_id())
		return me!=null and me.hp>0 and me.get("radio",false)

func toggle_radio():
	if not radio_held or not playing or closing:return
	var me=players.get(multiplayer.get_unique_id())
	if not me or me.hp<=0:return
	if multiplayer.is_server():switch_radio(1,me.life)
	else:radio_request.rpc_id(1,me.life)

@rpc("any_peer","reliable")
func radio_request(life:int):
	if multiplayer.is_server():switch_radio(multiplayer.get_remote_sender_id(),life)

const STATIC_RANGE=18.
func switch_radio(id,life):
	var u=players.get(id)
	if not u or u.hp<=0 or restrained(u) or u.life!=life or u.gear!=0 or elapsed<u.get("switch_ready",0.):return
	u.switch_ready=elapsed+.16
	u.radio=not u.get("radio",false)
	u.switch_noise={origin=u.p,until=elapsed+.24,life=life,listeners={},radius=STATIC_RANGE}
	hunt_event(radio_static,id,u.p,u.radio)

@rpc("authority","call_local","reliable")
func radio_static(id:int,source:Vector3,on:bool):
	var own=id==multiplayer.get_unique_id()
	if own or pos.distance_to(source)<=STATIC_RANGE:
		sample_sound(preload("res://audio/radio_switch.wav"),source,own,-8.,1.1 if on else .91,STATIC_RANGE,false,true)

func item_count():
	return weapons.size()+(1 if practice else 3)

func selected_item():
	if caller_open:return weapons.size()+1
	if preview>=0 and elapsed<overlay.inventory_until:return preview
	if radio_held:return weapons.size()+2
	var mode=pending_gear if pending_gear>=0 else gear
	if mode==2:return weapons.size()
	if mode==0:return -1
	return pending_slot if pending_gear>=0 else slot

func cycle_item(step):
	var current=selected_item()
	preview=posmod(current+step,item_count()) if current>=0 else (0 if step>0 else item_count()-1)
	overlay.inventory_until=elapsed+2.
	hold_charge(false)
	sample_sound(preload("res://audio/scroll.wav"),pos,true,-10.,1.+preview*.025)

func choose_item(index,toggle=true):
	if index<0 or index>=item_count():return
	if index==weapons.size()+2:
		if caller_open:stow_caller(false)
		var stow=toggle and radio_held
		equip(0)
		radio_held=not stow
		tracking.reading=null
		return
	if index==weapons.size()+1:
		radio_held=false
		if caller_open:
			stow_caller()
			return
		hold_charge(false)
		scanner.dismiss()
		tracking.reading=null
		pending_gear=-1
		caller_previous=gear
		draw_gear(0,slot)
		device.press_time=0.
		device.scroll_time=0.
		caller_open=true
		sample_sound(preload("res://audio/equip.wav"),pos,true,-10.,1.)
		preview=-1
		overlay.inventory_until=0.
		return
	if caller_open:stow_caller(false)
	preview=-1
	if toggle and selected_item()==index:
		equip((previous_gear if gear==2 else gear) if index==weapons.size() else 0)
	elif index==weapons.size():equip(2)
	else:equip(1,index)

func equip(next:int,index:int=-1):
	radio_held=false
	preview=-1
	overlay.inventory_until=elapsed+1.5
	sample_sound(preload("res://audio/equip.wav"),pos,true,-8.,1.)
	pending_gear=-1
	hold_charge(false)
	scanner.dismiss()
	if index<0:index=slot
	if index>=weapons.size():return
	if gear==next and index==slot:return
	if gear==1 and raised>.04:
		reload_buffer=false
		pending_gear=next
		pending_slot=index
		return
	draw_gear(next,index)
func draw_gear(next,index):
	if index<0:index=slot
	if index>=weapons.size() or (gear==next and slot==index):return
	if next==2:previous_gear=gear
	if slot!=index:
		slot=index
		load_view(weapons[index])
	shell_count=0
	gear=next
	handling.reset()
	shown_reload=0.
	cancel_foley(multiplayer.get_unique_id())
	reload_buffer=false
	raised=0.
	aim=0.
	auto_wait=0.
	gun.hide()
	if multiplayer.is_server():set_gear(1,next,index)
	else:change_gear.rpc_id(1,next,index)
	sample_sound(weapon.mechanism,pos,true,-20,(.72 if next==1 else .56)/weapon.inertia())
@rpc("any_peer","reliable")
func change_gear(next:int,index:int):
	set_gear(multiplayer.get_remote_sender_id(),next,index)
func stock():
	var counts=[]
	for profile in weapons:counts.append(profile.fresh_ammo())
	return counts
func set_gear(id,next,index):
	if not players.has(id) or next<0 or next>2 or index<0 or index>=weapons.size():return
	var u=players[id]
	if u.hp<=0 or restrained(u) or (u.gear==next and index==u.slot):return
	if u.has("actions") and u.actions.has(u.slot):
		if u.actions[u.slot].started>=0.:set_charge(id,u.slot,false)
		u.actions[u.slot].cancel()
	u.reserve[u.slot]=u.ammo
	u.slot=index
	u.ammo=u.reserve[index]
	u.gear=next
	u.calling=false
	u.radio_held=false
	u.reload=0.
	if next==1:u.cd=max(weapons[index].draw_time(),u.cd)
func measure():
	var dir=-cam.global_basis.z
	var limit=valley.sight
	for d in pack:
		if d.hp<=0 or d.p.distance_to(pos)>minf(limit+2.,valley.spot_limit(pos,d.p)):continue
		for q in [d.p+UP*1.44,d.p+Vector3(0,2.09,-1.8).rotated(UP,d.a)]:
			var along=(q-cam.position).dot(dir)
			if along>0 and along<limit and q.distance_to(cam.position+dir*along)<.75 and not valley.screened(cam.position,q):limit=along
	var start=cam.position
	for i in range(1,ceili(limit)+1):
		var point=cam.position+dir*minf(i,limit)
		if point.y<=valley.h(point.x,point.z) or not valley.clear_line(start,point):return i
		start=point
	return roundi(limit) if limit<valley.sight else 0
var chat=preload("res://scripts/ui/hunt_chat.gd").new()
const SpeechBubble=preload("res://scripts/ui/speech_bubble.gd")

@rpc("any_peer","reliable")
func request_chat(body:String):
	if multiplayer.is_server():publish_chat(multiplayer.get_remote_sender_id(),body)

func publish_chat(id:int,body:String):
	var sender=players.get(id)
	if not sender or sender.hp<=0 or body.length()>chat.LIMIT:return
	body=body.strip_escapes().strip_edges()
	if body.is_empty() or elapsed<sender.get("next_chat",0.):return
	sender.next_chat=elapsed+.4
	hunt_event(receive_chat,id,sender.outfit,body)

@rpc("authority","call_local","reliable")
func receive_chat(id:int,outfit:int,body:String):
	if not playing or closing or replay_offered:return
	var local=id==multiplayer.get_unique_id()
	chat.post("You" if local else HUNTER.NAMES[outfit],body)
	sample_sound(preload("res://audio/chat_pop.wav"),pos,true,-12.,1.)
	if local or not others.has(id):return
	var hunter=others[id]
	var bubble=hunter.get_node_or_null("SpeechBubble")
	if not bubble:
		bubble=SpeechBubble.new()
		bubble.name="SpeechBubble"
		hunter.add_child(bubble)
	bubble.show_message(body)

func chat_input(event):
	var enter=event is InputEventKey and event.keycode in [KEY_ENTER,KEY_KP_ENTER]
	if chat.entry.visible:
		if event is InputEventMouse or (event is InputEventKey and event.keycode==KEY_TAB):
			get_viewport().set_input_as_handled()
		elif enter or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				var body=chat.entry.text.strip_edges()
				chat.close()
				if enter and not body.is_empty():
					if multiplayer.is_server():publish_chat(1,body)
					else:request_chat.rpc_id(1,body)
		return true
	if not enter or not event.pressed or event.echo or caller_open or debug_panel.opened or overlay.opened:return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:return false
	get_viewport().set_input_as_handled()
	hold_charge(false)
	scanner.lower()
	preview=-1
	overlay.inventory_until=0.
	chat.open()
	return true

func _input(event):
	if event is InputEventKey and event.pressed and event.keycode==KEY_Q and event.meta_pressed:
		quit_game()
		return
	if not playing and event.is_action_pressed("ui_cancel") and not commands.visible:back()
	if pause_menu.visible:return
	if not playing or closing or replay_offered:return
	if event is InputEventKey and event.keycode==KEY_T and not event.pressed:scanner.lower()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		consumed_click=false
	var me=players.get(multiplayer.get_unique_id())
	if exam.visible:
		if event is InputEventKey and event.echo:return
		exam.handle(event)
		return
	if me and me.hp<=0:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:inspect_own_wounds()
		return
	if me and chat_input(event):return
	if me and restrained(me):return
	if debug_panel.handle(event):
		if debug_panel.opened and caller_open:stow_caller()
		return
	if caller_open:
		if event.is_action_pressed("ui_cancel"):
			stow_caller()
			return
		if event is InputEventMouseButton:
			if event.pressed:
				match event.button_index:
					MOUSE_BUTTON_WHEEL_UP:device.cycle(-1)
					MOUSE_BUTTON_WHEEL_DOWN:device.cycle(1)
					MOUSE_BUTTON_LEFT:
						consumed_click=true
						sound_caller(me)
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
				sound_caller(me)
				return
			if event.keycode in [KEY_M,KEY_T,KEY_E]:
				stow_caller()
			elif event.keycode==KEY_0:
				stow_caller(false)
	if practice:
		if event is InputEventKey and event.keycode==KEY_M:return
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and practice.handle(event):return
	if nearest and not overlay.opened and last_hp>0 and event is InputEventKey and event.keycode==KEY_E and event.pressed and not event.echo:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		exam.open(nearest)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_M:
		toggle_map(not overlay.opened)
		return
	if overlay.opened:
		if event.is_action_pressed("ui_cancel"):toggle_map(false)
		elif event is InputEventKey and event.keycode in [KEY_C,KEY_CTRL,KEY_SHIFT,KEY_SPACE]:
			hunt_input(event)
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			map_click(event.position)
		return
	if event.is_action_pressed("ui_cancel"):
		hold_charge(false)
		scanner.lower()
		preview=-1
		overlay.inventory_until=0.
		pause_menu.open()
		return
	if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
	hunt_input(event)

# Ground position stays on the traversable surface. The host integrates lift.
var local_jump={}
var landing_dip=0.
func start_jump(state):
	if state.has("rise"):return false
	state.rise=4.65
	state.lift=0.
	return true

@rpc("any_peer","reliable")
func jump_request(life:int):
	if not multiplayer.is_server():return
	var u=players.get(multiplayer.get_remote_sender_id())
	if u and u.hp>0 and not restrained(u) and u.life==life:start_jump(u)

func jump_tick(state,ground,dt):
	if not state.has("rise"):return false
	var dy=state.rise*dt-7.5*dt*dt
	state.rise-=15.*dt
	var head=ground+UP*(1.77+state.lift)
	if dy>0. and valley.district and valley.district.blocked(head,head+UP*dy):
		state.rise=0.
		dy=0.
	state.lift+=dy
	if state.lift>0. or state.rise>0.:return false
	state.erase("rise")
	state.lift=0.
	return true

func reset_jump(u):
	u.erase("rise")
	u.lift=0.
	if u==players.get(multiplayer.get_unique_id()):
		local_jump.clear()
		landing_dip=0.

func sprint_allowed():
	# Shift steadies a weapon while aiming.
	return gear!=2 and (consumed_aim or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))

func hunt_input(event):
	if event is InputEventKey and event.pressed and not event.echo and last_hp>0:
		if event.keycode==KEY_SPACE or (event.keycode==KEY_SHIFT and sprint_allowed()):
			crouched=false
			tracking.reading=null
			if event.keycode==KEY_SHIFT:return
			var u=players.get(multiplayer.get_unique_id())
			if u and u.hp>0:
				var state=u if multiplayer.is_server() else local_jump
				if start_jump(state) and not multiplayer.is_server():jump_request.rpc_id(1,u.life)
			return
		if event.keycode==KEY_C or (event.keycode==KEY_CTRL and not OS.has_feature("macos")):
			crouched=not crouched
			return
		if event.keycode==KEY_CTRL and OS.has_feature("macos"):
			overlay.notice="Press C to toggle crouch"
			overlay.timeout=elapsed+1.8
			return
		if event.keycode==KEY_E and tracking.candidate!=null and not nearest:
			tracking.reading=tracking.candidate
			return
		if event.keycode==KEY_T:
			radio_held=false
			hold_charge(false)
			if nearest:overlay.notice="Press E to examine this kill"
			elif gear==2 or aim>.25:overlay.notice="Lower optics to track"
			else:
				if scanner.pulse(self):
					debug_panel.contact_noise(pos,SCAN_HEARING,3)
					if multiplayer.is_server():record_scan(1,players[1].life,scanner.last_burst)
					else:report_scan.rpc_id(1,epoch,scanner.last_burst)
				return
			overlay.timeout=elapsed+1.8
			return
		if event.keycode==KEY_X:
			scanner.dismiss()
			tracking.first_print=null
			tracking.bearing=null
			overlay.notice="Bearing cleared"
			overlay.timeout=elapsed+1.
			return
		if event.keycode>=KEY_1 and event.keycode<=KEY_9:
			choose_item(event.keycode-KEY_1)
		if event.keycode==KEY_Z and not practice:choose_item(weapons.size()+2)
		if event.keycode==KEY_B:choose_item(weapons.size())
		if event.keycode==KEY_0:equip(0)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		consumed_aim=event.pressed and preview>=0 and elapsed<overlay.inventory_until
		if consumed_aim:
			preview=-1
			overlay.inventory_until=0.
			return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if gear==2 or pending_gear==2:
				overlay.inventory_until=0.
				zoom=clampi(zoom-step,3,8)
			elif gear==1 and (aim>0. or (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
				return
			else:cycle_item(step)
			return
		if event.button_index==MOUSE_BUTTON_LEFT and preview>=0 and elapsed<overlay.inventory_until:
			consumed_click=true
			choose_item(preview,false)
			return
		if radio_held and event.button_index==MOUSE_BUTTON_LEFT:
			consumed_click=true
			toggle_radio()
			return
	if event is InputEventMouseMotion:
		var speed=.0023*cam.fov/74.
		var delta=event.relative*Vector2(speed,-speed)
		turn_view(delta)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if gear==1 and weapon.charge_profile:
			if event.pressed:hold_charge(true)
			elif holding_since>=0.:
				holding_since=-1.
				charge_level=0.
				request(false)
		elif event.pressed:request(false)
	if event is InputEventKey and event.pressed and event.keycode==KEY_R:request(true)
func turn_view(delta:Vector2):
	yaw-=delta.x
	pitch=clampf(pitch+delta.y,-1.38,1.38)
var reload_buffer=false
func request(reload):
	if reload:hold_charge(false)
	if scanner.lift>.08:
		scanner.dismiss()
		return
	if pending_gear>=0 or gear!=1 or raised<1. or tracking.reading!=null:return
	if reload and bolt_timer>0.:
		reload_buffer=true
		return
	if not reload and players.has(multiplayer.get_unique_id()) and not weapon.single_load and players[multiplayer.get_unique_id()].reload>0:return
	if not reload and weapon.automatic:
		if auto_wait>0:return
		auto_wait=weapon.interval
	var accuracy=smoothstep(.24,1.,aim)
	var spread=lerpf(weapon.hip_spread*(1.+moving),weapon.sight_spread+moving*.006,accuracy)
	spread*=1.+.55*handling.running*(1.-aim)+.39*response.shake
	if players.has(multiplayer.get_unique_id()) and players[multiplayer.get_unique_id()].low:spread*=.82
	# Spread is centered on the view, independent of the weapon animation.
	var error=Vector2.RIGHT.rotated(randf()*TAU)*sqrt(randf())*spread
	var dir=(cam.global_basis*Vector3(error.x,error.y,-1.)).normalized()
	if multiplayer.is_server():fire(1,dir,reload)
	else:trigger.rpc_id(1,dir,reload,slot)
@rpc("any_peer","reliable")
func trigger(dir:Vector3,reload:bool,index:int):
	var id=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and players.has(id) and players[id].slot==index and dir.is_finite() and dir.is_normalized():
		fire(id,dir,reload)

const ACTION_STATE=preload("res://weapons/action_state.gd")
var plasma_fx=preload("res://weapons/plasma_fx.gd").new()
var charge_level=0.
var heat_level=0.
var vent_left=0.
var holding_since=-1.
var windups={}
var peer_windup={}

func action_for(u,index):
	if not u.has("actions"):u.actions={}
	if not u.actions.has(index):u.actions[index]=ACTION_STATE.new()
	return u.actions[index]

func hold_charge(on):
	if on:
		if holding_since>=0. or pending_gear>=0 or gear!=1 or raised<1. or tracking.reading!=null or vent_left>0.:return
		if scanner.lift>.08:
			scanner.dismiss()
			return
		holding_since=elapsed
	else:
		if holding_since<0.:return
		holding_since=-1.
		charge_level=0.
	if multiplayer.is_server():set_charge(1,slot,on)
	else:charge_input.rpc_id(1,slot,on)

@rpc("any_peer","reliable")
func charge_input(index:int,on:bool):
	if multiplayer.is_server():set_charge(multiplayer.get_remote_sender_id(),index,on)

func set_charge(id,index,on):
	var u=players.get(id)
	if not u or u.gear!=1 or u.slot!=index:return
	var w=weapons[index]
	if not w.charge_profile:return
	var state=action_for(u,index)
	if not on:
		if state.sounding:hunt_event(windup_cue,id,index,u.p,false)
		state.sounding=false
		state.started=-1.
		return
	if restrained(u) or state.started>=0. or u.hp<=0 or u.reload>0 or state.vent>0:return
	if u.ammo<w.ammo_cost:
		fire(id,Vector3.FORWARD,true)
		return
	state.sounding=false
	state.started=elapsed

func update_actions(id,u,dt):
	if not u.has("actions"):return
	for index in u.actions:
		var state=u.actions[index]
		var w=weapons[index]
		state.advance(dt,w)
		if u.hp<=0 or u.gear!=1 or u.slot!=index:
			if state.sounding:hunt_event(windup_cue,id,index,u.p,false)
			state.cancel()
			continue
		if state.started>=0. and elapsed-state.started>=minf(.14,w.charge_seconds*.1) and not state.sounding and u.ammo>=w.charge_profile.ammo_cost:
			state.sounding=true
			hunt_event(windup_cue,id,index,u.p,true)
			u.charge_noise={origin=u.p,until=elapsed+w.charge_seconds,life=u.life,listeners={},radius=w.windup_radius}
		if state.pending>0 and u.cd<=0:
			fire(id,state.follow_up(w),false,true)

@rpc("authority","call_local","reliable")
func windup_cue(id,index,p,on):
	if id!=multiplayer.get_unique_id():
		if on:peer_windup[id]=elapsed-minf(.14,weapons[index].charge_seconds*.1)
		else:peer_windup.erase(id)
	if windups.has(id):
		var old=windups[id]
		if is_instance_valid(old):
			old.stop()
			old.queue_free()
		windups.erase(id)
	if not on or DisplayServer.get_name()=="headless":return
	var w=weapons[index]
	if not w.windup:return
	var own=id==multiplayer.get_unique_id()
	var voice=AudioStreamPlayer.new() if own else AudioStreamPlayer3D.new()
	voice.bus=&"World"
	add_child(voice)
	if not own:
		voice.position=p+UP
		voice.max_distance=w.windup_radius
		voice.unit_size=9.
	voice.stream=w.windup
	voice.volume_db=-8.
	voice.pitch_scale=w.windup.get_length()/maxf(.1,w.charge_seconds-.14)
	voice.finished.connect(voice.queue_free)
	windups[id]=voice
	voice.play()

@rpc("authority","call_local","reliable")
func bolt_fx(at:Vector3,velocity:Vector3,charged:bool):
	if DisplayServer.get_name()!="headless":plasma_fx.launch(at,velocity,charged)

@rpc("authority","call_local","reliable")
func bolt_hit(at:Vector3,charged:bool,index:int):
	if DisplayServer.get_name()=="headless":return
	plasma_fx.impact(at,charged)
	if index>=0:plasma_fx.tag(at,index)

@rpc("authority","call_local","reliable")
func heat_sync(id,index,p,heat,vent):
	if vent>0.:sample_sound(weapons[index].vent_sound,p,id==multiplayer.get_unique_id(),-6.,1.,34.)
	if id==multiplayer.get_unique_id() and not multiplayer.is_server():
		var state=local_heat(index)
		state.heat=heat
		state.vent=vent

var remote_heat={}
func local_heat(index):
	if not remote_heat.has(index):remote_heat[index]=ACTION_STATE.new()
	return remote_heat[index]

func update_charge_ui(u,live,dt):
	if holding_since>=0. and (not live or gear!=1 or pending_gear>=0 or scanner.lift>.08 or tracking.reading!=null or u.reload>0):
		hold_charge(false)
	for index in remote_heat:remote_heat[index].advance(dt,weapons[index])
	charge_level=0.
	heat_level=0.
	vent_left=0.
	if gear!=1 or not weapon.charge_profile:return
	var state=action_for(u,slot) if multiplayer.is_server() else local_heat(slot)
	heat_level=state.heat
	vent_left=state.vent
	if holding_since>=0. and u.ammo>=weapon.charge_profile.ammo_cost:
		charge_level=clampf((elapsed-holding_since)/weapon.charge_seconds,0.,1.)

func fire(id,dir,reload,continuation=false):
	if not players.has(id):return
	var u=players[id]
	if u.hp<=0 or restrained(u) or u.gear!=1:return
	var base=weapons[u.slot]
	if u.cd>0:
		if base.charge_profile:set_charge(id,u.slot,false)
		return
	var state=action_for(u,u.slot)
	if state.vent>0 or (state.pending>0 and not continuation):return
	if u.reload>0 and not base.single_load:return
	var w=state.resolve(base,elapsed,u.ammo)
	if base.charge_profile:set_charge(id,u.slot,false)
	if reload or u.ammo<base.ammo_cost:
		state.cancel()
		if u.ammo<base.capacity and u.reload<=0:
			u.reload=base.reload_first
			hunt_event(cue,"bolt",u.p,id,u.slot,u.ammo)
		return
	u.reload=0.
	u.cd=state.commit(base,w,u.ammo,dir,continuation)
	u.ammo-=w.ammo_cost
	hunt_event(cue,"charged" if w!=base else "shot",u.p,id,u.slot,u.ammo)
	if w.heat_per_shot>0.:
		hunt_event(heat_sync,id,u.slot,u.p,state.heat,state.vent)
	var src=u.p+UP*(u.get("lift",0.)+(1.04 if u.low else 1.67))
	if wildlife:wildlife.scare(src,48.)
	var limit=PROJECTILE_RANGE # Projectile travel is independent of fog.
	volley+=1
	if practice:practice.fired(volley,w)
	var rotation=randf()*TAU if w.projectiles>1 else 0.
	var right=dir.cross(UP).normalized()
	if right.length_squared()<.01:right=Vector3.RIGHT
	var vertical=right.cross(dir)
	for pellet in w.projectiles:
		var path=dir
		if w.projectiles>1:
			var angle=rotation+pellet*2.39996+randf_range(-.17,.17)
			var radius=w.cone*sqrt((pellet+randf())/float(w.projectiles))
			path=(dir+radius*(right*cos(angle)+vertical*sin(angle))).normalized()
		projectiles.append({owner=id,profile=w,charged=w!=base,volley=volley,pellet=pellet,p=src,v=path*w.projectile_speed+UP*(w.gravity_scale*4.905*w.zero_distance/w.projectile_speed),left=limit,limit=limit})
		if w.energy_bolt:hunt_event(bolt_fx,src,projectiles.back().v,w!=base)
	reports.append({origin=src,reach=w.audible_range(),pitch=w.report_pitch(),radius=0.,heard=0,owner=id,shot=volley})
# One report per trigger pull. The low band carries the full weapon radius.
# High frequencies fall off sooner and lose reach behind terrain.
const SOUND_SPEED=343.
var reports=[]
# The first three clips are distinct wood snaps. The last two are quiet calls.
var boot_snaps=[preload("res://audio/movement/twig0.wav"),preload("res://audio/movement/twig1.wav"),preload("res://audio/movement/twig2.wav")]
var litter=[preload("res://audio/movement/twig3.wav"),preload("res://audio/movement/twig4.wav"),preload("res://audio/movement/twig5.wav"),
	preload("res://audio/movement/leaves.wav"),preload("res://audio/raptors/chuff.wav"),preload("res://audio/raptors/huff.wav")]
func propagate(dt):
	for report in reports.duplicate():
		report.radius=minf(report.reach,report.radius+SOUND_SPEED*dt)
		for d in pack:
			var bit=1<<d.id
			if d.hp<=0 or report.heard & bit:continue
			var incoming=d.p+UP*1.5-report.origin
			var dist=incoming.length()
			if dist>report.radius:continue
			report.heard|=bit
			if d.hunt.last_volley==report.shot or d.lunge>0:continue
			var treble=report.reach*.73/report.pitch
			if dist<treble and not valley.clear_line(report.origin,d.p+UP*1.5):treble*=.48
			var error=.12 if dist<treble else .35
			startled(d,report.owner,incoming.rotated(UP,randf_range(-error,error)),report.shot,false)
			d.hunt.last_volley=report.shot
		if report.radius>=report.reach:reports.erase(report)

@rpc("authority","call_local","reliable")
func twig(p,index,tone):
	if DisplayServer.get_name()=="headless":return
	var dist=cam.global_position.distance_to(p)
	if dist>=76.:return
	# Retain positional panning but use one gain curve. Inverse distance
	# and the old short range fade used to attenuate the same snap twice.
	var sound=AudioStreamPlayer3D.new()
	sound.bus=&"World"
	add_child(sound)
	sound.position=p
	sound.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
	sound.stream=litter[index]
	sound.pitch_scale=tone
	# Mix for stereo speakers. Let the individual transient and its tail
	# rise above the forest bed without flattening the direction cue.
	var gain=[.5,.5,.5,-1.8,-5.5,-5.5][index]
	sound.max_db=6.
	sound.volume_db=gain-.145*dist-29.*smoothstep(44.,76.,dist)
	sound.finished.connect(sound.queue_free)
	sound.play()

# The host tests the swept path once. All listeners hear the same material
# and take, with the gain and stereo position calculated at their camera.
const BRUSH_RANGE=[23.,36.,65.]
const BRUSH_GAIN=[-17.,-11.,-2.]
func brush_mix(kind,level,dist):
	var radius=BRUSH_RANGE[level]+[8.,5.,0.][kind]
	if dist>=radius:return -80.
	var gain=BRUSH_GAIN[level]+[4.,-4.,0.][kind]
	return gain-.16*dist-32.*smoothstep(radius*.42,radius,dist)

@rpc("authority","call_local","unreliable")
func raptor_contact(at,kind,level,take,rate):
	if DisplayServer.get_name()=="headless":return
	var gain=brush_mix(kind,level,cam.global_position.distance_to(at))
	if gain<=-80.:return
	var stream=litter[take] if kind==0 else (sounds[take] if kind==1 else GRASS_CLIPS[take])
	var sound=AudioStreamPlayer3D.new()
	sound.bus=&"World"
	add_child(sound)
	sound.position=at
	sound.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
	sound.stream=stream
	sound.pitch_scale=rate
	sound.volume_db=gain
	sound.finished.connect(sound.queue_free)
	sound.play()

# Prefer the leaf recording where fern fans overlap the grass.
func brush_at(pt,radius):
	var clip=-1
	for b in valley.cover_near(pt):
		if b.distance_squared_to(pt)>radius*radius:continue
		if valley.fern_sites.has(b) or valley.bamboo_sites.has(b):return 3
		clip=0
	return clip

func raptor_surface(d,before):
	if d.hp<=0 or d.lunge>0. or d.speed<.12:return -1
	var stride=Vector2(d.p.x-before.x,d.p.z-before.z).length()
	if stride<.001 or stride>1.5:return -1
	var level=2 if d.speed>=6. else (0 if d.hunt.mode=="stalk" else 1)
	var limit=BRUSH_RANGE[level]+9.
	var nearby=false
	for u in players.values():
		if u.p.distance_squared_to(d.p)<=limit*limit:
			nearby=true
			break
	if not nearby:return -1
	var item=debris.contact(before,d.p)
	var at=d.p+UP*.58
	var kind=2
	var leaves=false
	if item!=null:
		kind=item.kind
		at=item.at+UP*.12
		d.brush_time=elapsed+.34
	else:
		var brush=brush_at(Vector2(d.p.x,d.p.z),1.7)
		if brush<0:
			d.brush_stride=0.
			return -1
		leaves=brush==3
		d.brush_stride=d.get("brush_stride",0.)-stride
		var faster=level>d.get("brush_level",-1) and elapsed>=d.get("brush_last",-1.)+.25
		if not faster and (d.brush_stride>0. or elapsed<d.get("brush_time",0.)):return -1
		d.brush_stride=cue_rng.randf_range(2.1,3.3)
		d.brush_time=elapsed+[1.08,.78,.46][level]
	d.brush_level=level
	d.brush_last=elapsed
	d.brush_take=(d.get("brush_take",0)+cue_rng.randi_range(1,2))%3
	var rate=cue_rng.randf_range(.91,1.05)*([.9,1.,1.13][level] if kind!=1 else 1.45)
	hunt_event(raptor_contact,at,kind,level,3 if leaves else d.brush_take,rate)
	d.hunt.voice_gap=maxf(d.hunt.voice_gap,.65)
	return kind

var debris=preload("res://scripts/world/litter.gd").new()
var trails=preload("res://scripts/world/trails.gd").new()
var tracking=trails.sign_reader
var scanner=preload("res://scripts/ui/lidar.gd").new()
@rpc("authority","call_remote","reliable",1)
func receive_marks(data,host_time):
	trails.batch(data,host_time,elapsed)
func send_history(id):
	var data=PackedFloat32Array()
	for i in range(trails.first,trails.history.size()):
		data.append_array(trails.history[i])
		if data.size()>=224:
			receive_marks.rpc_id(id,data,elapsed)
			data=PackedFloat32Array()
	if not data.is_empty():receive_marks.rpc_id(id,data,elapsed)
func record_tracks(d):
	if d.hp<=0:return
	trails.foot(d,elapsed)
	trails.disturb(d,elapsed)
	var h=d.hunt
	if h.mode!="stalk" or d.lunge>0:return
	# Paused stalkers can breathe or shift in brush. Never fake a footfall.
	if h.timer>=h.next_breath and h.voice_gap<=0.:
		hunt_event(twig,h.eye(d),cue_rng.randi_range(4,5),cue_rng.randf_range(.86,1.03))
		h.next_breath=h.timer+cue_rng.randf_range(11.,19.)
		h.voice_gap=cue_rng.randf_range(2.8,4.6)
		return
	if h.timer>=h.next_leaves and h.voice_gap<=0. and h.posture!=0 and valley.hidden(d.p):
		if d.p.y>20.05:
			hunt_event(twig,d.p+UP*.52,3,cue_rng.randf_range(.78,1.07))
			h.voice_gap=cue_rng.randf_range(2.8,4.6)
		h.next_leaves=h.timer+cue_rng.randf_range(8.,15.)
		return

func identified(d,id):
	if not players.has(id) or not d.traces.has(id):return false
	var t=d.traces[id]
	var u=players[id]
	return u.hp>0 and t.life==u.life and tick-t.stamp<=24 and (t.weight>=.62 or d.prey==id) and valley.clear_line(d.hunt.eye(d) if d.hunt.mode=="stalk" else d.p+UP*1.91,u.p+UP*(1. if u.low else 1.54))

func startled(d,id,incoming,shot,wounded):
	if practice:return
	if d.hp<=0 or d.lunge>0 or d.has("maul"):return
	if identified(d,id):
		d.hunt.mode="rush"
		d.hunt.quarry=true
		d.hunt.sound_only=false
		alert(d,id,7.,wounded)
		d.goal=d.traces[id].p
	else:
		d.hunt.flee_from(d,valley,incoming,shot,wounded)
		if wounded:d.stun=.075

func passing_shot(b,end):
	if wildlife:wildlife.passing_shot(b.p,end)
	if practice:return
	var segment=end-b.p
	var length2=segment.length_squared()
	for d in pack:
		if d.hp<=0 or d.hunt.last_volley==b.volley:continue
		var offset=d.p+UP*1.25-b.p
		var fraction=clampf(offset.dot(segment)/maxf(length2,.0001),0.,1.)
		if (offset-segment*fraction).length_squared()>8.*8.:continue
		startled(d,b.owner,b.v,b.volley,false)
		d.hunt.last_volley=b.volley

# A short muscle reaction makes nonfatal hits readable. It changes pose,
# never adds momentum to the physical body.
@rpc("authority","call_local","unreliable_ordered")
func recoil_pose(index,push):
	var d=pack[index]
	d.flinch=push.limit_length(26.)
	d.flinch_time=.26

func impact_data(b,path,w):
	var label=path.spans[0][2]
	var local=path.pose[label].affine_inverse()*w.entry
	var impulse=b.v.normalized()*b.profile.impact_strength(b.v.length(),w.distance,w.transfer)
	return [label,local,impulse]

@rpc("authority","call_local","reliable")
func disturb(serial,impacts):
	for body in remains:
		if body.serial!=serial:continue
		if body.rag.bodies.is_empty():body.rag.setup(body.model,valley,Vector3.ZERO)
		var momentum=Vector3.ZERO
		for contact in impacts:
			momentum+=contact[2]
			body.rag.strike(contact[0],contact[1],contact[2])
			if contact.size()>3:
				body.marks.append(contact[3])
				if body.marks.size()>IMPACT.LIMIT:body.marks.pop_front()
		body.model.get_node("Cinder").set_hits(body.marks)
		body.rag.shove(momentum)
		return

func finish_projectile(i,wound=null):
	if practice:practice.resolved(projectiles[i].volley,wound)
	projectiles.remove_at(i)

var hunter_anatomy=preload("res://scripts/hunters/anatomy.gd").new()
func hunter_trace(u,src,dir,limit):
	return hunter_anatomy.trace(u,src,dir,limit)

func plasma_level(b):
	return (2 if b.charged else 1) if b.profile.energy_bolt else 0

func apply_injury(hit,w,plasma=0):
	# A full charge consumes all remaining health even on a grazing hit.
	# Keep the wound report and disintegration on the same damage path.
	if plasma==2 and hit.hp>0:w.damage=ceili(hit.hp)
	if plasma and hit.hp>0 and hit.hp<=w.damage:hit.vapor=plasma
	hit.wounds.append(w)
	hit.hp-=w.damage
	if "Spine" in w.organs:hit.mobility=minf(hit.mobility,.49)
	elif "Left lung" in w.organs or "Right lung" in w.organs:hit.mobility=minf(hit.mobility,.78)
	elif w.parts.any(func(region):return region.begins_with("Thigh") or region.begins_with("Shin")):
		hit.mobility=minf(hit.mobility,.85)

# Pack three signed components into the 24 exact integer bits of a float.
# The first death snapshot can arrive before the reliable wound report.
func pack_push(v:Vector3):
	var q=Vector3i((v*10.).round())+Vector3i(128,128,128)
	return q.x|(q.y<<8)|(q.z<<16)

# Negative codes replace the packed impulse when there is no physical body.
func death_state(u):
	return -u.vapor if u.has("vapor") else pack_push(u.death_impulse)

func unpack_push(bits:int):
	return Vector3((bits&255)-128,((bits>>8)&255)-128,(bits>>16)-128)*.1

func hit_hunter(u,b,trace,dist,dir):
	var w=anatomy.wound(trace,b.limit-b.left+dist,b.owner,b.profile)
	w.mark=IMPACT.capture(trace,w,b.profile)
	w.weapon=b.profile.title
	w.group=b.volley
	w.pellet=b.pellet+1 if b.profile.projectiles>1 else 0
	apply_injury(u,w,plasma_level(b))
	var strength=b.profile.impact_strength(b.v.length(),w.distance,w.transfer)
	u.push=u.get("push",Vector3.ZERO)+dir*strength
	if "Brain" in w.organs:u.brain_hit=true
	return w

func down_hunter(u,incoming,cause="Raptor attack"):
	u.hp=0
	u.radio=false
	u.noise=0.
	u.reload=0.
	u.gear=0
	u.calling=false
	u.radio_held=false
	u.crunch=null
	u.death_impulse=incoming
	if u.has("vapor"):cause="Disintegration"
	if practice:
		practice.cause=cause
		return
	if u.wounds.is_empty():return
	var id=players.find_key(u)
	if id==null:return
	var report={outfit=u.outfit,cause=cause,wounds=u.wounds}
	hunter_report(id,report)
	if not multiplayer.get_peers().is_empty():guest_event(hunter_report,id,report)

func ballistics(dt):
	var struck={}
	var impulses={}
	var moved={}
	var animal_hits={}
	var hunters=[]
	if not projectiles.is_empty():
		if practice and practice.hunter and practice.hunter.hp>0:
			hunters.append([0,practice.hunter])
		elif friendly_fire:
			for peer in players:
				if players[peer].hp>0:hunters.append([peer,players[peer]])
	for i in range(projectiles.size()-1,-1,-1):
		var b=projectiles[i]
		var end=b.p+b.v*dt+Vector3.DOWN*b.profile.gravity_scale*4.905*dt*dt
		var delta=(end-b.p).limit_length(b.left)
		end=b.p+delta
		var dist=delta.length()
		var dir=delta.normalized()
		var hit=null
		var trace={}
		for d in pack:
			if d.dead>0 or d.p.distance_to(b.p)>dist+4.2:continue
			var path=anatomy.trace(models[d.id],b.p,dir,dist)
			if not path.is_empty():
				hit=d
				trace=path
				dist=path.start
		var fallen_hit=null
		for body in remains:
			if body.model.get_node("Core").global_position.distance_to(b.p)>dist+5.:continue
			var path=anatomy.trace(body.model,b.p,dir,dist)
			if path.is_empty():continue
			fallen_hit=body
			trace=path
			dist=path.start
		var animal=wildlife.trace(b.p,dir,dist) if wildlife else null
		if animal:dist=animal[1]
		var victim=null
		for target in hunters:
			if target[0]==b.owner:continue
			var contact=hunter_trace(target[1],b.p,dir,dist)
			if contact:
				victim=target[1]
				dist=contact.start
				trace=contact
		var endpoint=b.p+dir*dist
		if not valley.clear_line(b.p,endpoint) or endpoint.y<valley.h(endpoint.x,endpoint.z):
			var near=0.
			var far=dist
			for j in 7:
				var mid=(near+far)*.5
				var test=b.p+dir*mid
				if test.y>valley.h(test.x,test.z) and valley.clear_line(b.p,test):near=mid
				else:far=mid
			passing_shot(b,b.p+dir*near)
			if b.profile.energy_bolt:hunt_event(bolt_hit,b.p+dir*near,b.charged,-1)
			else:hunt_event(impact,b.p+dir*near)
			finish_projectile(i)
		elif victim!=null:
			passing_shot(b,endpoint)
			var w=hit_hunter(victim,b,trace,dist,dir)
			if b.profile.energy_bolt:hunt_event(bolt_hit,endpoint,b.charged,-1)
			elif not victim.has("vapor"):hunt_event(blood_spray,endpoint,dir,minf(1.,w.damage/100.))
			finish_projectile(i,w)
		elif animal:
			var a=wildlife.animals[animal[0]]
			var offset=endpoint-a.node.position
			if not animal_hits.has(animal[0]):
				animal_hits[animal[0]]={push=Vector3.ZERO,offset=offset,vapor=0,marks=[]}
			var shot=animal_hits[animal[0]]
			shot.vapor=maxi(shot.vapor,plasma_level(b))
			# Wildlife has no penetration solver. Use a partial transfer.
			shot.push+=dir*b.profile.impact_strength(b.v.length(),b.limit-b.left+dist,.55)
			passing_shot(b,endpoint)
			if b.profile.energy_bolt:hunt_event(bolt_hit,endpoint,b.charged,-1)
			elif not shot.vapor and shot.marks.size()<IMPACT.LIMIT:
				shot.marks.append(wildlife.bullet_mark(a,animal[2],endpoint,dir,b.profile))
			finish_projectile(i)
		elif fallen_hit!=null:
			if b.profile.energy_bolt:hunt_event(bolt_hit,endpoint,b.charged,-1)
			passing_shot(b,endpoint)
			var w=anatomy.wound(trace,b.limit-b.left+dist,b.owner,b.profile)
			if not moved.has(fallen_hit.serial):moved[fallen_hit.serial]=[]
			var contact=impact_data(b,trace,w)
			contact.append(IMPACT.capture(trace,w,b.profile))
			moved[fallen_hit.serial].append(contact)
			finish_projectile(i)
		elif hit!=null:
			passing_shot(b,endpoint)
			var metres=b.limit-b.left+dist
			var id=b.owner
			var w=anatomy.wound(trace,metres,id,b.profile)
			w.mark=IMPACT.capture(trace,w,b.profile)
			w.stagger=b.profile.stagger_seconds
			if b.profile.energy_bolt:hunt_event(bolt_hit,endpoint,b.charged,hit.id)
			w.contact=impact_data(b,trace,w)
			impulses[hit.id]=impulses.get(hit.id,Vector3.ZERO)+w.contact[2]
			w.weapon=b.profile.title
			w.group=b.volley
			w.pellet=b.pellet+1 if b.profile.projectiles>1 else 0
			if not struck.has(hit.id) or hit.hp>0:
				struck[hit.id]=w
			apply_injury(hit,w,plasma_level(b))
			finish_projectile(i,w)
		else:
			passing_shot(b,end)
			b.p=end
			b.v.y-=b.profile.gravity_scale*9.81*dt
			b.left-=dist
			if b.left<.001:finish_projectile(i)
	# Resolve the full set of impacts before scoring a kill or sending a roar.
	for target in hunters:
		var u=target[1]
		if not u.has("push"):continue
		if not u.has("vapor"):hunt_event(surface_hits,target[0],true,IMPACT.recent(u.wounds))
		if u.hp<=0:
			var kick=WeaponProfile.knockback(u.push,80.).limit_length(9.)
			down_hunter(u,kick,"Brain injury" if u.get("brain_hit",false) else "Impact trauma")
		u.erase("push")
	for key in animal_hits:
		var a=wildlife.animals[key]
		var shot=animal_hits[key]
		if not shot.vapor:
			var mark=shot.marks[0]
			var frame=a.rig.global_transform*a.rig.get_bone_global_pose(a.bones[mark[0]])
			var entry=frame*mark[1]
			var incoming=frame.basis*mark[2]
			var severity=clampf(mark[3]*10.,.1,1.)
			hunt_event(blood_spray,entry,incoming,severity,.18+.22*severity)
			if entry.y-valley.h(entry.x,entry.z)<1.5:
				trails.put(entry,atan2(incoming.x,incoming.z),severity,2.,trails.rng.randf(),elapsed)
		guest_event(wildlife_fall,key,a.k,a.node.transform,wildlife.pose_data(a.rig),a.velocity,shot.push,shot.offset,shot.vapor,shot.marks)
		finish_wildlife(key,shot.push,shot.offset,shot.vapor,shot.marks)
	for serial in moved:hunt_event(disturb,serial,moved[serial])
	for index in struck:
		var hit=pack[index]
		var w=struck[index]
		var id=w.owner
		# Record the strike before death can move the rig. Keep drips separate.
		if hit.has("vapor"):
			die(hit,id,"Disintegration")
			continue
		if not w.has("burn_radius"):
			var entry=models[index].global_transform*w.entry
			var severity=clampf(sqrt(w.bleed)*.20+w.damage*.004,0.,1.)
			var incoming=impulses[index].normalized()
			trails.put(entry,atan2(incoming.x,incoming.z),lerpf(.88,1.48,severity),2.,trails.rng.randf(),elapsed)
			hunt_event(blood_spray,entry,incoming,severity)
			if hit.hp>0:
				hit.last_drop=hit.p
				hit.drop_gap=trails.rng.randf_range(2.1,3.6)
		if hit.hp<=0:die(hit,id,"Brain injury" if "Brain" in w.organs else "Impact trauma")
		elif players.has(id):
			hunt_event(surface_hits,index,false,IMPACT.recent(hit.wounds))
			hunt_event(recoil_pose,index,impulses[index])
			startled(hit,id,w.contact[2],w.group,true)
			if w.stagger>0.:
				hit.stun=maxf(hit.stun,w.stagger)
				hit.lunge=0.
				hit.speed=0.
			if id==1:confirm(2 if "Skull" in w.parts else 1,false,int(w.distance))
			else:confirm.rpc_id(id,2 if "Skull" in w.parts else 1,false,int(w.distance))
		hit.cry=1.6
		hunt_event(cue,"roar",hit.p,0)
@rpc("authority","call_local","unreliable")
func blood_spray(entry,incoming,severity,drop_scale=1.):
	if DisplayServer.get_name()=="headless" or cam.position.distance_to(entry)>valley.sight:return
	var spray=CPUParticles3D.new()
	spray.emitting=false
	spray.one_shot=true
	spray.amount=int((32+24*severity)*sqrt(drop_scale))
	spray.lifetime=.36
	spray.explosiveness=.96
	spray.direction=(UP*.46-incoming).normalized()
	spray.spread=68.
	spray.gravity=-UP*15.
	spray.initial_velocity_min=.85
	spray.initial_velocity_max=3.2+severity*1.3
	spray.scale_amount_min=.22*drop_scale
	spray.scale_amount_max=1.1*drop_scale
	spray.scale_amount_curve=Curve.new()
	spray.scale_amount_curve.add_point(Vector2(0.,1.))
	spray.scale_amount_curve.add_point(Vector2(.45,.76))
	spray.scale_amount_curve.add_point(Vector2(1.,0.))
	var drop=SphereMesh.new()
	drop.radial_segments=6
	drop.rings=3
	drop.radius=.038
	drop.height=.108
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(.52,.028,.017)
	mat.roughness=.42
	drop.material=mat
	spray.mesh=drop
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)
	spray.global_position=entry
	spray.finished.connect(spray.queue_free)
	spray.emitting=true

@rpc("authority","call_local","unreliable")
func impact(p):
	if cam.position.distance_to(p)>260:return
	var dust=CPUParticles3D.new()
	add_child(dust)
	dust.position=p
	dust.amount=19
	dust.one_shot=true
	dust.lifetime=.42
	dust.explosiveness=.98
	dust.direction=UP
	dust.spread=64
	dust.initial_velocity_min=1.5
	dust.initial_velocity_max=4.5
	dust.mesh=BoxMesh.new()
	dust.mesh.size=Vector3.ONE*.052
	dust.finished.connect(dust.queue_free)
	dust.emitting=true
@rpc("authority","reliable")
func confirm(power,killed,metres):
	if practice:return
	overlay.notice="KILL    +1" if killed else ("HEAD HIT" if power==2 else "")
	overlay.timeout=elapsed+(.93 if killed else (.44 if power==2 else 0.))
const SHALLOW_STEPS=[preload("res://audio/movement/splash0.wav"),preload("res://audio/movement/splash1.wav"),preload("res://audio/movement/splash2.wav")]
const QUIET_STEPS=[preload("res://audio/movement/swish0.wav"),preload("res://audio/movement/swish1.wav"),preload("res://audio/movement/swish2.wav")]
const DEEP_STEPS=[preload("res://audio/movement/wade0.wav"),preload("res://audio/movement/wade1.wav"),preload("res://audio/movement/wade2.wav")]

# Use resolved foot height. Terrain can be underwater beneath a dry deck.
func water_level(feet):
	if valley.reserve in [valley.BASIN,valley.ASHLANDS]:return valley.district.water_level(feet)
	return 20.

func water_steps(feet,low=false):
	var depth=water_level(feet)-feet.y
	if depth<=0.:return null
	if low:return QUIET_STEPS
	return DEEP_STEPS if depth>.24 else SHALLOW_STEPS

var last_water_take=-1
func water_take(bank,local):
	var index=cue_rng.randi_range(0,bank.size()-1)
	if local:
		if index==last_water_take:index=(index+cue_rng.randi_range(1,bank.size()-1))%bank.size()
		last_water_take=index
	return bank[index]

var foot_spray=preload("res://scripts/world/foot_spray.gd").new()
func boot_contact(feet,motion,heading,side,fast):
	if feet.y>=water_level(feet):return feet
	var boot=feet+Vector3.RIGHT.rotated(UP,heading)*side*.14+motion.slide(UP).normalized()*(.46 if fast else .32)
	boot.y=maxf(feet.y,valley.h(boot.x,boot.z))
	return boot

func splash(feet,local,vol,rate,reach=42.,linear=false,low=false,motion=Vector3.ZERO,power=1.):
	var bank=water_steps(feet,low)
	if not bank:return false
	var surface=Vector3(feet.x,water_level(feet),feet.z)
	if power>0. and DisplayServer.get_name()!="headless" and surface.distance_squared_to(cam.global_position)<foot_spray.RANGE*foot_spray.RANGE:
		var depth=surface.y-feet.y
		var strength=(.39 if low else power)*lerpf(.62,1.,smoothstep(.0,.13,depth))
		foot_spray.burst(surface,motion,strength)
	sample_sound(water_take(bank,local),surface,local,vol,rate,reach,true,linear)
	return true

func runner_step(feet,fast):
	if feet.distance_squared_to(pos)<25.*25.:
		splash(feet,false,-16. if fast else -21.,cue_rng.randf_range(1.28,1.45),25.,false,false,Vector3.ZERO,.68 if fast else .47)

func play_clip(key,p,local,vol,rate,low=false,motion=Vector3.ZERO,power=0.):
	if key=="foot" and splash(p,local,vol,rate,42.,false,low,motion,power):return
	sample_sound(sounds.pick_random() if key=="foot" else clips[key],p,local,vol,rate,110.,key=="foot")
func sample_sound(stream,p,local,vol,rate,reach=110.,grounded=false,linear=false):
	if not stream or DisplayServer.get_name()=="headless":return
	var a=AudioStreamPlayer.new() if local else AudioStreamPlayer3D.new()
	a.bus=&"World"
	add_child(a)
	if not local:
		a.position=p if grounded else p+UP
		if linear:
			# Keep panning. max_distance supplies a linear fade to silence.
			a.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		a.unit_size=9.
		a.max_distance=maxf(1.,reach)
	a.stream=stream
	a.volume_db=vol
	a.pitch_scale=clampf(rate,.45,2.)
	a.finished.connect(a.queue_free)
	a.play()
	return a
var echoes=[]
func delayed(stream,p,local,vol,rate,delay,reach,loader=0):
	if not stream or DisplayServer.get_name()=="headless":return
	if delay<=0.:
		sample_sound(stream,p,local,vol,rate,reach)
	else:
		echoes.append([elapsed+delay,stream,p,local,vol,rate,reach,loader])
func cancel_foley(id):
	for i in range(echoes.size()-1,-1,-1):
		if echoes[i][7]==id:echoes.remove_at(i)
func play_due():
	for i in range(echoes.size()-1,-1,-1):
		var pending=echoes[i]
		if pending[0]>elapsed:continue
		echoes.remove_at(i)
		sample_sound(pending[1],pending[2],pending[3],pending[4],pending[5],pending[6])
@rpc("authority","call_local","reliable")
func cue(key,p,id,index=0,rounds=0):
	var own=id==multiplayer.get_unique_id()
	if key=="pounce" or key=="bite":
		var clip=BITES[index] if key=="bite" else preload("res://audio/raptors/pounce.wav")
		sample_sound(clip,p,own,-4.,randf_range(.94,1.06),45.,false,true)
		return
	if key=="rush":
		sample_sound(clips.roar,p,false,-3.,randf_range(.96,1.09),112.,false,true)
		return
	if key=="roar":
		play_clip(key,p,own,-8,randf_range(.84,1.03))
		return
	var w=weapons[index]
	if key in ["shot","charged"] and others.has(id):others[id].recoil=1.
	if key=="charged":w=w.charge_profile
	if w.energy_bolt and key in ["shot","charged"]:
		if own and index==slot and emitter:emitter.discharge(key=="charged")
		elif others.has(id):
			var remote=others[id].get_node_or_null("Held/Flux")
			if remote:remote.discharge(key=="charged")
	var metal=randf_range(.97,1.03)/w.inertia()
	cancel_foley(id)
	if key=="bolt":
		delayed(w.mechanism,p,own,-8,metal,.13 if w.single_load or w.break_action else .56,24.,id)
		if w.single_load:
			var more=rounds<0
			delayed(w.mechanism,p,own,-13,metal*1.45,(w.reload_next if more else w.reload_first)*.6,15.,id)
			if (rounds if not more else -rounds-1)==w.capacity-1:
				delayed(w.mechanism,p,own,-10,metal*.9,(w.reload_next if more else w.reload_first)*.82,19.,id)
		if w.break_action:
			if own and slot==index:shell_count=w.capacity-rounds
			delayed(w.mechanism,p,own,-13,metal*1.43,w.reload_first*.64,16.,id)
			delayed(w.closure,p,own,-6,metal,w.reload_first*.84,24.,id)
		elif not w.single_load:
			delayed(w.mechanism,p,own,-9,metal*1.25,w.reload_first*.71,24.,id)
			if rounds==0:delayed(w.mechanism,p,own,-9,metal*1.1,w.reload_first*.825,20.,id)
		return
	var travel_time=0. if own else pos.distance_to(p)/SOUND_SPEED
	if not own and pos.distance_to(p)>w.audible_range():return
	var tone=(1. if w.mixed_report else w.report_pitch())*randf_range(.982,1.018)
	var db=w.volume_db if w.mixed_report else w.loudness()
	var reach=w.audible_range()
	var distant=0. if own else smoothstep(5.,69.,p.distance_to(pos))
	delayed(w.report,p,own,db-5.-8.*distant,tone,travel_time,reach)
	if not w.mixed_report:
		delayed(w.low_end,p,own,db-6.+clampf(4.*(w.power-1.),-5.,2.),tone*.93,travel_time,reach)
		var trees=valley.zone(p.x,p.z).r
		delayed(w.reflection,p,own,db-16.-trees*3.+3.*distant,tone*.91,travel_time+.14-.046*trees,reach)
		if w.manual_action:
			delayed(w.mechanism,p,own,-8,metal,w.interval*.27,28.)
			delayed(w.mechanism,p,own,-11,metal*1.19,w.interval*.69,22.)
		elif w.mechanism and not w.break_action:
			delayed(w.mechanism,p,own,-13,metal*1.18,minf(.09,w.interval*.34),18.)
	if own:
		response.discharge(w,aim,players.has(id) and players[id].low,moving)
		if w.break_action and index==slot:
			blink.position.x=.025 if rounds==0 else -.025
		if index==slot:
			kick=1.
			flash.light_color=Color("56ff84") if w.energy_bolt else Color.ORANGE
			blink.rotation.z=randf()*TAU
			bolt_timer=w.interval
			rack=w.eject_brass
# Use the same swept movement on the predicting client and on the host.
const HUNTER_GAP=.68
func move_hunter(id,origin,target,jump):
	if players.size()<2:return valley.hunter_move(origin,target,jump)
	var n=maxi(1,ceili(origin.distance_to(target)/.16))
	var inc=(target-origin)/n
	var p=origin
	for i in n:
		var dest=p+inc
		for peer in players:
			if peer==id:continue
			var other=players[peer]
			if other.hp<=0 or absf(p.y-other.p.y)>1.7:continue
			var flat=Vector3(dest.x-other.p.x,0.,dest.z-other.p.z)
			var gap=flat.length()
			if gap<HUNTER_GAP and gap>.00001:dest+=flat*((HUNTER_GAP-gap)/gap)
		var q=valley.hunter_move(p,dest,jump)
		# Scenery can push a sliding hunter back into a teammate.
		for peer in players:
			if peer==id:continue
			var other=players[peer]
			if other.hp<=0 or absf(q.y-other.p.y)>1.7:continue
			var delta=Vector2(q.x-other.p.x,q.z-other.p.z)
			if delta.length()<HUNTER_GAP-.001 and delta.length_squared()<=Vector2(p.x-other.p.x,p.z-other.p.z).length_squared():return p
		p=q
	return p

@rpc("any_peer","unreliable_ordered")
func move(p:Vector3,a:float,view_pitch:float,noise:float,low:bool,life:int,aiming:bool,scanning:bool,calling:bool,radio_in_hand:bool):
	var id=multiplayer.get_remote_sender_id()
	if not players.has(id) or not p.is_finite() or not is_finite(a) or not is_finite(view_pitch) or not is_finite(noise):return
	var u=players[id]
	if u.hp<=0 or restrained(u) or life!=u.life:return
	var now=Time.get_ticks_msec()
	var before=u.p
	var flat=Vector3(p.x,before.y,p.z)
	u.p=move_hunter(id,before,before.move_toward(flat,clamp((now-u.stamp)*.009,.27,2.)*u.mobility),u)
	u.stamp=now
	u.a=a
	u.aiming=aiming
	u.calling=calling and u.gear==0
	u.radio_held=radio_in_hand and u.gear==0 and not u.calling
	u.scanning=scanning and not u.calling and not u.radio_held
	u.pitch=clampf(view_pitch,-1.38,1.38)
	u.low=low
	u.noise=clamp(noise,0.,42.) if before.distance_squared_to(u.p)>.000001 else 0.
	if not u.has("rise"):check_debris(id,u,before)
@rpc("authority","unreliable_ordered")
func snapshot(ids:PackedInt64Array,data:PackedFloat32Array):
	if closing or replay_offered or survey.points.is_empty():return
	players={}
	var j=0
	for id in ids:
		players[id]={p=Vector3(data[j],data[j+1],data[j+2]),a=data[j+3],hp=data[j+4],score=int(data[j+5]),ammo=int(data[j+6]),reload=data[j+7],death_impulse=unpack_push(int(data[j+8])) if data[j+4]<=0 and data[j+8]>=0 else Vector3.ZERO,mobility=data[j+8] if data[j+4]>0 and data[j+8]>0 else 1.,life=int(data[j+9]),low=data[j+10]>=2.,lift=fmod(data[j+10],2.)}
		if data[j+4]<=0 and data[j+8]<0:players[id].vapor=-int(data[j+8])
		if data[j+4]>0:
			if data[j+8]<=-5.:players[id].recovery=-5.-data[j+8]
			elif data[j+8]<=-1.:players[id].pin=-1.-data[j+8]
		unpack_equipment(players[id],int(data[j+11]))
		j+=12
	for d in pack:
		d.p=Vector3(data[j],data[j+1],data[j+2])
		d.a=data[j+3]
		d.hp=data[j+4]
		d.hunt.mode="stalk" if data[j+5]<0 else "roam"
		d.phase=absf(data[j+5])
		d.speed=data[j+6]
		# Reuse the charge slot so pose cues do not increase packet size.
		var signal9=data[j+7]
		d.attack=1 if signal9<0 else (2 if signal9>2. else 0)
		d.check=signal9-2. if signal9>2. else 0.
		d.charge=absf(signal9)
		d.hunt.posture=0
		d.activity=0
		d.erase("maul")
		if signal9>=32.:
			d.maul=signal9-32.
			d.charge=0.
			d.check=0.
		elif signal9>=13.:
			d.activity=roundi(signal9)-12
			d.attack=-1
			d.charge=0.
			d.check=0.
		elif signal9>=5.:
			d.hunt.posture=roundi(signal9)-8
			d.hunt.mode="stalk"
			d.attack=-1
			d.charge=0.
			d.check=0.
		# Living animals use the unused death timer for head rotation.
		d.dead=data[j+8] if d.hp<=0. else 0.
		d.hunt.head_yaw=data[j+8] if d.hp>0. else 0.
		d.lunge=maxf(0.,data[j+9])
		d.cool=maxf(0.,-data[j+9])
		d.mem=1. if data[j+10]<4. else 0.
		d.goal=d.p+Vector3.FORWARD.rotated(UP,data[j+10])
		j+=11
	if data.size()>=j+ceili(pack.size()/6.):
		for d in pack:
			var bits=(int(data[j+floori(d.id/6.)]) >> (4*(d.id%6))) & 15
			d.prey=ids[(bits&7)-1] if (bits&7)>0 and (bits&7)<=ids.size() else 0
			d.life=players[d.prey].life if players.has(d.prey) else -1
			d.hunt.quarry=d.prey!=0
			d.fresh=.17 if d.prey and bits&8 else 0.
			if not d.prey and bits&8:d.hunt.mode="escape"
			elif d.prey and d.mem<=0.:d.hunt.mode="search"
	if not playing and players.has(multiplayer.get_unique_id()):
		pos=players[multiplayer.get_unique_id()].p
		begin()
func alert(d,id,duration,wounded):
	if not players.has(id) or d.hp<=0 or d.has("maul"):return
	if not wounded and d.fury>0 and d.prey!=id:return
	if wounded:d.hunt.sound_only=false
	if d.prey!=id or d.life!=players[id].life or d.mem<=0:
		d.track=Vector3.ZERO
		d.look=0.
		d.fresh=0.
	d.prey=id
	d.life=players[id].life
	d.goal=players[id].p
	d.mem=max(d.mem,duration)
	if wounded:
		d.fury=duration
		d.reaction=0.
		if d.lunge>0:return
		d.stun=.055
		d.lunge=0.
		d.cool=min(d.cool,.35)
		d.charge=0.
		d.cry=1.6
# Preserve the movement codes on the wire. Only hearing uses the larger radius.
const SCAN_HEARING=45.
@rpc("any_peer","reliable")
func report_scan(life:int,burst:int):
	if multiplayer.is_server():record_scan(multiplayer.get_remote_sender_id(),life,burst)

@rpc("authority","call_local","reliable")
func scanner_sound(id:int,source:Vector3,burst:int):
	# Local playback already started on the trigger frame.
	if id==multiplayer.get_unique_id():return
	sample_sound(scanner.BURSTS[burst],source,false,-17.,1.,SCAN_HEARING)

func record_scan(id,life,burst):
	if burst<0 or burst>=scanner.BURSTS.size():return
	var u=players.get(id)
	if u==null or u.hp<=0 or restrained(u) or u.life!=life:return
	# The host owns the position and range. Keep this separate from footfalls.
	if elapsed<u.get("scan_ready",0.):return
	u.scan_ready=elapsed+scanner.COOLDOWN
	u.scan_noise={origin=u.p,until=elapsed+scanner.SWEEP,life=life,listeners={}}
	u.scan_wave={origin=u.p,eye=u.p+UP*(1. if u.low else 1.65),start=elapsed,life=life,burst=burst,checked={}}
	if players.size()>1:hunt_event(scanner_sound,id,u.p,burst)

# Test each animal once as the expanding front reaches it. The host also
# knows about wildlife outside the guest's normal animation stream.
func scan_animal(wave,found,key,at,target,reach_squared):
	if wave.checked.has(key) or wave.origin.distance_squared_to(at)>reach_squared:return
	wave.checked[key]=true
	if valley.clear_line(wave.eye,target):found[key]=at

func scan_animals(id,u):
	var wave=u.scan_wave
	if u.hp<=0 or wave.life!=u.life or wave.origin.distance_to(u.p)>24.:
		u.erase("scan_wave")
		return
	var radius=scanner.sweep_radius(elapsed-wave.start)
	if radius<=0.:return
	var found={}
	for d in pack:
		if d.hp>0:scan_animal(wave,found,Vector2i(0,d.id),d.p,d.p+UP,radius*radius)
	if wildlife:
		for key in wildlife.animals:
			var at=wildlife.animals[key].node.position
			scan_animal(wave,found,Vector2i(1,key),at,at,radius*radius)
	if not found.is_empty():
		if id==1:scan_contacts(wave.life,wave.burst,found)
		else:scan_contacts.rpc_id(id,wave.life,wave.burst,found)
	if radius>=scanner.RANGE:u.erase("scan_wave")

@rpc("authority","reliable")
func scan_contacts(life:int,burst:int,found:Dictionary):
	if life!=epoch or burst!=scanner.last_burst or scanner.age>=scanner.LIFE:return
	for key in found:scanner.add_contact(key,found[key])

const SPRINT_HEARING=80.
const SOUND_MEMORY=6.5
func audible_steps(noise):
	return SPRINT_HEARING if noise>25. else noise*FOOT_GAIN
# The host records the sound at contact. Its position stays fixed after the step.
const GRASS_EXTRA=[.4,4.,16.]
func record_contact(u,origin,level,extra,duration=.18):
	u.crunch={origin=origin,reach=audible_steps(u.noise)+extra[level],until=elapsed+duration,level=level,life=u.life}

const GRASS_CLIPS=[preload("res://audio/movement/grass0.wav"),preload("res://audio/movement/grass1.wav"),preload("res://audio/movement/grass2.wav"),preload("res://audio/movement/leaves.wav")]
@rpc("authority","call_local","unreliable")
func grass_sound(id,where,level,variant):
	var own=id==multiplayer.get_unique_id()
	if own:debug_panel.contact_noise(where,audible_steps(STEP_NOISE[level])+GRASS_EXTRA[level],2)
	var reach=[9.,24.,36.][level]
	if not own and pos.distance_to(where)>reach:return
	var gain=[-31.,-19.,-13.][level] if own else [-21.,-11.,-7.][level]
	sample_sound(GRASS_CLIPS[variant],where,own,gain,cue_rng.randf_range(.94,1.09),reach,true,not own)

func check_grass(id,u,before,update_hearing=true):
	var pt=Vector2(u.p.x,u.p.z)
	var step_len=pt.distance_to(Vector2(before.x,before.z))
	if step_len<.001:return
	var brush=brush_at(pt,sqrt(2.6))
	if brush>=0:
		u.grass_stride=u.get("grass_stride",0.)-step_len
		if u.grass_stride<=0. and elapsed>=u.get("grass_time",0.):
			var level=0 if u.low else (2 if u.noise>25. else 1)
			u.grass_stride=cue_rng.randf_range(1.7,2.35)
			u.grass_time=elapsed+[.82,.65,.52][level]
			u.grass_clip=(u.get("grass_clip",0)+cue_rng.randi_range(1,2))%3
			# Allow two 10 Hz hearing checks even for a faint crouched rustle.
			if update_hearing:record_contact(u,u.p,level,GRASS_EXTRA,.21)
			hunt_event(grass_sound,id,u.p,level,3 if brush==3 else u.grass_clip)
		return
	u.grass_stride=0.

func check_debris(id,u,before):
	if u.noise<=0. or u.hp<=0:return
	# A twig or stone has its own cooldown and hearing record. Leaves still move.
	if u.get("next_contact",0.)>elapsed:
		check_grass(id,u,before,false)
		return
	if valley.district and u.p.y<water_level(u.p):
		check_grass(id,u,before)
		record_contact(u,u.p,0 if u.low else (2 if u.noise>25. else 1),[2.,9.,22.])
		return
	var t=debris.contact(before,u.p)
	if t==null:
		check_grass(id,u,before)
		return
	var gait_id=0 if u.low else (2 if u.noise>25. else 1)
	check_grass(id,u,before,false)
	u.next_contact=elapsed+.48
	record_contact(u,t.at,gait_id,debris.EXTRA)
	hunt_event(ground_noise,id,t.at,t.kind,gait_id,u.crunch.reach)
@rpc("authority","call_local","reliable")
func ground_noise(id,where,kind,level,radius):
	var own=id==multiplayer.get_unique_id()
	if own:debug_panel.contact_noise(where,radius,kind)
	if not own and pos.distance_to(where)>radius:return
	var gain=debris.GAIN[level]
	if kind==0:
		sample_sound(boot_snaps[cue_rng.randi_range(0,2)],where,own,gain,cue_rng.randf_range(.96,1.04),radius,true)
	else:
		sample_sound(sounds[2],where,own,gain,cue_rng.randf_range(1.28,1.49),radius,true)
		delayed(sounds[0],where,own,gain-3.,1.73,.061,radius)
		delayed(sounds[1],where,own,gain-7.,1.92,.129,radius)

const CLOSE_SPRINT=15.
const WALK_VOLUME=.75
const RUN_VOLUME=.5625
const FOOT_GAIN=.84
const STEP_NOISE=[4.,18.,39.]
# A 60 degree central sector. Peripheral movement can still draw a turn
# at full range, rather than disappearing at an arbitrary distance.
const DIRECT_DOT=.8660254
func recognition_time(dist,reach,facing,low,noise):
	var flank=1.-smoothstep(.32,DIRECT_DOT,facing)
	var far=smoothstep(4.,reach,dist)
	var duration=lerpf(.48,1.28,far)+flank*lerpf(.24,1.7,far)
	if low:duration*=1.45
	elif noise>25.:duration*=.62
	elif noise>0.:duration*=.84
	return duration
func hunter_eye(p,low):return p+UP*(1.04 if low else 1.67)
func sight_limit(p,low,base):
	return valley.spot_limit(hunter_eye(p,low),base)
func sight_dot(aware):return -.45 if aware else .32
func sight_eye(d):
	# The same skull landmark used for map sightings, relative to the root.
	if d.has("eye_offset"):return d.p+d.eye_offset.rotated(UP,d.a)
	return d.hunt.eye(d)
# The pose and both debug views use the same simulated head bearing.
func gaze(d):
	return Vector3.FORWARD.rotated(UP,d.a+d.hunt.head_yaw)

func turn_head(d,dt):
	var h=d.hunt
	h.glance_left=maxf(0.,h.glance_left-dt)
	var run=smoothstep(3.,13.,d.speed)
	var goal=.11*sin(elapsed*1.57+d.id)*(1.-run)
	var focused=h.quarry and d.fresh>0.
	if focused or h.glance_left>0.:
		var point=d.goal if focused else h.glance_at
		var offset=point-sight_eye(d)
		if offset.x*offset.x+offset.z*offset.z>.01:
			goal=angle_difference(d.a,atan2(-offset.x,-offset.z))
	elif h.sound_left>0.:
		goal=h.listen_angle(d)
	elif h.mode=="stalk" and d.mem>0.:
		goal=clampf(angle_difference(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z)),-.48,.48)
	var limit=lerpf(1.12,.38,run)
	# Keep the skull and sight cone on the observed prey during a lateral
	# stalk. Full-speed pursuit still needs the neck aligned for a leap.
	if focused and h.mode=="stalk":
		limit=lerpf(deg_to_rad(98.),.38,smoothstep(7.,14.,d.speed))
	if d.lunge>0. or d.stun>0. or h.mode=="escape":
		h.glance_left=0.
		goal=0.
	# A quick look toward movement, then a slower return to scanning.
	var speed=5.6 if focused or h.glance_left>0. or h.sound_left>0. else 2.45
	h.head_yaw=move_toward(h.head_yaw,clampf(goal,-limit,limit),dt*speed)

func senses_at(d,p,low,noise,aware,fleeing):
	var diff=p-d.p
	var dist=diff.length()
	var urgent=not low and noise>25. and dist<=CLOSE_SPRINT
	if dist>valley.sight or (fleeing and not urgent):return null
	var offset=p-sight_eye(d)
	var facing=gaze(d).dot(Vector3(offset.x,0.,offset.z).normalized())
	var eye=hunter_eye(p,low)
	var reach=sight_limit(p,low,d.p)
	var seen=eye.distance_squared_to(d.p)<reach*reach and (dist<3.5 or facing>sight_dot(aware))
	var visibility=0.
	if seen:
		var head=sight_eye(d)
		if valley.clear_line(eye,head):
			visibility=valley.foliage_visibility(eye,head)
			if visibility>0. and low and noise<=0.:
				visibility*=1.-valley.enclosing_cover(eye)
				# Distant, still silhouettes lose contrast against partial cover.
				if visibility<=lerpf(.12,.82,smoothstep(25.,reach,dist)):visibility=0.
	return [visibility>0.,dist<=audible_steps(noise) and noise>0.,urgent,facing,reach,visibility]

func sense(d):
	var fleeing=d.hunt.mode=="escape"
	var best=INF
	var hunter=0
	var watch=0.
	var clue=d.p
	var sound_clue=false
	var loud=false
	var heard_at=d.p
	var visual=false
	var glance_score=0.
	var glance_id=0
	for id in players:
		var u=players[id]
		var diff=u.p-d.p
		var dist=diff.length()
		if u.hp<=0 or dist>valley.sight:
			d.traces.erase(id)
			continue
		var aware=d.hunt.quarry and d.prey==id and d.life==u.life
		# Another hunter cannot distract a raptor from confirmed prey.
		if d.hunt.quarry and not aware:continue
		var sample=senses_at(d,u.p+UP*u.get("lift",0.),u.low,u.noise,aware,fleeing)
		if sample==null:continue
		var seen=sample[0]
		var impact=u.get("crunch")
		var stepped=impact!=null and impact.life==u.life and elapsed<impact.until and d.p.distance_to(impact.origin)<=impact.reach
		var heard=sample[1] or stepped
		var sprint=(sample[1] and u.noise>25. and not u.low) or (stepped and impact.level==2)
		var source=impact.origin if stepped and not seen else u.p
		var urgent=sample[2]
		if fleeing and not seen:continue
		var facing=sample[3]
		var reach=sample[4]
		var trace=d.traces.get(id,{life=u.life,weight=0.,stamp=-100,p=u.p,v=Vector3.ZERO})
		if trace.life!=u.life:
			d.traces.erase(id)
			continue
		if seen:
			var gap=(tick-trace.stamp)/60.
			var v=(u.p-trace.p)/maxf(.016,gap)
			v.y=0.
			# Sample only visible movement. Hold the last point across brief
			# occlusion, without following a hidden hunter's transform.
			var moving_target=u.noise>0. or (gap<.25 and v.length_squared()>.16)
			var following=d.hunt.glance_left>0. and d.hunt.glance_id==id
			if not aware and not fleeing and moving_target and (following or facing<DIRECT_DOT):
				var priority=(3. if following else 1.)*(1.+u.noise/40.)/maxf(dist,4.)
				if priority>glance_score:
					glance_score=priority
					glance_id=id
			trace.v=trace.v.lerp(v.limit_length(7.6),.57) if gap<.25 else Vector3.ZERO
			trace.p=u.p
			trace.stamp=tick
			var duration=recognition_time(dist,reach,facing,u.low,u.noise)
			# A loud sprint still gives away the sound source immediately.
			# Accumulate visual evidence through foliage even during a sprint.
			var instant=(urgent or sprint) and sample[5]>=.999
			trace.weight=1. if instant else minf(1.,trace.weight+.1*sample[5]/duration)
		elif heard:
			trace.weight=minf(.48,trace.weight+(.25 if stepped and impact.level==1 else (.26 if urgent else .11)))
		else:trace.weight=maxf(0.,trace.weight-.085)
		d.traces[id]=trace
		# A walking contact counts even during a glimpse too brief to identify.
		var evidence=maxf(trace.weight,.25 if stepped and impact.level==1 else 0.)
		if (seen or heard) and (evidence>watch or aware):
			watch=evidence
			clue=source
			sound_clue=heard
		# Scans, charge sounds and speech give fixed clues. They add no visual
		# evidence and cannot trigger the close sprint attack.
		for pulse in [u.get("scan_noise"),u.get("charge_noise"),u.get("voice_noise"),u.get("radio_noise"),u.get("switch_noise")]:
			if pulse!=null and pulse.life==u.life and elapsed<pulse.until and not fleeing and not pulse.listeners.has(d.id):
				if d.p.distance_squared_to(pulse.origin)<=pow(pulse.get("radius",SCAN_HEARING),2):
					pulse.listeners[d.id]=true
					if not sprint and not (aware and seen) and (watch<.5 or aware):
						watch=.5
						clue=pulse.origin
						sound_clue=true
		if aware and not seen:continue
		var investigating=d.hunt.mode=="search" or d.hunt.sound_only
		var recognized=seen and (aware or trace.weight>=1. or (investigating and sample[5]>=.999))
		if not sprint and not recognized:continue
		if d.fury>0 and d.prey!=id:continue
		var cost=dist*(.25 if urgent else (.54 if aware else 1.))
		if cost<best:
			best=cost
			hunter=id
			visual=recognized
			loud=sprint
			heard_at=source
	if glance_id and not hunter:
		d.hunt.glance_at=d.traces[glance_id].p
		d.hunt.glance_id=glance_id
		d.hunt.glance_left=.72
	if hunter:
		d.hunt.glance_left=0.
		var new_target=d.mem<=0 or d.prey!=hunter or d.life!=players[hunter].life
		var h=d.hunt
		var committed=d.fury>0. or d.lunge>0. or d.charge>0. or (not new_target and h.mode=="rush")
		alert(d,hunter,SOUND_MEMORY if loud else 4.5,false)
		if d.prey!=hunter:return
		if visual:
			if not h.quarry:h.last_direction=h.flat(d.goal-d.p)
			h.quarry=true
			d.track=d.traces[hunter].v
			if d.track.length_squared()>1.:h.last_direction=h.flat(d.track)
			d.fresh=.17
			h.facing=Vector3.FORWARD.rotated(UP,players[hunter].a)
			h.sound_only=false
		else:
			# Never infer heading, velocity or a new position from silence.
			d.goal=heard_at
			d.track=Vector3.ZERO
			d.fresh=0.
			if new_target:h.sound_only=true
		if committed:return
		if not visual:h.listen_at(d,heard_at)
		var gap=d.p.distance_to(d.goal)
		if loud and visual and gap<=CLOSE_SPRINT:
			h.mode="rush"
			h.freeze=0.
			h.rest=0.
			d.reaction=0.
			return
		if new_target:
			h.begin(d,players[hunter].a if visual else d.a,loud)
			h.next_breath=cue_rng.randf_range(3.8,6.5)
			h.next_leaves=cue_rng.randf_range(2.8,4.6)
		elif loud and h.mode=="stalk":
			h.sprint_clue=true
	elif d.hunt.quarry:
		# Hidden prey can give away a new position by making a sound.
		if sound_clue:
			d.fresh=0.
			d.track=Vector3.ZERO
			d.hunt.listen_at(d,clue)
			if d.hunt.mode=="search":
				d.hunt.investigate(d,clue,false)
			else:
				if d.goal.distance_squared_to(clue)>9.:
					d.hunt.replan=0.
					d.hunt.rest=0.
				d.goal=clue
	elif not fleeing and sound_clue and watch>.16 and d.hunt.sound_only and d.mem>0. and d.hunt.mode=="stalk":
		# A quieter second noise can redirect a sprint investigation.
		d.hunt.listen_at(d,clue)
		if d.goal.distance_squared_to(clue)>9.:
			d.hunt.replan=0.
			d.hunt.rest=0.
		d.goal=clue
	elif not fleeing and d.mem<=0 and watch>.16:
		if sound_clue:
			d.hunt.listen_at(d,clue)
			d.hunt.investigate(d,clue)
			return
		if d.hunt.mode=="search":return
		if d.look<=0:d.pause9=.78
		d.look=1.45
		d.goal=clue

# 0: long leap. 1: short intercept. 2: check stride, then spring.
func choose_attack(d):
	var cross=absf(d.track.dot(Vector3.RIGHT.rotated(UP,d.a)))
	var roll=randf()
	d.attack=0 if roll<(.22 if cross>2 else .42) else (1 if roll<.70 else 2)
	d.check=.10 if d.attack==2 else 0.
	d.commit=[8.8,5.15,6.8][d.attack]+randf_range(-.55,.55)
	d.charge=1.48
var caller=preload("res://scripts/raptors/caller.gd").new()
var device=preload("res://scripts/ui/field_caller.gd").new()
var caller_previous=0
var caller_open=false
const CALLER_SOUNDS=[
	preload("res://audio/caller0.wav"),
	preload("res://audio/caller.wav"),
	preload("res://audio/caller2.wav")]
var caller_players={}

func stow_caller(restore=true):
	caller_open=false
	if restore and caller_previous:
		var saved=previous_gear
		draw_gear(caller_previous,slot)
		previous_gear=saved

func sound_caller(me):
	if not me or me.hp<=0:return
	device.press_time=.34
	if multiplayer.is_server():use_caller(1,me.life)
	else:request_call.rpc_id(1,epoch)

@rpc("any_peer","reliable")
func request_call(life:int):
	if multiplayer.is_server():use_caller(multiplayer.get_remote_sender_id(),life)

func use_caller(id,life):
	var u=players.get(id)
	if practice or not u or u.life!=life or u.hp<=0 or restrained(u):return
	# Choose once on the host so every hunter hears the same take.
	if not u.has("call_bag") or u.call_bag.is_empty():
		u.call_bag=range(CALLER_SOUNDS.size())
		u.call_bag.shuffle()
		if u.call_bag.back()==u.get("last_call",-1):u.call_bag.reverse()
	u.last_call=u.call_bag.pop_back()
	hunt_event(caller_sound,id,u.p,u.last_call)
	for d in pack:caller.hear(d,u.p,elapsed,valley)

@rpc("authority","call_local","reliable")
func caller_sound(id:int,source:Vector3,take:int):
	var own=id==multiplayer.get_unique_id()
	# One speaker per hunter. Fade the previous take on rapid presses.
	var previous=caller_players.get(id)
	if is_instance_valid(previous):
		var fade=previous.create_tween()
		fade.tween_property(previous,"volume_db",-60.,.04)
		fade.tween_callback(previous.queue_free)
	caller_players.erase(id)
	if own or pos.distance_to(source)<=caller.RANGE:
		caller_players[id]=sample_sound(CALLER_SOUNDS[take],source,own,-8. if own else -10.,1.,caller.RANGE,false,true)

const CONTACT_RANGE=320.
const CONTACT_CALLS=[
	preload("res://audio/raptors/contact0.wav"),
	preload("res://audio/raptors/contact1.wav"),
	preload("res://audio/raptors/contact2.wav")]

# Only the host advances this clock, during undisturbed patrol or rest.
# Keep the charge warning independent of these quiet calls.
func roaming_voice(d,dt):
	if d.hp<=0 or d.hunt.mode!="roam" or d.mem>0 or d.cry>0 or d.stun>0 or d.cool>0 or d.lunge>0 or d.look>0:return
	if not d.has("call_wait"):d.call_wait=cue_rng.randf_range(12.,52.)
	d.call_wait-=dt
	if d.call_wait>0:return
	d.call_wait=cue_rng.randf_range(48.,96.)
	# Give each local caller a clear window, including its hunting partner.
	for other in pack:
		if other==d or other.hp<=0:continue
		if other.p.distance_squared_to(d.p)<CONTACT_RANGE*CONTACT_RANGE and elapsed-other.get("called_at",-100.)<14.:
			d.call_wait=cue_rng.randf_range(15.,25.)
			return
	voice(d)

func voice(d):
	d.called_at=elapsed
	d.call_take=(d.call_take+cue_rng.randi_range(1,2))%3 if d.has("call_take") else cue_rng.randi_range(0,2)
	hunt_event(contact_call,d.hunt.eye(d),d.call_take,cue_rng.randf_range(.87,1.04))

@rpc("authority","call_local","reliable")
func contact_call(origin:Vector3,take:int,pitch_scale:float):
	if DisplayServer.get_name()=="headless":return
	var listener=cam.global_position
	var distance=origin.distance_to(listener)
	if distance>=CONTACT_RANGE:return
	# Sample ridges only. Trees should not silence long-range calls.
	var gain=-6.-.021*distance
	for i in range(1,16):
		var point=origin.lerp(listener,i/16.)
		if valley.h(point.x,point.z)>point.y+2.:
			gain-=5.
			break
	await get_tree().create_timer(distance/SOUND_SPEED).timeout
	if playing and not closing:
		sample_sound(CONTACT_CALLS[take],origin,false,gain,pitch_scale,CONTACT_RANGE,true,true)

# Trigger before the leap, including close ambushes that skip the windup.
func rush_warning(d,closing):
	if not closing:
		d.warned=false
		return
	# A long pursuit can start outside audible range. Keep the warning
	# pending until it carries to the target, even after a wound call.
	if not d.get("warned",false) and d.p.distance_to(d.goal)<=RUN_REACH:
		hunt_event(cue,"rush",d.p,0)
		d.cry=3.
		d.warned=true
		d.warn_until=elapsed+.38

const MAUL_TIME=3.
const GET_UP=.85
const BITES=[preload("res://audio/raptors/bite0.wav"),preload("res://audio/raptors/bite1.wav"),preload("res://audio/raptors/bite2.wav")]

func pounce(d,id):
	var u=players[id]
	var to=u.p-d.p
	to.y=0.
	var landing=raptor_move(d.p,u.p-to.normalized()*1.34)
	if not bite_clear(landing,u) or landing.distance_to(u.p)>1.85:return false
	d.a=atan2(-to.x,-to.z)
	d.p=landing
	d.prey=id
	d.life=u.life
	d.hunt.quarry=true
	d.maul=0.
	d.damage_rate=u.hp/MAUL_TIME
	d.lunge=0.
	d.speed=0.
	d.charge=0.
	d.check=0.
	set_gear(id,0,u.slot)
	reset_jump(u)
	u.erase("journey")
	u.noise=0.
	u.low=false
	u.calling=false
	u.radio_held=false
	u.a=d.a+PI
	u.pin=0.
	hunt_event(cue,"pounce",u.p,id)
	return true

func release_pin(d):
	var u=players.get(d.prey)
	if u and u.life==d.life and u.has("pin"):
		u.erase("pin")
		if u.hp>0.:u.recovery=0.
	d.erase("maul")
	d.erase("damage_rate")
	if d.hp>0.:
		d.hunt.flee_from(d,valley,Vector3.BACK.rotated(UP,d.a),null,false)

func maul_tick(d,dt):
	var u=players.get(d.prey)
	if not u or u.life!=d.life or u.hp<=0. or not u.has("pin") or d.hp<=0.:
		release_pin(d)
		return
	var previous=d.maul
	d.maul+=dt
	u.pin=d.maul
	for i in 4:
		var contact=.4+.75*i
		if previous<contact and d.maul>=contact:
			hunt_event(cue,"bite",u.p,d.prey,i%3)
	u.hp-=d.damage_rate*dt
	if d.maul>=MAUL_TIME-.00001 or u.hp<=0.:
		down_hunter(u,Vector3.ZERO)
		release_pin(d)

func think(d,dt):
	move_raptor(d,dt)
	if d.hp>0.:turn_head(d,dt)

func raptor_step(p):
	return valley.walk(p,true,.51)

func raptor_move(before,target):
	# Even lunges and delayed simulation ticks must cross a solid in
	# increments smaller than the animal's radius.
	var delta=target-before
	delta.y=0.
	var count=maxi(1,ceili(delta.length()/.22))
	var p=before
	for i in count:
		var next=raptor_step(p+delta/count)
		if Vector2(next.x-p.x,next.z-p.z).length_squared()>.28*.28:break
		if valley.push_stones(next,.50)!=next:break
		if valley.district and valley.district.crosses_model(p,next):break
		p=next
	return p

func bite_clear(p,u):
	var feet=u.p+UP*u.get("lift",0.)
	if not valley.clear_line(p+UP,feet+UP):return false
	# A head ray can clear a low wall while the body is still behind it.
	if valley.district:
		if absf(feet.y-p.y)>1.12:return false
		if valley.district.blocked(p+UP*.23,feet+UP*.23):return false
	return true

func follow_structure(d,dt):
	if d.prey==0 or d.hunt.mode=="escape" or d.stun>0 or d.cool>0 or d.lunge>0 or d.reaction>0:
		d.erase("route")
		return false
	if d.mem<=0 and not d.has("route"):return false
	# Keep ordinary hunting tactics on unobstructed ground.
	if not d.has("route"):
		if d.get("route_retry",0.)>elapsed:return false
		if not valley.district.near_structure(d.p,d.goal):
			d.route_retry=elapsed+.25
			return false
		if absf(d.p.y-d.goal.y)<.4 and bite_clear(d.p,{"p":d.goal}):
			d.route_retry=elapsed+.12
			return false
	if d.p.distance_to(d.goal)<2.85 and bite_clear(d.p,{"p":d.goal}):
		d.erase("route")
		return false
	# Use only the last seen or heard position. Finish investigating that
	# location even when the hunter moves silently out of sight.
	if not d.has("route") or d.route.goal.distance_to(d.goal)>1.1:
		var path=valley.district.pursuit_path(d.p,d.goal)
		if path.is_empty():
			d.erase("route")
			d.route_retry=elapsed+.32
			return false
		d.route={points=path,index=0,goal=d.goal,until=elapsed+9.}
	var route=d.route
	while route.index<route.points.size() and d.p.distance_to(route.points[route.index])<.17:
		route.index+=1
	if route.index>=route.points.size() or elapsed>=route.until:
		d.erase("route")
		return false
	d.waypoint=route.points[route.index]
	var diff=d.waypoint-d.p
	diff.y=0.
	d.steering=diff.normalized()
	d.a=rotate_toward(d.a,atan2(-diff.x,-diff.z),dt*8.)
	var before=d.p
	var speed=6.8*d.mobility*smoothstep(-.18,.8,Vector3.FORWARD.rotated(UP,d.a).dot(d.steering))
	d.p=raptor_move(d.p,before+d.steering*minf(diff.length(),dt*speed))
	d.speed=before.distance_to(d.p)/dt
	d.phase+=dt*gait.phase(d.speed)
	d.avoid=0.
	d.charge=0.
	return true

func move_raptor(d,dt):
	d.activity=0
	# A stopped animal has no active waypoint, even if a previous plan remains.
	d.waypoint=d.p
	d.steering=Vector3.ZERO
	if d.has("maul"):
		if d.hp>0:bleed(d,dt)
		if d.has("maul"):maul_tick(d,dt)
		return
	if d.hp<=0:
		d.dead-=dt
		if d.dead<=0 and players.values().all(func(u):return u.p.distance_to(d.home)>valley.sight+85.):pack[d.id]=beast(d.id)
		return
	bleed(d,dt)
	if d.hp<=0:return
	d.mem-=dt
	d.fury-=dt
	d.cool-=dt
	d.stun-=dt
	d.charge-=dt
	d.cry-=dt
	d.avoid-=dt
	d.reaction-=dt
	if d.lunge>0:
		d.lunge-=dt
		if d.lunge<=0:
			d.charge=0.
			d.cool=.74
			d.side*=-1
	if d.prey and (not players.has(d.prey) or players[d.prey].hp<=0 or players[d.prey].life!=d.life):
		d.mem=0.
		d.hunt.quarry=false
		d.hunt.mode="roam"
		d.goal=d.home
		d.fury=0.
		d.prey=0
		d.charge=0.
		d.lunge=0.
	d.look-=dt
	d.pause9-=dt
	d.fresh-=dt
	if (tick+d.id)%6==0:sense(d)
	caller.update(self,d)
	if d.hunt.turn_to_sound(d,dt):return
	if d.hunt.mode=="stalk" and (tick+d.id)%6==0:
		d.hunt.watch(d,players,valley,tick)
	if valley.district and follow_structure(d,dt):return
	var tactical=d.hunt.plan(d,valley,dt)
	rush_warning(d,tactical<0 and d.mem>0 and d.cool<=0 and d.stun<=0)
	if d.get("warned",false) and elapsed<d.get("warn_until",0.) and d.p.distance_to(d.goal)<5.:
		# Give point-blank encounters a visible windup before the leap.
		d.speed=0.
		d.a=rotate_toward(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z),dt*7.)
		return
	if d.hunt.stopped:
		d.speed=0.
		return
	# Back into cover without turning away or carrying forward momentum.
	if tactical>0. and d.hunt.mode=="stalk" and d.hunt.duck:
		var start=d.p
		d.waypoint=d.hunt.point
		d.steering=start.direction_to(d.waypoint)
		d.p=raptor_move(d.p,start.move_toward(d.waypoint,tactical*dt*d.mobility))
		d.speed=start.distance_to(d.p)/dt
		d.phase+=dt*gait.phase(d.speed)
		d.a=rotate_toward(d.a,atan2(d.p.x-d.goal.x,d.p.z-d.goal.z),dt*5.)
		return
	if tactical<0 and d.mem<=0 and d.look>0 and d.lunge<=0 and d.cool<=0:
		var delta9=d.goal-d.p
		if d.pause9<=0 and delta9.length()>4.:d.waypoint=d.goal
		d.a=rotate_toward(d.a,atan2(-delta9.x,-delta9.z),dt*2.45)
		d.speed=move_toward(d.speed,2.35 if d.pause9<=0 and delta9.length()>4. else 0.,dt*9.)
		d.p=raptor_move(d.p,d.p+Vector3.FORWARD.rotated(UP,d.a)*dt*d.speed)
		d.phase+=dt*gait.phase(d.speed)
		return
	if tactical<0 and d.mem<=0:
		var resting=false
		if not caller.walking(d,territories,dt):
			resting=territories.roam(d,dt)
			if not d.has("reply"):roaming_voice(d,dt)
		d.prey=0
		d.steer=0.
		if resting:return
	elif d.has("range_plan"):
		d.range_plan.next=0.
		d.range_plan.pause=0.
	var destination=d.hunt.point if tactical>=0 else d.goal
	var to=destination-d.p
	to.y=0.
	var dist=to.length()
	var dir=to.normalized()
	var forward=Vector3.FORWARD.rotated(UP,d.a)
	var speed=1.38 if tactical<0 else tactical
	var turn=4.9
	if tactical>=0:
		turn=6.1 if d.hunt.mode=="escape" else 3.3
		speed*=smoothstep(-.05,.75,forward.dot(dir))
	elif d.mem>0:
		var wounded=d.fury>0
		var paired=d.partner>=0 and pack[d.partner].hp>0 and pack[d.partner].prey==d.prey and pack[d.partner].mem>0
		# Split the pack. One closes fast while the other makes a wider approach.
		var wide=paired and not wounded and (pack[d.partner].fury>0 or d.id%2==1)
		speed=16.7 if wounded else (13.7 if wide else 14.9)
		turn=lerpf(4.7,2.05,smoothstep(4.,16.,d.speed))
		# Keep a single approach side. A partner takes the wider route.
		var arc=(.38 if wide else d.arc)*d.side
		arc*=smoothstep(10.,27.,dist)
		d.steer=move_toward(d.steer,arc,dt*.85)
		if d.charge<=0 and d.cool<=0 and d.stun<=0 and d.reaction<=0 and dist<13. and dist>2 and forward.dot(dir)>.8 and d.fresh>0:
			choose_attack(d)
		if d.fresh>0 and d.lunge<=0:
			# Extrapolate only measured motion. Never read a hunter's input.
			var lead=clampf((dist-1.6)/17.+.064,.0,.61)
			if d.charge>0:lead*=[.22,1.02,.9][d.attack]
			destination+=d.track*lead
			dir=(to+d.track*lead).normalized()
		if d.charge>0:
			turn=5.9
			speed=19.8
			if d.check>0:
				d.check-=dt
				speed=3.2
			elif d.attack==1 and dist>6.:
				speed=12.2
			if dist<d.commit and d.check<=0 and d.lunge<=0 and d.speed>7. and forward.dot(dir)>.976:
				d.lunge=.53/d.mobility
		elif dist>9.:
			dir=dir.rotated(UP,d.steer)
		if d.fresh<=0 and d.fury<=0 and dist<3. and d.lunge<=0:
			d.speed=0.
			d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*3.)
			return
		if paired:
			var away=d.p-pack[d.partner].p
			if away.length()<5. and dist>6:dir=(dir+away.normalized()*.48*(1.-smoothstep(1.,5.,away.length()))).normalized()
	if d.lunge>0:
		speed=19.8
		dir=forward
		turn=.01
	# Brake on a miss, plant the feet and turn toward the last sighting.
	# A successful strike starts with a short backstep. Never steer tangentially.
	if d.cool>0:
		var before=d.p
		if d.cool>.75:
			d.p=raptor_move(d.p,d.p-forward*dt*3.45)
			d.speed=0.
		else:
			d.speed=move_toward(d.speed,0.,dt*68.)
			d.p=raptor_move(d.p,d.p+forward*dt*d.speed)
		if dist>.08:d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*5.3)
		d.phase+=dt*gait.phase(before.distance_to(d.p)/dt)
		d.avoid=0.
		return
	if d.reaction>0:
		d.speed=move_toward(d.speed,0.,dt*17.)
		d.a=rotate_toward(d.a,atan2(-to.x,-to.z),dt*3.5)
		d.p=raptor_move(d.p,d.p+forward*dt*d.speed)
		d.phase+=dt*gait.phase(d.speed)
		return
	# Limit the turning radius before committing to the final leap. The
	# raptor must be able to face a nearby hunter even if they step past it.
	if tactical<0 and d.mem>0 and d.lunge<=0:
		var facing=forward.dot(dir)
		var proximity=1.-smoothstep(6.,16.,dist)
		turn=maxf(turn,lerpf(3.1,6.3,proximity))
		if facing<.8:
			d.charge=0.
			speed*=smoothstep(.24,.81,facing)
			d.speed=minf(d.speed,speed+dist*.32)
		if dist<6.:
			speed=minf(speed,maxf(1.45,dist*2.3))
		if dist<2.8 and facing<.8:
			d.speed=0.
			speed=0.
		if dist<.62:
			d.p=raptor_move(d.p,d.p-forward*dt*2.3)
	if d.stun>0:
		speed=0.
		turn=7.
	if d.avoid<=0 and d.lunge<=0:
		var probe=d.p+dir*clamp(d.speed*.14+.55,.58,2.65)
		var pushed=raptor_step(probe)
		if Vector2(pushed.x-probe.x,pushed.z-probe.z).length()>.025:
			d.avoid=.19
			d.veer=1 if dir.cross(probe-pushed).y<0 else -1
	if d.avoid>0 and d.lunge<=0:
		dir=dir.rotated(UP,d.veer*.59*smoothstep(0.,.15,d.avoid))
		turn=3.6
	if speed>0.:
		d.waypoint=destination if d.lunge<=0. else d.p+dir*speed*d.lunge
		d.steering=dir
	if forward.dot(dir)<-.1 and d.charge<=0:speed*=.2
	d.a=rotate_toward(d.a,atan2(-dir.x,-dir.z),dt*turn)
	d.speed=move_toward(d.speed,speed*d.mobility,dt*(49 if d.stun>0 else 39))
	forward=Vector3.FORWARD.rotated(UP,d.a)
	var next=raptor_move(d.p,d.p+forward*dt*d.speed)
	if d.speed>1 and next.distance_to(d.p)<dt*d.speed*.42:
		d.avoid=.26
		d.veer=d.side
		d.steering=forward.rotated(UP,d.veer*1.39)
		next=raptor_move(d.p,d.p+d.steering*dt*d.speed)
	d.phase+=dt*gait.phase(minf(d.speed,next.distance_to(d.p)/dt))
	d.p=next
	if tactical<0 and d.mem>0 and d.cool<=0 and d.stun<=0 and d.get("warned",false) and elapsed>=d.warn_until:
		for id in players:
			var u=players[id]
			if u.hp<=0 or restrained(u):continue
			if (u.p-d.p).normalized().dot(forward)>.56 and (d.p+forward*.96).distance_to(u.p)<1.13 and bite_clear(d.p,u):
				if pounce(d,id):break
func attack_pose(d):
	if d.has("maul"):return 32.+d.maul
	if d.activity>0:return 12.+d.activity
	if d.hunt.mode=="stalk" and d.hunt.posture!=0:return 8.+d.hunt.posture
	if d.charge<=0:return 0.
	if d.attack==1:return -d.charge
	if d.check>0:return 2.+d.check
	return d.charge
# Debug clients need the actual decisions. Normal snapshots only carry
# a bearing, and must stay below the transport packet limit.
var route_clients={}
@rpc("any_peer","reliable")
func request_routes(enabled:bool):
	var peer=multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not players.has(peer):return
	if enabled:route_clients[peer]=true
	else:route_clients.erase(peer)
@rpc("authority","call_remote","unreliable_ordered",2)
func receive_routes(points:PackedVector3Array):
	if debug_panel.flags[4] and points.size()==pack.size()*3:
		debug_panel.remote=points
		debug_panel.received_at=elapsed
func send_routes():
	var points=PackedVector3Array()
	for d in pack:
		points.append(d.goal)
		points.append(d.waypoint)
		points.append(Vector3(d.steering.x,debug_panel.clue_type(d),d.steering.z))
	for peer in route_clients.keys():
		if not players.has(peer):route_clients.erase(peer)
		else:receive_routes.rpc_id(peer,points)
@rpc("authority","call_local","reliable")
func perimeter_warning(active:bool):
	if closing or replay_offered:return
	ui.move_child(perimeter,-1)
	perimeter.warn(active)

@rpc("authority","call_local","reliable")
func airstrike(id:int,at:Vector3,forward:Vector3):
	if closing or replay_offered:return
	perimeter.launch(self,id,at,forward)

func check_perimeter(id,u):
	if practice:return
	var outside=u.hp>0 and valley.outside_hunt(u.p)
	if outside!=u.has("return_by"):
		if outside:u.return_by=elapsed+perimeter.GRACE
		else:u.erase("return_by")
		if id==1:perimeter_warning(outside)
		else:perimeter_warning.rpc_id(id,outside)
	elif outside and elapsed>=u.return_by:
		# Commit on the host. No late movement or travel can dodge the flyover.
		u.erase("return_by")
		hunt_event(airstrike,id,u.p,Vector3.FORWARD.rotated(UP,u.a))
		down_hunter(u,Vector3.ZERO,"Reserve security")

func restrained(u):
	return u.has("pin") or u.has("recovery")

# Living hunters cannot move during the pin or rise. Use negative mobility
# values for the two clocks without expanding the unreliable snapshot.
func hunter_state(u):
	if u.hp<=0:return death_state(u)
	if u.has("pin"):return -1.-u.pin
	if u.has("recovery"):return -5.-u.recovery
	return u.mobility

func server(dt):
	if practice and exam.visible:return
	ballistics(dt)
	if practice:reports.clear()
	else:propagate(dt)
	for hunter_id in players:
		var u=players[hunter_id]
		if u.has("recovery"):
			u.recovery+=dt/GET_UP
			if u.recovery>=1.:u.erase("recovery")
		if friendly_fire:bleed_hunter(u,dt)
		update_travel(u,hunter_id)
		check_perimeter(hunter_id,u)
		if u.has("scan_wave"):scan_animals(hunter_id,u)
		if hunter_id!=1 and jump_tick(u,u.p,dt):
			record_contact(u,u.p,1,[0.,18.,0.])
		if u.noise>0 and u!=players.get(1) and Time.get_ticks_msec()-u.stamp>200:u.noise=0.
		u.cd-=dt
		update_actions(hunter_id,u,dt)
		if u.reload>0:
			u.reload-=dt
			if u.reload<=0:
				var profile=weapons[u.slot]
				u.ammo=mini(u.ammo+1,profile.capacity) if profile.single_load else profile.capacity
				u.reload=0.
				if u.ammo<profile.capacity:
					u.reload=profile.reload_next
					hunt_event(cue,"bolt",u.p,hunter_id,u.slot,-u.ammo-1)
		elif u.gear==1 and u.hp>0 and u.cd<=0. and u.ammo<weapons[u.slot].ammo_cost:
			# Start after the last action cycles. The normal reload path also
			# waits for venting and broadcasts the cue for every hunter.
			fire(hunter_id,Vector3.FORWARD,true)
	if practice:
		practice.advance(dt)
		trails.pending.clear()
		return
	for d in pack:
		var before=d.p
		think(d,dt)
		raptor_surface(d,before)
		record_tracks(d)
	if tick%9==0 and not trails.pending.is_empty():
		if players.size()>1:
			for start in range(0,trails.pending.size(),224):
				guest_event(receive_marks,trails.pending.slice(start,start+224),elapsed)
		trails.pending=PackedFloat32Array()
	if tick%3==0 and not route_clients.is_empty():send_routes()
	if tick%3==0 and players.size()>1:
		var data=PackedFloat32Array()
		# Slot 8 carries mobility while alive and the fall velocity after death.
		for u in players.values():
			data.append_array(PackedFloat32Array([u.p.x,u.p.y,u.p.z,u.a,u.hp,u.score,u.ammo,u.reload,hunter_state(u),u.life,float(u.low)*2.+u.get("lift",0.),equipment_word(u)]))
		for d in pack:
			data.append_array(PackedFloat32Array([d.p.x,d.p.y,d.p.z,d.a,d.hp,-d.phase if d.hunt.mode=="stalk" else d.phase,d.speed,attack_pose(d),d.dead if d.hp<=0. else d.hunt.head_yaw,d.lunge if d.lunge>0 else -maxf(0.,d.cool),atan2(d.p.x-d.goal.x,d.p.z-d.goal.z) if d.mem>0 else 10.]))
		# Six four-bit perception states fit exactly in one float32. Keep the
		# four-hunter snapshot below the ENet unreliable packet limit.
		var order=players.keys()
		var states=0
		for d in pack:
			var target=order.find(d.prey)+1 if d.hunt.quarry and players.has(d.prey) and d.life==players[d.prey].life else 0
			states|=(target+(8 if d.hunt.mode=="escape" or (target>0 and d.fresh>0.) else 0)) << (4*(d.id%6))
			if d.id%6==5 or d.id==pack.size()-1:
				data.append(float(states))
				states=0
		var net=multiplayer.multiplayer_peer
		for peer in multiplayer.get_peers():
			if not players.has(peer):continue
			var online=net.has_peer(peer) if net is InvitePeer else net.get_peer(peer).get_state()==ENetPacketPeer.STATE_CONNECTED
			if online:
				snapshot.rpc_id(peer,PackedInt64Array(players.keys()),data)
const RUN_STEPS=[preload("res://audio/raptors/stride0.wav"),preload("res://audio/raptors/stride1.wav"),preload("res://audio/raptors/stride2.wav")]
const RUN_REACH=78.
func run_gain(distance):
	return -1.-12.*smoothstep(2.,54.,distance)

func remote_footstep(feet,u,velocity,side):
	var speed=velocity.length()
	if u.hp<=0 or u.get("lift",0.)>0. or speed<=.1:return
	var fast=speed>5. and not u.low
	var level=0 if u.low else (2 if fast else 1)
	var boot=boot_contact(feet,velocity,u.a,side,fast)
	var gain=[-20.,-9.,-6.][level]
	var rate=cue_rng.randf_range(1.,1.14)
	if splash(boot,false,[-20.,-11.,-7.][level],rate,42.,false,u.low,velocity,1.32 if fast else 1.):return
	var reach=[9.,24.,36.][level]
	if boot.distance_squared_to(pos)<reach*reach:
		sample_sound(sounds[cue_rng.randi_range(0,sounds.size()-1)],boot,false,gain,rate,reach,true,true)

func animate(dt):
	for i in pack.size():
		var d=pack[i]
		var r=models[i]
		var distance=d.p.distance_to(cam.position)
		r.visible=(distance<valley.sight+9. and d.hp>0) if playing else i==0
		# The host also poses animals near remote players for authoritative shots.
		if not r.visible and (not playing or not multiplayer.is_server() or d.hp<=0 or not players.values().any(func(u):return u.p.distance_squared_to(d.p)<pow(maxf(valley.sight,PROJECTILE_RANGE)+10.,2.))):continue
		var slope=Vector3.FORWARD.rotated(UP,d.a)
		var tilt=clamp((valley.floor_at(d.p+slope).y-valley.floor_at(d.p-slope).y)*.31,-.25,.25)
		var bank=clamp(angle_difference(r.rotation.y,d.a)*1.87,-.23,.23) if d.speed>6 else 0.
		var base=d.p
		var prior=r.get_meta("gait_base",r.position)
		if not multiplayer.is_server() and prior.distance_to(d.p)<3.:
			var smooth=prior.lerp(d.p,minf(1.,dt*27.))
			base=Vector3(smooth.x,d.p.y,smooth.z)
		d.flinch_time=maxf(0.,d.flinch_time-dt)
		if d.flinch_time>0.:
			var local=d.flinch.rotated(UP,-d.a)
			var t=d.flinch_time/.26
			var reflex=sin(PI*t)*t*.012
			bank-=local.x*reflex
			tilt+=local.z*reflex
		d.sneak=move_toward(d.sneak,1. if d.hunt.mode=="stalk" else 0.,dt*3.)
		gait.pose(d,r,base,tilt,lerpf(r.get_meta("gait_bank",r.rotation.z),bank,minf(1.,dt*11.)),valley,elapsed)
		if playing and (d.speed>.45 or d.cool>.71) and int(d.phase/PI)!=r.get_meta("stride",0):
			var contact=int(d.phase/PI)
			r.set_meta("stride",contact)
			if distance<(RUN_REACH if d.speed>=6. else 42.) and d.lunge<=0:
				var plant=r.get_node("FootL" if contact%2 else "FootR").global_position
				plant.y=maxf(d.p.y,valley.h(plant.x,plant.z))
				if d.speed>=6.:
					var gain=run_gain(distance)
					if not splash(plant,false,gain,cue_rng.randf_range(.78,.9),RUN_REACH,true,false,slope,1.5):
						sample_sound(RUN_STEPS[contact%3],plant,false,gain,cue_rng.randf_range(.94,1.06),RUN_REACH,true,true)
				else:
					# Bring close footfalls forward without extending their reach.
					var gain=-11. if d.hunt.mode=="stalk" else (-1. if d.speed<3 else 1.)
					var rate=cue_rng.randf_range(.72,.91)
					if not splash(plant,false,gain,rate,42.,false,false,slope,1.14):
						sample_sound(sounds.pick_random(),plant,false,gain,rate,42.,true)
		var skull=r.get_node("Skull")
		if playing:
			var chest=r.get_node("Core").global_transform*Vector3(0.,0.,-.65)
			d.chest_offset=(chest-base).rotated(UP,-d.a)
			d.eye_offset=(skull.global_transform*Vector3(0.,.03,-.16)-base).rotated(UP,-d.a)
		var jaw=r.get_node("Jaw")
		if not playing:
			skull.rotation.y=-.042+.075*sin(elapsed*1.45)
			skull.rotation.x=.072+sin(elapsed*2.)*.051
			jaw.position=skull.position+skull.basis*Vector3(0,-.1,-.15)
			jaw.basis=skull.basis*Basis(Vector3.RIGHT,-.08-.34*pow(.5+.5*cos(elapsed*1.72),3.))
			r.rotation.x+=.018*sin(elapsed*2.15)
			r.get_node("ArmL").rotation.x=.24
			r.get_node("ArmR").rotation.x=-.17
			r.get_node("Tail").rotation.x=-.22
			r.get_node("Tail").rotation.y=-.23+.10*sin(elapsed*1.1)
			r.get_node("ThighL").rotation.x=-.22
			r.get_node("ShinL").position=r.get_node("ThighL").position+Vector3(0,-.53,-.35).rotated(Vector3.RIGHT,-.22)
			r.get_node("FootL").position=r.get_node("ShinL").position+r.get_node("ShinL").basis*gait.CALF
		fold_jaw(r)
	for id in others.keys():
		if not players.has(id):
			others[id].queue_free()
			others.erase(id)
			peer_windup.erase(id)
	for id in players:
		var u=players[id]
		if id==multiplayer.get_unique_id() and u.hp>0 and not restrained(u):
			if others.has(id):
				others[id].queue_free()
				others.erase(id)
			continue
		if not others.has(id):
			var n=HUNTER.new()
			add_child(n)
			n.position=u.p
			n.setup(u.outfit)
			others[id]=n
			if hunter_marks.has(id):n.set_hits(hunter_marks[id])
		var other=others[id]
		var feet=u.p+UP*u.get("lift",0.)
		if perimeter.eliminated.has(id):
			var strike=perimeter.strikes.get(id)
			other.visible=strike!=null and strike.time<perimeter.PASS
			continue
		if u.hp<=0:
			if not other.rag:
				other.position=feet
				other.rotation.y=u.a
			other.step_pose(dt,u,weapons[u.slot],valley,Callable(),plasma_fx)
			continue
		if other.position.distance_to(feet)>3.:other.position=feet
		other.position=other.position.lerp(feet,min(1.,dt*19))
		other.rotation.y=u.a

		var peer_profile=weapons[u.slot]
		if other.get_meta("slot",-1)!=u.slot:
			var old=other.get_node_or_null("Held")
			if old:
				other.remove_child(old)
				old.queue_free()
			if peer_profile.world_model:
				var prop=peer_profile.world_model.instantiate()
				handling.apply_finish(prop)
				if peer_profile.energy_bolt:
					var flux=FLUX.new()
					# World GLB bakes the hunter hand offset into its vertices.
					flux.mount(prop,Vector3(.108,1.289,-.064)+peer_profile.muzzle,.76*peer_profile.model_scale)
				prop.name="Held"
				other.add_child(prop)
			other.set_meta("slot",u.slot)
			other.gun_pose=0.
			other.recoil=0.
		var swing=cos(other.cycle)
		other.step_pose(dt,u,peer_profile,valley,gun_blocked.bind(id))
		if restrained(u):
			other.position=feet
			other.pin(u.get("pin",MAUL_TIME),u.a-PI,u.get("recovery",0.))
			continue
		# Remote rigs alternate foot contact when the swing changes sign.
		if signf(swing)!=signf(cos(other.cycle)) and feet.distance_squared_to(pos)<42.*42.:
			remote_footstep(feet,u,other.velocity,signf(swing))
		if peer_profile.energy_bolt and peer_profile.world_model:
			var level=clampf((elapsed-peer_windup[id])/peer_profile.charge_seconds,0.,1.) if peer_windup.has(id) else 0.
			other.get_node("Held/Flux").advance(dt,level)
# Godot on macOS maps Control + primary mouse to secondary mouse.
func key(k):return float(Input.is_key_pressed(k))
func update_ambience(dt):
	if basin_audio and playing:
		basin_audio.advance(self,pos,dt)
		for old in [wind,birds]:
			if old.playing:
				old.volume_db-=dt*68.
				if old.volume_db<=-60.:old.stop()
	else:
		if playing and tick%12==0:
			var habitat=valley.zone(pos.x,pos.z)
			bird_level=lerpf(bird_level,.6+1.4*habitat.r-6.*habitat.g-12.*habitat.b,.18)
		wind.volume_db=move_toward(wind.volume_db,14.,dt*38.)
		birds.volume_db=move_toward(birds.volume_db,bird_level,dt*38.)

# Keep the fallen hunter in view without moving the camera through walls.
var fall_camera=null
var pin_camera=null
func frame_pin(u):
	var forward=Vector3.FORWARD.rotated(UP,u.a-PI)
	var focus=u.p+UP*.72-forward*.28
	var side=forward.cross(UP)
	# Keep one angle throughout the struggle, including the rise.
	if pin_camera==null:
		var best=-INF
		var sight=UP*.6
		for angle in [-1.,1.]:
			for height in [1.45,2.35]:
				for along in [1.05,-.75]:
					var offset=(side*angle*2.45+forward*along+UP*height).normalized()*3.15
					if not valley.clear_line(focus,focus+offset*1.06):continue
					var eye=focus+offset
					var score=valley.foliage_visibility(u.p+UP*.4,eye)+valley.foliage_visibility(focus-forward,eye)
					if score>best:
						best=score
						sight=offset
		if best==-INF:
			for i in range(10,1,-1):
				var offset=(side+UP)*.21*i
				if valley.clear_line(focus,focus+offset):
					sight=offset
					break
		cam.position=focus+sight
		cam.look_at(focus,forward if sight==UP*.6 else UP)
		pin_camera=cam.transform
	cam.transform=pin_camera
	cam.fov=68.

func frame_fall():
	if fall_camera==null:
		var focus=pos+UP*.8
		var best=0.
		for angle in [0.,PI/2.,-PI/2.,PI]:
			var back=Vector3.BACK.rotated(UP,yaw+angle)
			for step_out in range(12,0,-1):
				var offset=(back*3.+UP*1.15)*step_out/12.
				if offset.length()<=best:break
				var eye=focus+offset
				if eye.y>valley.h(eye.x,eye.z)+.18 and valley.clear_line(focus,eye+offset.normalized()*.18):
					best=offset.length()
					cam.position=eye
					cam.look_at(focus+back.cross(UP)*.64)
					fall_camera=cam.transform
					break
	if fall_camera!=null:cam.transform=fall_camera
	cam.fov=74.

func _physics_process(dt):
	if closing or replay_offered:return
	tick+=1
	elapsed+=dt
	if not echoes.is_empty():play_due()
	update_ambience(dt)
	if not playing:
		pack[0].phase=elapsed*1.45
		animate(dt)
		return
	var id=multiplayer.get_unique_id()
	if not players.has(id):return
	var u=players[id]
	if valley.reserve==valley.FRONTIER and valley.district:
		valley.district.advance_herd(dt)
		if multiplayer.is_server() and players.size()>1 and tick%120==0:
			guest_event(herd_clock,valley.district.herd_time)
	if wildlife:
		if multiplayer.is_server():
			if tick%15==0 or wildlife.animals.is_empty():wildlife.refresh(players)
			wildlife.advance(dt,elapsed,players)
			if tick%6==0:
				for peer in players:
					if peer!=1:fauna_frame.rpc_id(peer,wildlife.snapshot(players[peer].p))
		else:wildlife.interpolate(dt)
		if snow_tracks:snow_tracks.advance(wildlife,pos,dt)
	handling.arms.select(u.outfit)
	if elapsed>=overlay.inventory_until:preview=-1
	if not Input.is_mouse_button_pressed(1):consumed_click=false
	if epoch!=u.life or u.hp<=0:
		scanner.contacts.clear()
		overlay.travel_until=0.
		overlay.destination=null
		crouched=false
		preview=-1
	if epoch!=u.life or pos.distance_to(u.p)>2.5:
		if exam.visible:close_exam()
		sightings.dwell.clear()
		epoch=u.life
		local_jump.clear()
		pos=u.p
		valley.update_view(pos)
		pitch=0.
		if overlay.opened:toggle_map(false)
	if restrained(u):
		pos=u.p
		local_jump.clear()
		crouched=false
		if exam.visible:close_exam()
		if overlay.opened:toggle_map(false)
		overlay.travel_until=0.
		overlay.destination=null
		overlay.inventory_until=0.
		scanner.lower()
	if u.hp<=0 or last_hp<=0 or restrained(u):
		caller_open=false
		device.reset_screen()
		radio_held=false
		handset.lift=0.
		shell_count=0
		gear=0
		previous_gear=0
		raised=0.
		pending_gear=-1
	if pending_gear>=0:
		raised=move_toward(raised,0.,dt/(.15*sqrt(weapon.inertia())))
		if raised<=0.:
			draw_gear(pending_gear,pending_slot)
			pending_gear=-1
	elif device.lift<=0. and handset.lift<=0.:
		raised=move_toward(raised,1.,dt*(1./weapon.draw_time() if gear==1 else 4.))
	# The map owns the cursor and weapon controls, but leaves movement active.
	if u.hp<=0 and chat.entry.visible:chat.close()
	var can_move=u.hp>0 and not restrained(u) and not chat.entry.visible and not pause_menu.visible and not debug_panel.opened and not exam.visible and (overlay.opened or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)
	var live=can_move and not overlay.opened
	scanner.advance(self,can_move,dt)
	update_charge_ui(u,live,dt)
	tracking.update(self,live,dt)
	var manual_crouch=crouched and u.hp>0
	var low=manual_crouch or (live and tracking.reading!=null)
	overlay.local_low=low
	var run=can_move and key(KEY_SHIFT)>0 and not low and sprint_allowed()
	auto_wait=maxf(0.,auto_wait-dt)
	if live and not consumed_click and preview<0 and gear==1 and weapon.automatic and u.ammo>0 and u.reload<=0 and Input.is_mouse_button_pressed(1):request(false)
	var aiming_input=not consumed_aim and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var can_aim=live and scanner.lift<.08 and tracking.reading==null and gear==1 and raised>=1. and aiming_input and u.reload<=0
	can_aim=can_aim and (not weapon.manual_action or bolt_timer<weapon.interval*.26)
	aim=move_toward(aim,1. if can_aim else 0.,dt*(1. if can_aim else 1.42)/weapon.ads_time())
	var v=Vector3(key(KEY_D)-key(KEY_A),0,key(KEY_S)-key(KEY_W)).normalized().rotated(UP,yaw) if can_move else Vector3.ZERO
	var noise=0.
	var jumping=u if multiplayer.is_server() else local_jump
	landing_dip=move_toward(landing_dip,0.,dt*.62)
	if u.hp<=0:reset_jump(u)
	if jump_tick(jumping,pos,dt):
		landing_dip=.075
		play_clip("foot",pos,true,-6.,.88,false,v,1.45)
		if multiplayer.is_server():record_contact(u,pos,1,[0.,18.,0.])
	if v.length()>0:
		var pace=(2. if low else (7.6 if run else 4.3))*(1.-aim*.55)
		pace*=valley.slope_pace(pos,v)*u.mobility
		var before=pos
		pos=move_hunter(id,pos,pos+v*dt*pace,jumping)
		if practice:pos=pos.clamp(practice.LINE-Vector3.RIGHT*3.,practice.LINE+Vector3.RIGHT*3.)
		noise=STEP_NOISE[0 if low else (2 if run else 1)] if before.distance_squared_to(pos)>.000001 else 0.
		if jumping.has("rise"):noise=0.
		var old=step
		if not jumping.has("rise"):step+=minf(before.distance_to(pos),pace*dt*1.1)*PI/(1.35 if low else (2.67 if run else 1.93))
		if floor(old/PI)!=floor(step/PI):
			var step_db=-7.+linear_to_db(RUN_VOLUME) if run else -11.+linear_to_db(WALK_VOLUME)
			var boot=boot_contact(pos,v,yaw,1 if int(step/PI)%2 else -1,run)
			play_clip("foot",boot,true,-20. if low else step_db,randf_range(1.04,1.24),low,v,1.32 if run else 1.)
	if multiplayer.is_server():
		var from_p=u.p
		u.p=pos
		if not restrained(u):u.a=yaw
		u.pitch=pitch
		u.aiming=can_aim
		u.calling=caller_open and u.hp>0
		u.radio_held=radio_held and u.hp>0
		u.scanning=scanner.lift>.25 and not u.calling
		u.low=low
		u.noise=noise
		if not jumping.has("rise"):check_debris(id,u,from_p)
		server(dt)
	elif u.hp>0 and not restrained(u) and tick%2==0:move.rpc_id(1,pos,yaw,pitch,noise,low,epoch,can_aim,scanner.lift>.25,caller_open,radio_held)
	valley.update_view(pos)
	mist.material_override.set_shader_parameter("hunting",true)
	mist.update(valley)
	update_bodies(dt)
	if u.hp<=0 and exam.visible and not death_menu.visible:close_exam()
	if last_hp>u.hp:
		# Let the flash fade between hits even while blood loss continues.
		if u.hp<=0 or last_hp-u.hp>=4. or elapsed>=next_damage_flash:
			damage.color.a=.39 if u.hp<=0 or last_hp-u.hp>=4. else .12
			next_damage_flash=elapsed+1.2
		if u.hp<=0:
			pause_menu.hide()
			if overlay.opened:toggle_map(false)
			if debug_panel.opened:debug_panel.toggle()
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	last_hp=u.hp
	damage.color.a=move_toward(damage.color.a,0,dt*.91)
	var crouch=1. if manual_crouch else smoothstep(0.,1.,tracking.blend)
	cam.position=pos+UP*(jumping.get("lift",0.)-landing_dip+lerpf(1.67,1.04,crouch) if u.hp>0 else .45)
	moving=move_toward(moving,v.length(),dt*5.)
	var steady=aim>.88 and key(KEY_SHIFT)>0 and not recovering
	breath=clamp(breath+dt*(-.24 if steady else .155),0.,1.)
	if breath<=0:recovering=true
	if breath>.58:recovering=false
	var drift=(.004+.009*moving)*(.13 if steady else 1.)*(.58 if low else 1.)*aim
	response.advance(dt,weapon)
	cam.rotation=Vector3(pitch+sin(elapsed*2.3)*drift,yaw+sin(elapsed*1.41)*drift,0)+response.angle+response.tremor
	cam.position+=cam.basis*(response.slide+Vector3(.008*sin(step*.5),.009*cos(step),0.)*moving*(1.-aim)*raised)
	var t=smoothstep(0.,.77 if weapon.scoped else 1.,aim)
	var focus=smoothstep(.35,1.,aim) if weapon.scoped else t
	cam.fov=lerpf(74.,weapon.aim_fov,focus)-tracking.blend*11.
	if restrained(u):
		frame_pin(u)
	else:
		pin_camera=null
		if u.hp<=0 and not perimeter.filming():frame_fall()
	if gear==2 and not restrained(u) and device.lift<=0. and handset.lift<=0.:
		cam.fov=lerp(74.,rad_to_deg(2.*atan(tan(deg_to_rad(37.))/zoom)),smoothstep(0.,1.,raised))
		if tick%5==0:range_m=measure()
	kick=move_toward(kick,0.,dt*6.)
	blink.visible=kick>.71 and not weapon.energy_bolt
	blink.scale=Vector3.ONE*max(.01,kick*sqrt(weapon.power))
	flash.light_energy=kick*8*weapon.power if kick>.71 else charge_level*1.4
	if emitter:
		emitter.advance(dt,charge_level,aim)
		flash.light_color=Color("56ffb1")
	bolt_timer-=dt
	if reload_buffer and bolt_timer<=-.025:
		reload_buffer=false
		if u.hp>0 and gear==1:request(true)
	var progress=clampf(1.-bolt_timer/weapon.interval,0.,1.)
	if rack and progress>=(.46 if weapon.manual_action else .16):
		rack=false
		if gear==1:eject()
	if weapon.break_action and shell_count>0 and u.reload>0 and u.reload<=weapon.reload_first*.75:
		for j in shell_count:eject(true,j)
		shell_count=0
	var bob=Vector3(.012*sin(step*.5),.009*cos(step),.007*sin(step))*moving/weapon.inertia()
	var base=weapon.rest_position+bob+Vector3(.0016*sin(elapsed*1.3),.0027*sin(elapsed*2.3),0.)
	var push=minf(response.push,.082)*(1.-.33*t)
	gun.position=base.lerp(weapon.sight_position,t)+Vector3(0.,.16*push,push)
	gun.rotation=weapon.rest_rotation*(1.-t)+Vector3(push*1.32,-response.angle.y*.36,response.angle.z-moving*.016*sin(step)*(1.-t))
	# Probe the uncompressed barrel. Lower the idle weapon at close quarters
	# while keeping the sights aligned whenever the player aims.
	var blocked=false
	if gear==1 and u.hp>0 and raised>.8 and t<1.:
		var tip=cam.global_transform*(gun.transform*weapon.muzzle)
		blocked=gun_blocked(cam.global_position,tip,id)
	gun_tuck=move_toward(gun_tuck,1. if blocked else 0.,dt*(9. if blocked else 5.))
	var tuck=smoothstep(0.,1.,gun_tuck)*(1.-t)
	gun.rotation.x-=.50*tuck
	gun.position+=Vector3(-.035,-.047,.05)*tuck
	# Remote snapshots arrive at 20 Hz. Keep the hands moving between them.
	var remaining=u.reload if u.slot==slot and u.gear==1 else 0.
	if multiplayer.is_server() or remaining<=0. or shown_reload<=0. or reload_ammo!=u.ammo:
		shown_reload=remaining
	else:
		shown_reload=clampf(shown_reload-dt,maxf(.001,remaining-.065),remaining)
	reload_ammo=u.ammo
	handling.pose(gun,dt,shown_reload,u.ammo,progress,t,run,v.dot(cam.basis.x),step,moving,raised)
	gun.position.y-=.54*scanner.lift+.43*tracking.blend+.49*(1.-smoothstep(.0,.98,raised))
	gun.rotation.x-=.56*(1.-smoothstep(.0,.98,raised))
	handling.fit_sleeves()
	if caller_open or device.lift>0.:
		device.advance(dt,elapsed,step,moving,caller_open)
	if radio_held or handset.lift>0.:
		handset.advance(dt,elapsed,step,moving,radio_held,radio_on)
	handset.visible=handset.lift>0. and not caller_open and u.hp>0 and not overlay.opened
	device.visible=device.lift>0. and not radio_held and u.hp>0 and not overlay.opened
	var handheld=device.visible or handset.visible
	if handheld:scanner.hide()
	weapon_camera.fov=74. if handheld else cam.fov
	flash.position=gun.transform*blink.position
	glass.visible=gear==2 and not restrained(u) and not handheld and not overlay.opened
	optic.visible=gear==1 and not restrained(u) and weapon.scoped and aim>.49 and not overlay.opened and u.hp>0
	if optic.visible:optic.material.set_shader_parameter("focus",aim)
	gun.visible=u.hp>0 and not restrained(u) and not handheld and not overlay.opened and gear==1 and (not weapon.scoped or aim<.69)
	hud.text=""
	trails.refresh(pos,elapsed)
	debris.refresh(pos)
	overlay.queue_redraw()
	if players.size()>1 and not chat.entry.visible and Input.is_key_pressed(KEY_TAB):
		hud.text="   ".join(players.keys().map(func(pid):return ("%s   %d kills" % [(HUNTER.NAMES[players[pid].outfit]+(" (you)" if pid==id else (" (host)" if pid==1 else ""))),players[pid].score])))
	hud.visible=not hud.text.is_empty() and not overlay.opened
	hud_bg.visible=hud.visible
	hud_bg.size=Vector2(hud.get_minimum_size().x+34,47)
	center.text=""
	if u.hp<=0 and not perimeter.filming():
		var survivors=players.values().any(func(other):return other.hp>0)
		if not death_menu.visible:
			ui.move_child(death_menu,-1)
			death_menu.show()
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		inspect_button.visible=hunter_reports.has(id)
		inspect_button.position.y=537 if death_menu.get_node("Invite").visible else 477
		again_button.visible=not replay_requested and (not multiplayer.is_server() or not survivors)
		death_title.text="WAITING FOR HOST" if replay_requested else ("YOU'RE OUT" if survivors else "HUNT OVER")
		death_score.text="KILLS    %d" % u.score
	elif overlay.opened or debug_panel.opened:center.text=""
	elif nearest and live:center.text="E    Examine "+(HUNTER.NAMES[nearest.outfit] if nearest.has("outfit") else "Utahraptor")
	elif tracking.reading!=null or tracking.candidate!=null:center.text=""
	animate(dt)
	valley.bend_grass(pack,pos)
	if practice:practice.queue_redraw()
	else:sightings.observe(self,live)
	debug_panel.refresh(u,noise,low)
	perimeter.advance(self,dt)
func eject(hull=false,index=0):
	var shell=MeshInstance3D.new()
	shell.mesh=CylinderMesh.new()
	shell.mesh.top_radius=.006
	shell.mesh.bottom_radius=.008
	shell.mesh.height=.061
	var m=StandardMaterial3D.new()
	m.albedo_color=Color("e1a34a")
	m.metallic=.5
	shell.mesh.material=m
	shell.scale=Vector3.ONE*weapon.brass_size
	if hull:
		m.albedo_color=Color("8d2419")
		m.metallic=.15
		shell.scale=Vector3(1.7,1.2,1.7)
		var base=MeshInstance3D.new()
		base.mesh=CylinderMesh.new()
		base.mesh.top_radius=.0086
		base.mesh.bottom_radius=.0086
		base.mesh.height=.013
		var brass=StandardMaterial3D.new()
		brass.albedo_color=Color("d3a249")
		brass.metallic=.6
		base.mesh.material=brass
		base.position.y=-.026
		shell.add_child(base)
	add_child(shell)
	var a=cam.to_global(gun.to_global(weapon.ejection_port))
	var vel=cam.global_basis*Vector3(1.43,1.68,-.54)
	if hull:
		var side=1. if index else -1.
		a=cam.to_global(bolt_part.to_global(Vector3(side*.029,.045,.058)))
		vel=cam.global_basis*Vector3(side*1.25,1.02,.32)
	var tween=create_tween()
	tween.tween_method(func(t):
		shell.position=a+vel*t+Vector3.DOWN*4.905*t*t
		shell.rotation=Vector3(t*26,yaw+t*16,t*4)
	,0.,.72,.72)
	tween.tween_callback(shell.queue_free)
