extends Control
# Separate camera and depth buffer. Debug geometry never casts shadows, reveals
# survey pins, changes the world fog or participates in ballistics.
const AMBER=Color("ffbd59")
const CYAN=Color("55e0ed")
const RED=Color("ff8068")
const PINK=Color("ff80bb")
const PALE=Color("edead7")
const INK=Color("101d20")
const FRAME=Rect2(873,34,378,455)
const MINT=Color("6dfac0")
const TITLES=["Vision field","Hearing range","Live map","X-ray","Animal intent","Instant map teleport"]
const COLORS=[AMBER,CYAN,RED,PINK,MINT,Color("d9b4ff")]
var game
var opened=false
var flags=[false,false,false,false,false,false]
var screen=TextureRect.new()
var viewport
var camera
var overhead
var top
var focus
var span=0.
var fields={}
var silhouettes={}
var pink
var labels=[]
var noise=0.
var low=false
var nearest=""
var report=0.
var noise_point=Vector3.ZERO
var pulse_end=0.
var pulse_radius=0.
var pulse_kind=""
func contact_noise(at,radius,kind):
	noise_point=at
	pulse_end=game.elapsed+.85
	pulse_radius=radius
	pulse_kind=["TWIG","STONE","GRASS","LIDAR"][kind]
func step_radius():
	return maxf(game.audible_steps(noise),pulse_radius if game.elapsed<pulse_end else 0.)
var count=0
var saved_mouse=Input.MOUSE_MODE_CAPTURED
func setup(g):
	game=g
	g.ui.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.hide()
func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func init_display():
	viewport=SubViewport.new()
	viewport.size=Vector2i(1280,720)
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	camera=Camera3D.new()
	camera.near=.05
	camera.far=6100.
	viewport.add_child(camera)
	camera.current=true
	screen.texture=viewport.get_texture()
	overhead=SubViewport.new()
	overhead.size=Vector2i(320,320)
	overhead.world_3d=viewport.find_world_3d()
	overhead.transparent_bg=true
	overhead.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(overhead)
	top=Camera3D.new()
	overhead.add_child(top)
	top.projection=Camera3D.PROJECTION_ORTHOGONAL
	top.cull_mask=2
	top.rotation.x=-PI*.5
	top.far=1400.
	top.current=true
	pink=ShaderMaterial.new()
	pink.shader=preload("res://shaders/xray.gdshader")
func toggle():
	opened=not opened
	if opened:
		saved_mouse=Input.mouse_mode
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if game.overlay.opened else saved_mouse
	queue_redraw()
func row(i):return Rect2(889,100+i*59,346,54)
func handle(e):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_N:
		toggle()
		return true
	if not opened:return false
	var selected=-1
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:toggle()
		elif e.keycode==KEY_M and not game.practice:
			game.toggle_map(not game.overlay.opened)
			saved_mouse=Input.MOUSE_MODE_CAPTURED
		elif e.keycode>=KEY_1 and e.keycode<=KEY_6:selected=e.keycode-KEY_1
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if flags[5] and game.overlay.opened and game.overlay.MAP.has_point(e.position):
			toggle()
			game.map_click(e.position)
			return true
		for i in TITLES.size():
			if row(i).has_point(e.position):selected=i
		if not FRAME.has_point(e.position) or Rect2(1192,42,52,48).has_point(e.position):toggle()
	if selected==5:
		if game.practice or not multiplayer.is_server():return true
		if game.overlay.travel_until<=0.:game.overlay.destination=null
	if selected>=0:
		flags[selected]=not flags[selected]
		if selected==4:
			remote.clear()
			if not multiplayer.is_server():game.request_routes.rpc_id(1,flags[4])
	queue_redraw()
	return true
func aware(d):
	var id=multiplayer.get_unique_id()
	return d.hunt.quarry and d.prey==id and game.players.has(id) and d.life==game.players[id].life
func live_map(map):
	for d in game.pack:
		if d.hp<=0:continue
		var p=map.uv(d.p)
		var axis=Vector2.UP.rotated(-d.a)
		map.draw_line(p,p+axis*8,INK,3.,true)
		map.draw_line(p,p+axis*8,RED,1.5,true)
		map.dot(p,RED,2.6)
func obstacles(origin):
	# R = top of the trunk/rock in metres. G = concealing vegetation.
	var tex=Image.create(1024,1024,false,Image.FORMAT_RGH)
	var land=game.valley
	var corner=origin-Vector2.ONE*192.
	var q=land.tile(Vector3(origin.x,0.,origin.y))
	for x in range(q.x-2,q.x+3):
		for z in range(q.y-2,q.y+3):
			var key=Vector2i(x,z)
			var rect=Rect2(Vector2(key)*land.TILE,Vector2.ONE*land.TILE)
			if not rect.intersects(Rect2(corner,Vector2.ONE*384.)):continue
			for b in land.brush(key):stamp(tex,(b-corner)/.375,land.COVER_RADIUS/.375,-(land.h(b.x,b.y)+land.canopy[b]))
			if land.reserve==land.BASIN:
				for cane in land.district.layout(key).bamboo:
					var pt=Vector2(cane.origin.x,cane.origin.z)
					stamp(tex,(pt-corner)/.375,land.COVER_RADIUS/.375,-(cane.origin.y+land.canopy[pt]))
			for cap in land.columns(key):
				var p=cap[0]
				stamp(tex,(p-corner)/.375,cap[1]*sqrt(.77)/.375,land.h(p.x,p.y)+cap[2])
			for tree in land.trees(key):
				stamp(tex,(Vector2(tree.x,tree.z)-corner)/.375,.23*tree.w/.375,tree.y+11.*tree.w)
	return ImageTexture.create_from_image(tex)
func stamp(tex:Image,p:Vector2,r:float,top:float):
	var radius=maxf(.72,r)
	for y in range(maxi(0,floori(p.y-radius)),mini(1024,ceili(p.y+radius))):
		for x in range(maxi(0,floori(p.x-radius)),mini(1024,ceili(p.x+radius))):
			if Vector2(x+.5,y+.5).distance_squared_to(p)>radius*radius:continue
			var c=tex.get_pixel(x,y)
			if top<0.:c.g=maxf(c.g,-top)
			else:c.r=maxf(c.r,top)
			tex.set_pixel(x,y,c)
func field(d,dist):
	var known=aware(d)
	var sight=game.valley.IDENTIFY*d.kind.vision_scale if flags[0] else 0.
	var hearing=game.SPRINT_HEARING if flags[1] else 0.
	var extent=maxf(sight,maxf(maxf(hearing,step_radius() if flags[1] else 0.),report))
	if dist>game.valley.sight+extent:return
	if not fields.has(d.id):
		var piece=MeshInstance3D.new()
		var plane=PlaneMesh.new()
		plane.size=Vector2.ONE
		piece.mesh=plane
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.extra_cull_margin=300.
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/sense_field.gdshader")
		mat.set_shader_parameter("cell_size",game.valley.CELL)
		mat.set_shader_parameter("relief",game.trails.multimesh.mesh.material.get_shader_parameter("relief"))
		piece.material_override=mat
		viewport.add_child(piece)
		fields[d.id]=piece
	var node=fields[d.id]
	node.show()
	node.layers=1
	node.position=d.p
	node.scale=Vector3(extent*2.04,1.,extent*2.04)
	var density=clampi(ceili(extent*2.7/32.)*32,96,384) if flags[0] else 80
	if node.mesh.subdivide_width!=density:
		node.mesh.subdivide_width=density
		node.mesh.subdivide_depth=density
	var m=node.material_override
	var origin=Vector2(d.p.x,d.p.z)
	if flags[0] and (not node.has_meta("center") or origin.distance_to(node.get_meta("center"))>32.):
		node.set_meta("center",origin)
		m.set_shader_parameter("obstacles",obstacles(origin))
		m.set_shader_parameter("grid_center",origin)
	m.set_shader_parameter("eye",game.sight_eye(d))
	m.set_shader_parameter("forward_dir",game.gaze(d))
	m.set_shader_parameter("mist_loss",36.*d.kind.vision_scale)
	m.set_shader_parameter("vision",Vector4(sight,game.DIRECT_DOT,game.sight_dot(known),3.5))
	m.set_shader_parameter("rush",game.CLOSE_SPRINT if noise>25. and not low else 0.)
	m.set_shader_parameter("fleeing",d.hunt.mode=="escape")
	m.set_shader_parameter("target",1.04 if low else 1.67)
	m.set_shader_parameter("hiding",low and noise<=0.)
	m.set_shader_parameter("audio_radii",Vector4(game.audible_steps(4.),game.audible_steps(18.),game.SPRINT_HEARING,step_radius()) if flags[1] else Vector4.ZERO)
	m.set_shader_parameter("shot",report)
func xray(d,dist):
	var point=d.p+Vector3.UP*1.15
	if game.cam.is_position_behind(point):return
	var px=game.cam.unproject_position(point)
	if not Rect2(-140,-140,1560,1000).has_point(px) and dist>12.:return
	if not silhouettes.has(d.id):
		var copy=d.kind.model(viewport,game.valley.reserve,false)
		for part in copy.find_children("*","MeshInstance3D",true,false):
			if part is MeshInstance3D:
				part.material_override=pink
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		silhouettes[d.id]=copy
	var shape=silhouettes[d.id]
	shape.show()
	var original=game.models[d.id]
	if original.visible:
		shape.transform=original.transform
		d.kind.restore(shape,d.kind.capture(original))
	else:
		shape.position=d.p
		shape.rotation=Vector3(0.,d.a,0.)
	var above=game.cam.unproject_position(point+Vector3.UP*1.65)
	labels.append([px,above,"%02d   %d m" % [d.id+1,roundi(dist)],dist])
func refresh(u,movement,crouched):
	if not (opened or flags.has(true) or screen.visible or not labels.is_empty()):return
	noise=movement
	low=crouched
	var shot=game.weapon.charge_profile if game.charge_level>=1. else game.weapon
	report=shot.audible_range() if flags[1] and game.gear==1 else 0.
	labels.clear()
	var active=not game.exam.visible and u.hp>0
	var world=(flags[0] or flags[1] or flags[3]) and active
	routes.clear()
	if world and not viewport:init_display()
	screen.visible=world
	if world:
		camera.transform=game.cam.global_transform
		camera.fov=game.cam.fov
		camera.cull_mask=1
		for node in fields.values():node.hide()
		for shape in silhouettes.values():shape.hide()
	focus=null
	var best=INF
	count=0
	nearest=""
	for d in game.pack:
		if d.hp<=0:continue
		count+=1
		if not world and not (flags[4] and active):continue
		var dist=d.p.distance_to(game.pos)
		if flags[3]:xray(d,dist)
		if flags[0] or flags[1]:field(d,dist)
		if flags[4] and dist<=game.valley.sight:routes.append(d)
		if flags[0] or flags[1] or flags[4]:
			if dist<best:
				best=dist
				focus=d
	if focus!=null and (flags[0] or flags[1]):
		# Keep an overhead field even when every animal is outside normal fog.
		if not fields.has(focus.id) or not fields[focus.id].visible:field(focus,0.)
		var s=game.senses_at(focus,game.pos,low,noise,aware(focus),focus.hunt.mode=="escape")
		nearest="#%02d    %d m" % [focus.id+1,roundi(best)]
		if flags[0] and aware(focus):nearest+="     "+("SEARCHING" if focus.hunt.mode=="search" else "HUNTING")
		if flags[0]:
			var label="UNSEEN"
			if s!=null and s[0]:label="IN SIGHT" if s[5]>=.999 else "PARTIAL %d%%" % roundi(100.*s[5])
			nearest+="     "+label
		if flags[1]:
			var snap=game.elapsed<pulse_end and focus.p.distance_to(noise_point)<=pulse_radius and focus.hunt.mode!="escape"
			nearest+="     "+("HEARD" if snap or (s!=null and s[1]) else "SILENT" if step_radius()==0. else "UNHEARD")
	for i in fields.keys():
		if not fields[i].visible or not world:
			fields[i].queue_free()
			fields.erase(i)
	var show_field=focus!=null and (flags[0] or flags[1])
	if focus!=null:
		span=76.
		if flags[4]:
			var plan=route(focus)
			if plan!=null:
				var radius=focus.p.distance_to(plan[1])
				for point in plan[3]:radius=maxf(radius,focus.p.distance_to(point))
				if plan[2].y>0:radius=maxf(radius,focus.p.distance_to(plan[0]))
				span=clampf(radius*2.52,38.,405.)
	if overhead:
		overhead.render_target_update_mode=SubViewport.UPDATE_ALWAYS if show_field and not game.overlay.opened else SubViewport.UPDATE_DISABLED
		if show_field:
			fields[focus.id].layers=3 if best<game.valley.sight+fields[focus.id].scale.x*.5 else 2
			top.position=focus.p+Vector3.UP*700.
			span=maxf(span,maxf(maxf(game.SPRINT_HEARING,step_radius()) if flags[1] else 38.,maxf(report,game.valley.IDENTIFY*focus.kind.vision_scale if flags[0] else 0.))*2.14)
			top.size=span
	queue_redraw()
func text_at(x,y,s,sz,col):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)
func badge(p,s,col):
	var width=ThemeDB.fallback_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+18.
	var box=Rect2(p.x-width*.5,p.y-12,width,23)
	draw_rect(box,Color("0c161def"))
	text_at(box.position.x+9,p.y+5,s,13,col)
func radar():
	var center=Vector2(147,469)
	var bounds=Rect2(center-Vector2.ONE*110,Vector2.ONE*220)
	draw_rect(bounds.grow(6),Color("0b171bea"))
	draw_rect(bounds,Color("50605c"),false,1.)
	for i in range(-1,2):
		draw_line(center+Vector2(-110,i*55),center+Vector2(110,i*55),Color("7eaba52d"))
		draw_line(center+Vector2(i*55,-110),center+Vector2(i*55,110),Color("7eaba52d"))
	if overhead and (flags[0] or flags[1]):draw_texture_rect(overhead.get_texture(),bounds,false)
	if flags[4]:
		draw_route(focus,true)
		var info=route(focus)
		var clue="NO CLUE"
		var move="HOLD"
		if info!=null:
			if info[2].y>0:
				var label="SEEN" if info[2].y==2. else "CLUE"
				clue="%s  %d m"%[label,roundi(focus.p.distance_to(info[0]))]
			if focus.p.distance_to(info[1])>.4:move="MOVE  %d m"%roundi(focus.p.distance_to(info[1]))
		else:clue="SYNCING"
		draw_rect(Rect2(31,584,232,28),Color("0b171bf5"))
		text_at(42,603,clue,13,AMBER)
		text_at(162,603,move,13,MINT)
	var body_axis=Vector2.UP.rotated(-focus.a)
	draw_line(center,center+body_axis*13,RED,2.,true)
	var axis=Vector2.UP.rotated(-focus.a-focus.hunt.head_yaw)
	draw_line(center,center+axis*20,AMBER,2.5,true)
	draw_circle(center,4.,RED,true,-1,true)
	var v=game.pos-focus.p
	var hunter=center+(Vector2(v.x,v.z)*220./span).limit_length(101.)
	var front=Vector2.UP.rotated(-game.yaw)
	if Vector2(v.x,v.z).length()>span*.46:front=Vector2(v.x,v.z).normalized()
	draw_colored_polygon(PackedVector2Array([hunter+front*8,hunter-front*5+front.orthogonal()*5,hunter-front*5-front.orthogonal()*5]),PALE)
	text_at(46,378,"#%02d" % (focus.id+1),14,RED)
	text_at(235,378,"N",13,PALE)
	if flags[0]:text_at(46,570,"Fleeing" if focus.hunt.mode=="escape" else "%.0f m sight" % game.sight_limit(game.pos,low,focus),13,AMBER)
	if flags[1]:text_at(158,570,"%.1f m steps" % step_radius(),13,CYAN)
func _draw():
	if not game.playing or game.exam.visible:return
	if not game.overlay.opened:
		if flags[4]:
			for d in routes:draw_route(d,false)
		var used=[]
		labels.sort_custom(func(a,b):return a[3]<b[3])
		for item in labels:
			var pt=item[0]
			var at=Vector2(clampf(item[1].x,54.,1226.),clampf(item[1].y-15,20.,694.))
			if not Rect2(0,0,1280,720).has_point(pt):continue
			if item[3]>70.:
				draw_circle(pt,4.,INK)
				draw_circle(pt,2.6,PINK)
			for j in 12:
				if not used.any(func(p):return absf(p.x-at.x)<98. and absf(p.y-at.y)<25.):break
				at.y+=25.
			if at.y>707.:continue
			used.append(at)
			if at.distance_to(item[1])>24.:draw_line(pt,at,Color("ff80bb99"),1.,true)
			badge(at,item[2],PINK)
		if focus!=null:radar()
		if nearest!="":badge(Vector2(640,671),nearest,PALE)
		if flags[1]:
			var status="STEPS   %.1f m" % step_radius()
			if game.elapsed<pulse_end:status=pulse_kind+"   %.1f m" % pulse_radius
			if report>0.:status+="      SHOT   %d m" % roundi(report)
			badge(Vector2(640,699),status,CYAN)
	if not opened:return
	draw_rect(FRAME.grow(4),Color("070e11ab"))
	draw_rect(FRAME,Color("122124fa"))
	draw_rect(FRAME,Color("997d50"),false,1.)
	text_at(896,75,"Animal debug",23,PALE)
	text_at(1204,72,"N  ×",15,AMBER)
	var details=["Sight cone and cover","Cyan steps   •   Purple gunshot","M   •   %d living animals" % count,"Silhouettes through cover","Gold clue   •   Green waypoint","Unavailable in range" if game.practice else ("M   •   Click to move immediately" if multiplayer.is_server() else "Host only")]
	for i in TITLES.size():
		var r=row(i)
		var c=COLORS[i]
		draw_rect(r,Color("304043") if r.has_point(get_local_mouse_position()) else Color("1c2e31"))
		draw_rect(Rect2(r.position,Vector2(3,54)),c)
		text_at(904,r.position.y+32,str(i+1),16,c)
		text_at(937,r.position.y+23,TITLES[i],17,PALE)
		text_at(937,r.position.y+42,details[i],13,Color("b2c2bf"))
		var point=Vector2(1198,r.position.y+27)
		draw_line(point-Vector2(10,0),point+Vector2(10,0),c if flags[i] else Color("46585a"),20)
		for side in [-1,1]:draw_circle(point+Vector2(10*side,0),10,c if flags[i] else Color("46585a"),true,-1,true)
		draw_circle(point+Vector2(10 if flags[i] else -10,0),7,INK if flags[i] else PALE,true,-1,true)
	text_at(896,471,"LOCAL   /   LIVE",12,AMBER)
	text_at(1120,471,"N   Close menu",13,PALE)
 
var routes=[]
var remote=PackedVector3Array()
var remote_paths={}
var received_at=-10.
func clue_type(d):
	if d.hunt.mode=="escape":return 0
	if d.hunt.quarry:return 2 if d.fresh>0. else 1
	return 1 if d.mem>0 or d.look>0 or d.hunt.mode=="search" else 0
func planned_path(d):
	var plan=d.get("path_plan")
	if plan!=null and d.waypoint==plan.points[0]:return plan.points
	return PackedVector3Array()

func route(d):
	if multiplayer.is_server():return [d.goal,d.waypoint,Vector3(d.steering.x,clue_type(d),d.steering.z),planned_path(d)]
	var j=d.id*3
	if j+2>=remote.size() or game.elapsed-received_at>.45:return null
	return [remote[j],remote[j+1],remote[j+2],remote_paths.get(d.id,PackedVector3Array())]
func project(p,mini):
	if mini:
		var diff=p-focus.p
		return Vector2(147,469)+Vector2(diff.x,diff.z)*220./span
	var above=game.valley.floor_at(p)+Vector3.UP*.38
	if game.cam.to_local(above).z>-.18:return Vector2.INF
	return game.cam.unproject_position(above)
func segment(a,b,color,dashed,mini):
	var steps=1 if mini else clampi(ceili(a.distance_to(b)/1.5),1,110)
	var prev=project(a,mini)
	var line=PackedVector2Array()
	for i in range(1,steps+1):
		var pt=project(a.lerp(b,float(i)/steps),mini)
		if prev.is_finite() and pt.is_finite():
			if line.is_empty():line.append(prev)
			line.append(pt)
		if (not pt.is_finite() or i==steps) and line.size()>1:
			if dashed:
				# A fixed screen-space dash remains legible at any distance.
				var offset=0.
				var stride=9. if mini else 16.
				for j in range(1,line.size()):
					var delta=line[j]-line[j-1]
					var length=delta.length()
					var dir=delta.normalized()
					# Bound CPU work when a segment crosses the near plane.
					var center=(Vector2(640,360)-line[j-1]).dot(dir)
					var t=-offset+maxf(0.,floor((center-750.+offset)/stride))*stride
					while t<minf(length,center+750.):
						var end=minf(t+stride*.55,length)
						if end>maxf(0.,t):
							var x=line[j-1]+dir*maxf(0.,t)
							var y=line[j-1]+dir*end
							draw_line(x,y,INK,5.,true)
							draw_line(x,y,color,2.5,true)
						t+=stride
					offset=fmod(offset+length,stride)
			else:
				draw_polyline(line,INK,5.,true)
				draw_polyline(line,color,2.5,true)
			line.clear()
		prev=pt
func draw_route(d,mini):
	var plan=route(d)
	if plan==null:return
	var goal=plan[0]
	var dest=plan[1]
	var kind=plan[2].y
	# Draw the host's validated legs. The square is the active waypoint.
	if d.p.distance_to(dest)>.4 or not plan[3].is_empty():
		segment(d.p,dest,MINT,false,mini)
		var previous=dest
		for i in range(1,plan[3].size()):
			var point=plan[3][i]
			segment(previous,point,MINT,false,mini)
			previous=point
		var end=project(dest,mini)
		if end.is_finite():
			var size=Vector2.ONE*(8. if mini else 11.)
			var box=Rect2(end-size*.5,size)
			draw_rect(box.grow(1.5),INK)
			draw_rect(box,MINT)
	if kind>0.:
		segment(d.p,goal,AMBER,true,mini)
		var at=project(goal,mini)
		if at.is_finite():
			var radius=8. if mini else 11.
			draw_arc(at,radius,0,TAU,32,INK,5.,true)
			draw_arc(at,radius,0,TAU,32,AMBER,2.5,true)
	if not mini:
		var anchor=project(d.p,false)
		if anchor.is_finite():
			draw_circle(anchor,5.,INK)
			draw_circle(anchor,3.5,RED)
			if focus!=null and d.id==focus.id and not flags[3]:badge(anchor-Vector2(0,19),"#%02d"%(d.id+1),RED)
