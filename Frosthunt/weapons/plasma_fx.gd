extends Node3D
# Visuals only. The host decides hits and damage.
const REACH=200.
const TRACE_TIME=20.
const GREEN=Color("51ff79")
var bolts=[]
var tags={}
var halo:GradientTexture2D
var spark:SphereMesh

func _ready():
	halo=GradientTexture2D.new()
	halo.width=64
	halo.height=64
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(.5,.5)
	halo.fill_to=Vector2(1.,.5)
	halo.gradient=Gradient.new()
	halo.gradient.offsets=PackedFloat32Array([0.,.09,.24,.55,1.])
	halo.gradient.colors=PackedColorArray([Color.WHITE,Color("d4ffbc"),GREEN,Color("20eb6740"),Color("12aa4700")])
	spark=SphereMesh.new()
	spark.radius=.0115
	spark.height=.023
	spark.radial_segments=10
	spark.rings=4
	var ink=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("baff75")
	spark.material=ink
	set_physics_process(false)

func glow(parent:Node3D,diameter:float):
	var quad=Sprite3D.new()
	quad.texture=halo
	quad.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	quad.pixel_size=diameter/halo.width
	quad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(quad)
	return quad

func lamp(parent:Node3D,charged:bool):
	var light=OmniLight3D.new()
	light.light_color=GREEN
	light.omni_range=4. if charged else 2.2
	light.light_energy=3. if charged else 1.3
	light.shadow_enabled=false
	parent.add_child(light)
	return light

func launch(origin:Vector3,velocity:Vector3,charged:bool):
	if velocity.is_zero_approx():return
	var body=Node3D.new()
	add_child(body)
	body.global_position=origin
	body.visible=false
	glow(body,.86 if charged else .42)
	lamp(body,charged)
	var trail=MeshInstance3D.new()
	trail.mesh=spark
	trail.scale=Vector3(2.5,2.5,31.) if charged else Vector3(1.45,1.45,19.)
	trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(trail)
	var dir=velocity.normalized()
	trail.look_at(origin+dir,Vector3.UP if absf(dir.y)<.99 else Vector3.RIGHT)
	trail.position=-dir*trail.scale.z*.0115
	bolts.append({body=body,origin=origin,v=velocity,charged=charged})
	set_physics_process(true)

func impact(point:Vector3,charged:bool):
	# Associate the contact with the closest matching trajectory. Account
	# for one or more frames of network jitter along the flight direction.
	var best=-1
	var gap=INF
	for i in bolts.size():
		var shot=bolts[i]
		if shot.charged!=charged:continue
		var offset=point-shot.origin
		var dir=shot.v.normalized()
		if offset.dot(dir)<-.1 or offset.cross(dir).length()>.45:continue
		var distance=point.distance_to(shot.body.global_position)
		if distance<gap:
			gap=distance
			best=i
	if best>=0:bolts.pop_at(best).body.queue_free()
	var flash=Node3D.new()
	add_child(flash)
	flash.global_position=point
	var flare=glow(flash,2.4 if charged else 1.1)
	var light=lamp(flash,charged)
	var burst=CPUParticles3D.new()
	burst.emitting=false
	burst.mesh=spark
	burst.one_shot=true
	burst.amount=24 if charged else 10
	burst.explosiveness=.97
	burst.lifetime=.34
	burst.direction=Vector3.UP
	burst.spread=118.
	burst.gravity=Vector3.DOWN*12.
	burst.initial_velocity_min=1.4
	burst.initial_velocity_max=6. if charged else 4.
	burst.scale_amount_min=.35
	burst.scale_amount_max=1.4
	burst.particle_flag_align_y=true
	burst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(burst)
	burst.emitting=true
	var fade=create_tween().set_parallel()
	fade.tween_property(light,"light_energy",0.,.21)
	fade.tween_property(flare,"modulate:a",0.,.17)
	fade.tween_property(flare,"pixel_size",flare.pixel_size*1.6,.17)
	fade.chain().tween_callback(flash.queue_free).set_delay(.42)

func tag(point:Vector3,raptor_id:int):
	# The mark stays where the bolt struck, never on the moving target.
	if tags.has(raptor_id):tags[raptor_id].sprite.queue_free()
	var sprite=glow(self,.98)
	sprite.global_position=point
	sprite.hide()
	var scan=get_parent().scanner
	var passed=scan.age<scan.LIFE and point.distance_to(scan.origin)<=scan.sweep_radius()
	tags[raptor_id]={sprite=sprite,left=TRACE_TIME,checked=passed,clear=false}
	set_physics_process(true)

func _physics_process(dt):
	for i in range(bolts.size()-1,-1,-1):
		var shot=bolts[i]
		shot.body.global_position+=shot.v*dt
		var travel=shot.origin.distance_to(shot.body.global_position)
		shot.body.visible=travel>1.4
		if travel>=REACH:
			shot.body.queue_free()
			bolts.remove_at(i)
	var game=get_parent()
	for id in tags.keys():
		var mark=tags[id]
		mark.left-=dt
		if mark.left<=0. or id<0 or id>=game.pack.size() or game.pack[id].hp<=0.:
			mark.sprite.queue_free()
			tags.erase(id)
			continue
		var scan=game.scanner
		var point=mark.sprite.global_position
		if scan.age>=scan.LIFE or point.distance_to(scan.origin)>scan.sweep_radius():
			mark.checked=false
			mark.sprite.hide()
			continue
		if not mark.checked:
			mark.clear=game.valley.clear_line(scan.scan_eye,point)
			mark.checked=true
		mark.sprite.visible=mark.clear
		mark.sprite.modulate.a=(1.-smoothstep(4.3,scan.LIFE,scan.age))*minf(1.,mark.left)
	if bolts.is_empty() and tags.is_empty():set_physics_process(false)

func clear_range():
	for effect in get_children():
		if effect.has_meta("plasma_remains"):effect.queue_free()
	for shot in bolts:shot.body.queue_free()
	for mark in tags.values():mark.sprite.queue_free()
	bolts.clear()
	tags.clear()

# Capture a disposable silhouette before the live model disappears or respawns.
func disintegrate(model:Node3D,charged:bool):
	if DisplayServer.get_name()=="headless" or not is_instance_valid(model):return
	var faces=PackedVector3Array()
	for part in model.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.visible:continue
		var ancestor=part.get_parent()
		while ancestor!=model and ancestor is Node3D and ancestor.visible:
			ancestor=ancestor.get_parent()
		if ancestor!=model:continue
		var mesh:Mesh=part.mesh
		if part.skin and part.get_node_or_null(part.skeleton) is Skeleton3D:
			mesh=part.bake_mesh_from_current_skeleton_pose()
		if mesh:faces.append_array(part.global_transform*mesh.get_faces())
	if faces.is_empty():return
	var bounds=AABB(faces[0],Vector3.ZERO)
	for point in faces:bounds=bounds.expand(point)
	var center=bounds.get_center()
	# Keep the sound independent of the shell so the charged tail can finish.
	var sound=AudioStreamPlayer3D.new()
	sound.bus=&"World"
	sound.stream=preload("res://audio/weapons/disintegrate.wav")
	sound.unit_size=9.
	sound.max_distance=90.
	sound.volume_db=-5. if charged else -7.
	sound.pitch_scale=.86 if charged else 1.
	sound.set_meta("plasma_remains",true)
	add_child(sound)
	sound.global_position=center
	sound.finished.connect(sound.queue_free)
	sound.play()
	faces=Transform3D(Basis.IDENTITY,-center)*faces
	var size=clampf(bounds.get_longest_axis_size()*.5,.18,1.35)
	var shell=MeshInstance3D.new()
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=faces
	shell.mesh=ArrayMesh.new()
	shell.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var burn=ShaderMaterial.new()
	burn.shader=preload("res://weapons/disintegrate.gdshader")
	burn.set_shader_parameter("height",maxf(.01,bounds.size.y))
	burn.set_shader_parameter("grain",.038*size)
	shell.material_override=burn
	shell.set_meta("plasma_remains",true)
	add_child(shell)
	shell.global_transform=Transform3D(Basis.IDENTITY,center)
	var light=lamp(shell,charged)
	light.light_energy*=2.*size
	var flare=glow(shell,size*(2.3 if charged else 1.45))
	var count=roundi(size*(520 if charged else 350))
	var points=surface_points(faces,count)
	embers(shell,points,size,false)
	embers(shell,points,size,true)
	var fade=shell.create_tween().set_parallel()
	fade.tween_method(func(value): burn.set_shader_parameter("progress",value),0.,1.,.52)
	fade.tween_property(light,"light_energy",0.,.64)
	fade.tween_property(flare,"modulate:a",0.,.24)
	fade.chain().tween_callback(shell.queue_free).set_delay(1.)

# Sample proportional to surface area so detail meshes don't attract all the sparks.
func surface_points(faces:PackedVector3Array,count:int)->PackedVector3Array:
	var areas=PackedFloat64Array()
	var total=0.
	for i in range(0,faces.size(),3):
		total+=(faces[i+1]-faces[i]).cross(faces[i+2]-faces[i]).length()
		areas.append(total)
	var rng=RandomNumberGenerator.new()
	var points=PackedVector3Array()
	for i in count:
		var j=3*areas.bsearch(rng.randf()*total)
		var a=faces[j].lerp(faces[j+1],rng.randf())
		points.append(faces[j+2].lerp(a,sqrt(rng.randf())))
	return points

func embers(shell:Node3D,points:PackedVector3Array,size:float,drift:bool):
	var fx=CPUParticles3D.new()
	fx.emitting=false
	fx.one_shot=true
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.emission_shape=CPUParticles3D.EMISSION_SHAPE_POINTS
	fx.emission_points=points
	fx.amount=points.size() if drift else roundi(points.size()*.34)
	fx.lifetime=1. if drift else .42
	fx.explosiveness=.59 if drift else .87
	fx.randomness=.24
	fx.gravity=Vector3.UP*size*(1.9 if drift else -4.)
	fx.direction=Vector3.UP
	fx.spread=110. if drift else 145.
	fx.initial_velocity_min=size*(.12 if drift else 1.2)
	fx.initial_velocity_max=size*(.85 if drift else 4.)
	fx.scale_amount_min=.36
	fx.scale_amount_max=1.34
	fx.color_ramp=Gradient.new()
	fx.color_ramp.colors=PackedColorArray([Color("efffc1"),Color("17ef53"),Color("008f6000")])
	fx.color_ramp.offsets=PackedFloat32Array([0.,.37,1.])
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo=true
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale=true
	mat.albedo_texture=halo
	fx.mesh=QuadMesh.new()
	fx.mesh.size=(Vector2(.084,.084) if drift else Vector2(.06,.19))*size
	fx.mesh.material=mat
	shell.add_child(fx)
	fx.emitting=true
