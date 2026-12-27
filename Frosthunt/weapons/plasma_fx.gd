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
	for shot in bolts:shot.body.queue_free()
	for mark in tags.values():mark.sprite.queue_free()
	bolts.clear()
	tags.clear()
