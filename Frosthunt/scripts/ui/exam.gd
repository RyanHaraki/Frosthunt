extends Control
const GOLD=Color("f0c477")
const IVORY=Color("f0ebd9")
const MUTE=Color("9fb4aa")
var lens
var stage
var pivot
var game
var wounds=[]
var selected=0
var angle=.49
var elevation=.16
var distance=5.38
var ghost=true
var dragging=false
var focus=false
var fatal=""
var outfit=-1
var kind
var endpoints=[]
func setup(host):
	game=host
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pane=SubViewportContainer.new()
	add_child(pane)
	pane.position=Vector2(0,96)
	pane.size=Vector2(904,535)
	pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var vp=SubViewport.new()
	vp.size=Vector2i(904,535)
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.msaa_3d=Viewport.MSAA_2X
	pane.add_child(vp)
	lens=Camera3D.new()
	lens.fov=39.
	lens.near=.012
	vp.add_child(lens)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f6f4ea")
	env.ambient_light_energy=.78
	lens.environment=env
	var key=DirectionalLight3D.new()
	vp.add_child(key)
	key.rotation_degrees=Vector3(-43,55,0)
	stage=Node3D.new()
	vp.add_child(stage)
	hide()
func open(body):
	if body.wounds.is_empty():return
	kind=body.get("kind",game.raptors)
	outfit=body.get("outfit",-1)
	wounds=body.wounds
	angle=.49 if wounds[-1].entry.x>=0 else PI-.49
	if wounds[-1].has("burn_radius"):
		var facing=wounds[-1].normal
		angle=atan2(facing.z,facing.x)+.32
	elif outfit>=0:
		# Look toward the entry, slightly off axis to separate the endpoints.
		var incoming=wounds[-1].entry-wounds[-1].stop
		angle=atan2(incoming.z,incoming.x)+.63
	elevation=.16
	fatal=body.cause
	selected=wounds.size()-1
	dragging=false
	focus=false
	ghost=true
	distance=full_distance()
	show()
	rebuild()
func ball(pos,radius,tint):
	var n=MeshInstance3D.new()
	var sphere=SphereMesh.new()
	sphere.radius=1.
	sphere.height=2.
	n.mesh=sphere
	n.position=pos
	n.scale=radius
	var m=StandardMaterial3D.new()
	m.albedo_color=tint
	m.roughness=.52
	n.material_override=m
	stage.add_child(n)
	return n
func full_distance():
	if outfit<0:return kind.exam_distance
	return 2.32 if wounds[selected].pose.Core.origin.y<.8 else 3.12

func specimen_for(w):
	var show_marks=not ghost and w.has("mark") and not w.has("burn_radius")
	var hits=[]
	if show_marks:
		for other in wounds:
			if other.group==w.group and other.has("mark"):hits.append(other.mark)
	if outfit>=0:
		# The wound uses the hunter's local frame at impact, before ragdoll.
		var hunter=game.HUNTER.new()
		stage.add_child(hunter)
		hunter.setup(outfit)
		var core=w.pose.Core
		var low=core.origin.y<.8
		hunter.crouch=float(low)
		hunter.look=w.pose.Skull.basis.get_euler().x
		hunter.step_pose(0.,{hp=100,low=low,gear=0,reload=0.},game.weapons[0])
		hunter.sk.set_bone_pose_position(hunter.bones.Hips,core.origin-Vector3.UP*.085)
		hunter.sk.set_bone_pose_rotation(hunter.bones.Spine,core.basis.get_rotation_quaternion())
		hunter.sk.set_bone_pose_rotation(hunter.bones.Head,(core.basis.inverse()*w.pose.Skull.basis).get_rotation_quaternion())
		if show_marks:hunter.set_hits(hits)
		return hunter.model
	var specimen=kind.model(stage,game.valley.reserve,false)
	kind.restore(specimen,w.pose.get("animation",w.pose))
	if show_marks:kind.marks(specimen,hits)
	return specimen

func rebuild():
	for child in stage.get_children():child.queue_free()
	endpoints.clear()
	var w=wounds[selected]
	var specimen=specimen_for(w)
	var heated=[]
	if ghost:
		var skin=StandardMaterial3D.new()
		skin.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.albedo_color=Color(.68,.81,.74,.246)
		skin.rim_enabled=true
		skin.rim=.97
		skin.rim_tint=.35
		if outfit>=0:
			skin.emission_enabled=true
			skin.albedo_color=Color(.66,.84,.79,.44)
			skin.emission=Color(.22,.36,.37)
		for mesh in specimen.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=skin
		var organs=game.hunter_anatomy.organs if outfit>=0 else kind.organs
		for part in organs:
			var t=w.pose[part[1]]
			var organ=ball(t*part[2],part[3],Color(part[4]))
			organ.basis=t.basis.scaled_local(part[3])
			var m=organ.material_override
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a=.73 if part[0] in w.organs else .27
			m.render_priority=2
			if part[0] in w.organs:
				if w.has("burn_radius"):
					heated.append(organ)
					continue
				m.emission_enabled=true
				m.emission=Color(part[4])*.48
	if w.has("burn_radius"):
		var burn=ShaderMaterial.new()
		burn.shader=preload("res://scripts/ui/burn.gdshader")
		burn.set_shader_parameter("contact",w.entry)
		burn.set_shader_parameter("radius",w.burn_radius)
		burn.set_shader_parameter("xray",ghost)
		burn.render_priority=3
		heated.append_array(specimen.find_children("*","MeshInstance3D",true,false))
		for mesh in heated:mesh.material_overlay=burn
		orbit()
		queue_redraw()
		return
	if ghost and w.pellet:
		for other in wounds:
			if other.group!=w.group or other.pellet==w.pellet:continue
			var travel=other.stop-other.entry
			var strand=ball((other.entry+other.stop)*.5,Vector3.ONE,Color("69c5c1"))
			strand.basis=Basis(Quaternion(Vector3.UP,travel.normalized())).scaled_local(Vector3(.005,travel.length()*.5,.005))
			strand.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var v=w.stop-w.entry
	var line=ball((w.entry+w.stop)*.5,Vector3.ONE,GOLD)
	line.basis=Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(.014,v.length()*.5,.014))
	line.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	line.visible=ghost or outfit<0
	for marker in [ball(w.entry,Vector3.ONE*.034,Color("6ff5d8")),ball(w.stop,Vector3.ONE*.029,Color("ff9e51"))]:
		if outfit>=0:
			endpoints.append(marker)
			# Clothing can extend outside the injury volume.
			marker.scale*=.76
			marker.material_override.no_depth_test=true
			marker.material_override.render_priority=4
			marker.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		marker.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		marker.material_override.emission_enabled=true
		marker.material_override.emission=marker.material_override.albedo_color
	orbit()
	queue_redraw()
func orbit():
	var w=wounds[selected]
	pivot=kind.exam_pivot
	if focus:pivot=w.entry if w.has("burn_radius") else (w.entry+w.stop)*.5
	if outfit>=0 and not focus:
		pivot=Vector3(0,w.pose.Skull.origin.y*.5+.08,0)
	lens.position=pivot+Vector3(cos(angle)*cos(elevation),sin(elevation),sin(angle)*cos(elevation))*distance
	lens.look_at(pivot)
	if not endpoints.is_empty() and not ghost:
		# Never project a buried round or a rear exit onto the front of the coat.
		var incoming=lens.basis.z.dot(w.stop-w.entry)<=0.
		endpoints[0].visible=incoming
		endpoints[1].visible=w.exit and not incoming
func handle(e):
	if e is InputEventMouseMotion and dragging:
		angle-=e.relative.x*.009
		elevation=clamp(elevation+e.relative.y*.008,-1.47,1.47)
		orbit()
	if e is InputEventMouseButton:
		if e.button_index==1:
			dragging=e.pressed
			if e.pressed and e.position.y>630:
				if e.position.x>1110:game.close_exam()
				elif e.position.x>860:select(1)
				elif e.position.x>642:toggle_focus()
				elif e.position.x>440:toggle_skin()
		elif e.pressed and e.button_index in [4,5]:
			distance=clamp(distance*(.86 if e.button_index==4 else 1.16),.52,maxf(10.,kind.exam_distance*1.2))
			orbit()
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE,KEY_E:game.close_exam()
			KEY_LEFT:select(-1)
			KEY_RIGHT:select(1)
			KEY_X:toggle_skin()
			KEY_F:toggle_focus()
func select(delta):
	selected=posmod(selected+delta,wounds.size())
	if outfit>=0 and not focus:distance=full_distance()
	rebuild()
func toggle_focus():
	focus=not focus
	distance=1.38 if focus else full_distance()
	orbit()
	queue_redraw()
func toggle_skin():
	ghost=not ghost
	rebuild()
func txt(x,y,t,s=16,c=IVORY):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)
func _draw():
	if wounds.is_empty():return
	var w=wounds[selected]
	draw_rect(Rect2(0,0,1280,720),Color("101c1b"))
	draw_rect(Rect2(904,96,376,535),Color("172724"))
	for y in [95,631]:draw_line(Vector2(36,y),Vector2(1244,y),Color("577063"))
	txt(44,39,"FROSTHUNT    /    FIELD EXAMINATION",15,GOLD)
	txt(43,76,game.HUNTER.NAMES[outfit] if outfit>=0 else kind.title,30)
	txt(929,48,"IMPACT    %02d   /   %02d" % [selected+1,wounds.size()],22,GOLD)
	var shooter="You" if w.owner==multiplayer.get_unique_id() else ("Host" if w.owner==1 else "Hunter "+str(w.owner).right(4))
	txt(930,75,shooter+"   /   "+w.weapon+("   /   Pellet "+str(w.pellet) if w.pellet else ""),14,MUTE)
	if w.has("burn_radius"):
		draw_circle(Vector2(534,56),6,Color("ff8938"))
		txt(549,62,"Thermal burn")
	else:
		for i in 2:
			draw_circle(Vector2(534+153*i,56),6,Color("6ff5d8") if i==0 else Color("ff9e51"))
		txt(549,62,"Entry")
		txt(702,62,"Exit" if w.exit else "Stopped")
	var rows=[["TARGET STATUS" if game.practice else "CAUSE OF DEATH",fatal],["IMPACT   /   %.1f m" % w.distance,", ".join(w.parts).replace("ArmR","Right arm").replace("ArmL","Left arm").replace("ThighL","Left thigh").replace("ThighR","Right thigh").replace("ShinL","Left shin").replace("ShinR","Right shin").replace("FootR","Right foot").replace("FootL","Left foot")],["ORGANS",", ".join(w.organs) if w.organs else "No organ hit"]]
	if w.has("burn_radius"):
		rows.append_array([["BURN RADIUS","%.0f cm"%(100*w.burn_radius)],["THERMAL DAMAGE","%d HP"%w.damage]])
	else:
		rows.append_array([["TISSUE TRAVERSED","%.1f cm   /   %s" % [100*w.depth,"Exit" if w.exit else "Retained"]],["IMPACT DAMAGE","%d HP" % w.damage],["BLOOD LOSS   /   INITIAL RATE","%.1f HP   /   %.1f HP per sec" % [w.lost,w.bleed]]])
	for i in rows.size():
		var y=138+i*85
		txt(931,y,rows[i][0],14,MUTE)
		draw_multiline_string(ThemeDB.fallback_font,Vector2(931,y+29),rows[i][1],HORIZONTAL_ALIGNMENT_LEFT,320,17,2,GOLD if i==2 else IVORY)
	txt(44,683,"Drag to rotate     ·     Scroll to zoom",17,MUTE)
	txt(460,683,"X   "+("Show skin" if ghost else "Show organs"),17,GOLD)
	txt(665,683,"F   "+("Full body" if focus else "Focus shot"),17,GOLD)
	txt(892,683,"←  →    Shots",17,GOLD)
	txt(1134,683,"E   Close",17,GOLD)
