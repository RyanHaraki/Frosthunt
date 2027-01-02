extends Control
const MAP=Rect2(353,110,500,500)
const CONFIRM=Rect2(859,566,126,32)
const ICONS={
	"carbine":preload("res://textures/ui/gear/carbine.png"),
	"barrett":preload("res://textures/ui/gear/barrett.png"),
	"double":preload("res://textures/ui/gear/double.png"),
	"pistol":preload("res://textures/ui/gear/pistol.png"),
	"thompson":preload("res://textures/ui/gear/thompson.png"),
	"plasma":preload("res://textures/ui/gear/plasma.png"),
	"radio":preload("res://textures/ui/gear/radio.svg"),
	"caller":preload("res://art_caller.png"),
	"binoculars":preload("res://textures/ui/gear/binoculars.png"),
}
var inventory_until=0.
var destination=null
var travel_until=0.
var travel_notice=""
var travel_notice_until=0.
const GOLD=Color("f2bd66")
const BLUE=Color("79dce4")
const RED=Color("ff856d")
const LIGHT=Color("e5eade")
const DARK=Color("102025")
var game
var opened=false:
	set(value):
		opened=value
		if opened:show_chart()
		else:tablet.hide()
# Use local movement immediately, even before the server echoes the stance.
var local_low=false
var notice=""
var timeout=0.
func _ready():
	setup_tablet()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func txt(x,y,t,s=17,c=LIGHT):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)
func world(p):
	var uv=(p-MAP.position)/MAP.size
	return (uv*2.-Vector2.ONE)*game.valley.extent
func uv(p):
	return MAP.get_center()+Vector2(p.x,p.z)*(MAP.size.x/(2.*game.valley.extent))
func dot(p,col,r):
	draw_circle(p,r+2,DARK,true,-1,true)
	draw_circle(p,r,col,true,-1,true)
# The bezel uses the approved artwork. The shader replaces the
# whole display with the active reserve. Clicks and markers share MAP.
const TABLET=preload("res://textures/ui/tablet.png")
var tablet=Polygon2D.new()

func setup_tablet():
	var outline=PackedVector2Array([
		Vector2(250,816),Vector2(250,474),Vector2(254,457),
		Vector2(252,222),Vector2(246,211),Vector2(248,153),
		Vector2(257,132),Vector2(288,104),Vector2(303,97),Vector2(396,97),
		Vector2(416,109),Vector2(631,110),Vector2(653,103),Vector2(813,103),
		Vector2(835,109),Vector2(1043,109),Vector2(1064,98),Vector2(1154,98),
		Vector2(1197,140),Vector2(1202,153),Vector2(1203,211),Vector2(1194,229),
		Vector2(1194,457),Vector2(1201,474),Vector2(1200,817),Vector2(1207,841),
		Vector2(1206,899),Vector2(1150,952),Vector2(1058,953),Vector2(1043,945),
		Vector2(790,945),Vector2(780,957),Vector2(683,957),Vector2(671,947),
		Vector2(408,949),Vector2(383,958),Vector2(303,956),Vector2(249,900),
		Vector2(245,873),Vector2(245,838)])
	var points=PackedVector2Array()
	for p in outline:
		var x=284.+(p.x-303.)*712./848.
		points.append(Vector2(x,94.+(p.y-159.)*532./731.))
	tablet.polygon=points
	tablet.uv=outline
	tablet.texture=TABLET
	tablet.show_behind_parent=true
	tablet.antialiased=true
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/tablet.gdshader")
	mat.set_shader_parameter("chart",Vector4(MAP.position.x,MAP.position.y,MAP.size.x,MAP.size.y))
	tablet.material=mat
	tablet.hide()
	add_child(tablet)

func show_chart():
	var valley=game.valley
	tablet.material.set_shader_parameter("atlas",valley.atlas)
	tablet.material.set_shader_parameter("relief",valley.relief)
	tablet.material.set_shader_parameter("island",valley.reserve==valley.ASHLANDS)
	tablet.show()

func draw_landmarks(district):
	for title in district.landmark_offsets():
		var pin=uv(district.get_node(title).position)
		var facility=title.contains("Station") or title.contains("Post")
		draw_set_transform(pin,0. if facility else PI*.25)
		draw_rect(Rect2(-4,-4,8,8),Color("251809"))
		draw_rect(Rect2(-3,-3,6,6),Color("ffdf9e"),false,1.5)
		draw_set_transform(Vector2.ZERO)

func arrow(at,heading,ink):
	draw_set_transform(at,heading)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-14),Vector2(11,11),Vector2(0,6),Vector2(-11,11)]),Color("171509"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-11),Vector2(8,8),Vector2(0,4),Vector2(-8,8)]),ink)
	draw_set_transform(Vector2.ZERO)

func destination_pin(at):
	# Keep the tip on the selection even at the northern edge.
	draw_set_transform(at,PI if at.y<124. else 0.)
	at=Vector2.ZERO
	for edge in [true,false]:
		var r=10. if edge else 8.
		var ink=DARK if edge else Color("26dbe2")
		draw_circle(at-Vector2(0,17),r,ink,true,-1,true)
		draw_colored_polygon(PackedVector2Array([at-Vector2(r*.89,13),at-Vector2(0,0 if edge else 2),at+Vector2(r*.89,-13)]),ink)
	draw_circle(at-Vector2(0,17),4.5,DARK,true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if not game.playing:return
	var me=game.players.get(multiplayer.get_unique_id())
	if me and me.hp<=0:return
	if me and me.has("drag"):
		var submerged=smoothstep(0.,.68,game.water_level(game.cam.position)-game.cam.position.y)
		draw_rect(Rect2(0,0,1280,720),Color(.01,.19,.2,.34*submerged))
		draw_rect(Rect2(506,589,268,70),DARK)
		centered(Rect2(506,592,268,24),"Tap SPACE to break free",17,LIGHT)
		for i in game.Drag.STROKES:
			draw_rect(Rect2(530+i*45,623,40,7),GOLD if i<me.strokes else Color("475655"))
		draw_rect(Rect2(530,641,220*clampf(1.-me.drag/game.Drag.DURATION,0.,1.),7),BLUE)
		return
	if me and game.restrained(me):
		draw_rect(Rect2(528,642,224,12),DARK)
		draw_rect(Rect2(530,644,220*me.hp/100.,8),Color("de573d"))
		return
	if game.radio_on:
		draw_texture_rect(preload("res://textures/ui/radio.svg"),Rect2(1212,552,36,36),false,Color(1,1,1,.72))
	if opened:
		centered(Rect2(302,117,40,22),"N",19,Color("ffe8b0"))
		arrow(Vector2(322,155),0.,Color("ffe8b0"))
		if game.valley.district:draw_landmarks(game.valley.district)
		if game.debug_panel.flags[2]:
			game.debug_panel.live_map(self)
		else:
			for at in game.sightings.estimates.values():
				dot(uv(at),RED,3.15)
		for id in game.players:
			if id!=multiplayer.get_unique_id() and game.players[id].hp>0:dot(uv(game.players[id].p),BLUE,4.5)
		var you=uv(game.pos)
		var radius=game.valley.sight*MAP.size.x/(2.*game.valley.extent)
		draw_arc(you,radius,0.,TAU,48,Color("ffefb980"),1.,true)
		for at in ([] if game.debug_panel.flags[2] else game.sightings.pins.values()):
			var pin=uv(at)
			draw_circle(pin,3.7,DARK,false,3.4,true)
			draw_circle(pin,3.7,RED,false,1.9,true)
		arrow(you,-game.yaw,GOLD)
		if travel_notice_until>game.elapsed:
			var warning=Rect2(494,636,292,32)
			draw_rect(warning,DARK)
			centered(warning,travel_notice,15,GOLD)
		if destination!=null:
			var target=uv(Vector3(destination.x,0,destination.y))
			destination_pin(target)
		if travel_until>0.:
			draw_rect(CONFIRM,DARK)
			draw_rect(CONFIRM,GOLD,false,1.)
			centered(CONFIRM,countdown(),14,GOLD)
		elif not game.debug_panel.flags[5]:
			var hover=CONFIRM.has_point(get_local_mouse_position())
			var tint=Color(1,1,1,.42) if destination==null else (Color(1.3,1.3,1.3) if hover else Color.WHITE)
			draw_texture_rect_region(TABLET,CONFIRM,Rect2(923,806,211,53),tint)
		return
	if travel_notice_until>game.elapsed:
		var warning=Rect2(494,142,292,32)
		draw_rect(warning,DARK)
		centered(warning,travel_notice,15,GOLD)
	if inventory_until>game.elapsed:inventory()
	if travel_until>0.:
		var panel=Rect2(562,142,156,34)
		draw_rect(panel,DARK)
		centered(panel,countdown(),16,GOLD)
	var left=game.scanner.ready_at-game.elapsed
	if left>0.:
		var c=Vector2(1156,656)
		draw_circle(c,35.,Color("101915eb"),true,-1,true)
		draw_circle(c,31.,Color("665941"),false,3.,true)
		draw_arc(c,31.,-PI/2.,-PI/2.+TAU*(1.-left/game.scanner.COOLDOWN),72,GOLD,3.,true)
		draw_texture_rect(preload("res://textures/ui/lidar.png"),Rect2(c-Vector2(18,27),Vector2(36,36)),false)
		centered(Rect2(c.x-24,c.y+7,48,18),str(ceili(left))+"s",14,GOLD)
	if game.gear==1 and game.weapon.charge_profile and game.aim>.8:
		dot(Vector2(640,360),Color("c2fff2"),1.8)
	if timeout>game.elapsed:
		draw_rect(Rect2(488,96,304,38),Color("102025dc"))
		draw_string(ThemeDB.fallback_font,Vector2(488,121),notice,HORIZONTAL_ALIGNMENT_CENTER,304,16,GOLD)
	if local_low and me:
		draw_texture_rect(preload("res://textures/ui/crouch.svg"),Rect2(1208,640,44,44),false,Color(1,1,1,.72))
	if game.gear==2 and not game.device.visible and not game.valley.hunter_swimming(game.pos):
		var ink=Color("111a14e0")
		for i in range(-8,9):
			var h=10 if i%4==0 else 4
			var x=640+i*16
			draw_line(Vector2(x,360-h),Vector2(x,360+h),ink,1.4)
		draw_line(Vector2(494,360),Vector2(786,360),ink,1.2)
		for i in [-1,1]:
			draw_line(Vector2(640,360+i*16),Vector2(640,360+i*46),ink,1.4)
		draw_rect(Rect2(564,549,152,33),Color("111810bc"))
		txt(580,572,str(game.zoom)+"×",18,GOLD)
		txt(644,572,("%03d m" % game.range_m) if game.range_m else "— m",17,LIGHT)
		return
	if game.players.has(multiplayer.get_unique_id()):
		instrument(game.players[multiplayer.get_unique_id()])
		trail_readout()
	if game.aim>.8 and game.breath<.995:
		draw_rect(Rect2(549,628,182,4),Color("191d1d94"))
		draw_rect(Rect2(550,629,180*game.breath,2),GOLD)

func instrument(u):
	var pos=Vector2(84,80)
	draw_set_transform(pos,0)
	var disc=Rect2(-60,-60,120,120)
	draw_texture_rect(preload("res://textures/ui/housing.png"),disc,false)
	draw_set_transform(pos,game.yaw)
	draw_texture_rect(preload("res://textures/ui/dial.png"),disc,false)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-31),Vector2(-6,0),Vector2(6,0)]),Color("9e2719"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,31),Vector2(-6,0),Vector2(6,0)]),Color("f1e7bb"))
	draw_circle(Vector2.ZERO,5,Color("4a301a"))
	draw_circle(Vector2.ZERO,3,Color("d49e4c"))
	if game.tracking.bearing!=null:
		draw_set_transform(pos,game.yaw-game.tracking.bearing)
		draw_arc(Vector2.ZERO,56.,-.5*PI-.21,-.5*PI+.21,12,DARK,7.,true)
		draw_arc(Vector2.ZERO,56.,-.5*PI-.19,-.5*PI+.19,12,BLUE,4.,true)
		draw_line(Vector2(0,-50),Vector2(0,-36),DARK,5.,true)
		draw_line(Vector2(0,-50),Vector2(0,-36),BLUE,2.4,true)
	draw_set_transform(pos)
	draw_colored_polygon(PackedVector2Array([Vector2(-6,-56),Vector2(6,-56),Vector2(0,-44)]),Color("f9be61"))
	draw_set_transform(Vector2.ZERO)
	var swimming=game.valley.hunter_swimming(game.pos)
	var plasma=game.gear==1 and game.weapon.charge_profile!=null and not swimming
	var panel=Rect2(28,633,233+(184 if plasma else 0),59)
	field_plate(panel,1.)
	var cream=Color("f3dfa9")
	draw_line(Vector2(149,644),Vector2(149,681),Color("766043"),1.)
	if swimming:
		txt(46,657,"STAMINA",12,cream)
		draw_rect(Rect2(46,668,84,5),Color("594a33"))
		draw_rect(Rect2(46,668,84*game.breath,5),GOLD)
	elif game.radio_held:
		txt(46,657,"%d/Z   RADIO" % game.item_count(),12,cream)
		txt(46,676,"LMB   OFF" if game.radio_on else "LMB   ON",12,cream)
	elif game.caller_open:
		txt(46,657,"%d   CALLER" % (game.weapons.size()+2),12,cream)
		txt(46,676,"LMB   CALL",12,cream)
	elif game.gear==0:
		txt(46,657,("1   "+game.weapons[0].title.to_upper().left(9)) if game.weapons.size()==1 else "1–%d   GEAR" % game.item_count(),12,cream)
		txt(46,676,"%d/B   BINOCS" % (game.weapons.size()+1),12,cream)
	var capacity=game.weapon.capacity
	if not swimming and game.gear==1 and (plasma or capacity>5 or game.weapons.size()>1):
		var title=game.weapon.title.to_upper()
		var font_size=12 if ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=95. else 11
		draw_string(ThemeDB.fallback_font,Vector2(46,657),title,HORIZONTAL_ALIGNMENT_LEFT,95,font_size,cream)
		txt(46,676,"%d / %d" % [u.ammo,capacity],14,cream)
	for j in (capacity if game.gear==1 and not swimming and not plasma and capacity<=5 and game.weapons.size()==1 else 0):
		var x=50+j*19
		var ink=Color("dba552") if j<u.ammo else Color("736042")
		draw_rect(Rect2(x,656,10,18),ink)
		draw_rect(Rect2(x+2,653,6,4),ink)
		draw_colored_polygon(PackedVector2Array([Vector2(x+2,653),Vector2(x+5,647),Vector2(x+8,653)]),ink)
		draw_rect(Rect2(x,675,10,2),ink)
		if j<u.ammo:draw_rect(Rect2(x+2,656,2,17),cream)
	txt(164,657,"RANGE" if game.practice else "KILLS   %d" % u.score,14,cream)
	txt(164,676,"Q   EXIT" if game.practice else "M   MAP",13,Color("d1ac69"))

	if plasma:
		draw_line(Vector2(257,644),Vector2(257,681),Color("766043"),1.)
		var venting=game.vent_left>0.
		txt(271,657,"VENT" if venting else "CHARGE",12,RED if venting else cream)
		if venting:
			txt(342,657,"%.1f s" % game.vent_left,13,RED)
		else:
			meter(648,game.charge_level,Color("a2f78f"))
		txt(271,676,"HEAT",12,cream)
		meter(667,game.heat_level,RED if venting or game.heat_level>=.8 else GOLD)

func meter(y,level,ink):
	for i in 10:
		var slot=Rect2(342+i*9,y,7,9)
		draw_rect(slot,Color("594a33"))
		slot.size.x*=clampf(level*10.-i,0.,1.)
		if slot.size.x>0.:draw_rect(slot,ink)

func trail_readout():
	var t=game.tracking
	if t.bearing!=null:
		draw_rect(Rect2(30,144,108,25),Color("151612da"))
		txt(42,162,t.heading(t.bearing),14,BLUE)
		if t.first_print!=null:
			draw_rect(Rect2(30,170,145,25),Color("151612da"))
			txt(42,188,"First print   %.1f m" % t.metres,14,GOLD)
	if t.reading==null:
		if t.candidate!=null or t.carcass!=null:
			var hint="Hold E   Inspect print     /     T   Set compass" if t.candidate!=null else "T   Scan from carcass"
			if t.candidate!=null and not game.trails.active(t.candidate):hint="Hold E   Inspect print"
			if t.carcass!=null and t.first_print==t.carcass:hint="Tracking first print"
			var width=ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+30.
			draw_rect(Rect2(640-width*.5,537,width,33),Color("110f0bdf"))
			txt(655-width*.5,559,hint,16,GOLD)
		return
	var e=t.reading
	var details=t.describe(e,game.elapsed)
	var panel=Rect2(428,539,424,133)
	draw_texture_rect(preload("res://textures/ui/plate.png"),panel,false,Color(.57,.55,.48,.97))
	draw_rect(panel,Color("211b0f"),false,3.)
	draw_rect(panel.grow(-3),Color("ad9158"),false,1.)
	txt(450,570,game.slots[int(e[7])%game.slots.size()].title.to_upper(),17,GOLD)
	txt(716,570,t.heading(e[2]),17,LIGHT)
	draw_line(Vector2(450,581),Vector2(830,581),Color("8d7952"))
	txt(450,605,"%s   /   %s   /   %s print   /   %s" % details.slice(0,4),15,Color("f5ebd2"))
	if details[4]:txt(450,642,"Blood in print",15,Color("f39572"))
	txt(646,642,("Bearing saved" if t.bearing==e[2] else "T    Set compass") if game.trails.active(e) else "No active trail",15,BLUE)

func countdown():
	return "Travel in %ds" % ceili(travel_until-game.elapsed) if travel_until>game.elapsed else "Travelling…"

func centered(rect,title,size,ink):
	draw_string(ThemeDB.fallback_font,Vector2(rect.position.x,rect.get_center().y+size*.35),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,size,ink)

func field_plate(panel,fade):
	draw_texture_rect(preload("res://textures/ui/plate.png"),panel,false,Color(.61,.61,.56,.95*fade))
	draw_rect(panel,Color(Color("281f14"),fade),false,3)
	draw_rect(panel.grow(-3),Color(Color("b49353"),fade),false,1)

func inventory():
	var fade=smoothstep(0.,.25,inventory_until-game.elapsed)
	var total=game.item_count()
	var stride=floorf(minf(86.,688./total))
	var panel=Rect2(635-total*stride*.5,15,total*stride+10,78)
	field_plate(panel,fade)
	var active=game.selected_item()
	var brass=Color(GOLD,fade)
	var cream=Color(Color("f3dfa9"),fade)
	for i in total:
		var selected=active==i
		var rect=Rect2(panel.position.x+5+i*stride,20,stride,68)
		if selected:
			draw_rect(rect,Color(.93,.52,.09,.28*fade))
			draw_rect(rect,brass,false,1.5)
			var tip=Vector2(rect.get_center().x,20)
			draw_colored_polygon(PackedVector2Array([tip+Vector2(-6,0),tip+Vector2(6,0),tip+Vector2(0,6)]),brass)
		elif i>0 and i!=active+1:
			draw_line(rect.position+Vector2(0,5),rect.position+Vector2(0,63),Color(Color("766043"),fade))
		var tool=i>=game.weapons.size()
		var title=["Binoculars","Caller","Radio"][i-game.weapons.size()] if tool else game.weapons[i].title
		var name_key=title.to_lower() if tool else game.weapons[i].resource_path.get_basename().get_file()
		var icon=ICONS.get(name_key)
		if icon:
			var size=icon.get_size()
			size=(size*minf((stride-9)/size.x,37./size.y)).round()
			var pos=(rect.position+Vector2(stride*.5,28)-size*.5).round()
			draw_texture_rect(icon,Rect2(pos+Vector2(1,2),size),false,Color(0,0,0,.85*fade))
			var light=1.6 if selected else 1.23
			draw_texture_rect(icon,Rect2(pos,size),false,Color(light,light,light,fade))
		txt(rect.position.x+5,32,str(i+1),11,brass if selected else cream)
		centered(Rect2(rect.position+Vector2(0,48),Vector2(stride,18)),title.to_upper(),11,brass if selected else cream)
