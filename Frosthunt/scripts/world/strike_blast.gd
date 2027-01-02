extends Node3D

# Turbulent billboards form a rolling cap, a rising column and a dust front.
const CLOUD=preload("res://textures/terrain/turbulence.png")
const Plume=preload("res://shaders/strike.gdshader")
var clouds=[]
var light=OmniLight3D.new()
var ring=MeshInstance3D.new()
func setup(at:Vector3):
	global_position=at
	add_child(light)
	light.omni_range=130.
	light.light_color=Color("ffb55a")
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE
	var rng=RandomNumberGenerator.new()
	rng.seed=131
	for i in 86:
		var node=MeshInstance3D.new()
		node.mesh=quad
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat=ShaderMaterial.new()
		mat.shader=Plume
		mat.render_priority=126
		mat.set_shader_parameter("field",CLOUD)
		mat.set_shader_parameter("offset",Vector2(rng.randf(),rng.randf()))
		mat.set_shader_parameter("dust",i>=56)
		node.material_override=mat
		add_child(node)
		var dir=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		clouds.append([node,dir,rng.randf(),rng.randf()])
	add_child(ring)
	ring.mesh=TorusMesh.new()
	ring.mesh.inner_radius=.93
	ring.mesh.outer_radius=1.
	ring.material_override=StandardMaterial3D.new()
	ring.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	advance(0.)

func advance(t:float):
	light.light_energy=14.*exp(-t*2.)
	ring.visible=t<1.7
	ring.position.y=1.3
	ring.scale=Vector3(1.+t*90.,22.,1.+t*90.)
	ring.material_override.albedo_color=Color(1.,.85,.63,.6*(1.-smoothstep(.1,1.7,t)))
	var rise=1.-exp(-t*.55)
	var swell=1.-exp(-t*3.)
	for i in clouds.size():
		var c=clouds[i]
		var node=c[0]
		var a=c[2]
		var b=c[3]
		var height=rise*(72.+8.*b)
		var diameter=1.+swell*(20.+b*16.)
		var radius=sqrt(a)*rise*36.
		if i>=56:
			height=swell*(2.+b*5.)
			radius=(1.-exp(-t*.91))*(54.+a*25.)
			diameter*=.75
		elif i>=32:
			height*=a
			radius*=.25
			diameter*=.8
		else:
			height-=a*9.*rise
			diameter*=1.28
		node.position=c[1]*radius+Vector3.UP*height
		node.scale=Vector3.ONE*diameter
		node.material_override.set_shader_parameter("age",t)
