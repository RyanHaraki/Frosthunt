extends Node3D

const CLOUD=preload("res://textures/terrain/turbulence.png")
const Plume=preload("res://shaders/strike.gdshader")
enum { CAP, STEM, DUST, FRONT, VEIL, GLOW, EJECTA, CINDERS }
const LIFETIME=[11.,10.3,7.7,1.9,8.,3.8,4.2,11.]
var clouds=[]
var light=OmniLight3D.new()
var veil:MeshInstance3D
var land

func setup(at:Vector3):
	global_position=at
	if "valley" in get_parent():land=get_parent().valley
	add_child(light)
	light.omni_range=145.
	light.omni_attenuation=.72
	light.light_color=Color("ffb55a")
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE
	var volume=SphereMesh.new()
	volume.radius=.5
	volume.height=1.
	volume.radial_segments=24
	volume.rings=14
	var sheet=QuadMesh.new()
	sheet.size=Vector2.ONE
	sheet.subdivide_width=88
	sheet.subdivide_depth=88
	var rng=RandomNumberGenerator.new()
	rng.seed=131
	for kind in [CAP,STEM,DUST,FRONT,VEIL,GLOW,EJECTA,CINDERS]:
		var count=[37,23,55,1,1,1,28,24][kind]
		for i in count:
			var node=MeshInstance3D.new()
			node.mesh=quad
			if kind<=DUST:node.mesh=volume
			if kind==FRONT and land:
				node.mesh=sheet
				node.extra_cull_margin=170.
			if kind==EJECTA:node.extra_cull_margin=68.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat=ShaderMaterial.new()
			mat.shader=Plume
			if kind==FRONT and land:
				mat.set_shader_parameter("relief",land.relief)
				mat.set_shader_parameter("cell_size",land.CELL)
				mat.set_shader_parameter("follow_ground",true)
			mat.render_priority=127 if kind==VEIL else 126
			mat.set_shader_parameter("field",CLOUD)
			mat.set_shader_parameter("offset",Vector2(rng.randf(),rng.randf()))
			mat.set_shader_parameter("kind",kind)
			node.material_override=mat
			add_child(node)
			if kind==VEIL:
				veil=node
				node.extra_cull_margin=210.
				continue
			var dir=Vector3.RIGHT.rotated(Vector3.UP,i*2.399963+rng.randf_range(-.21,.21))
			if kind==CAP:mat.set_shader_parameter("roll_axis",Vector3.UP.cross(dir))
			var fraction=(i+rng.randf())/count
			var ground=0.
			if kind==CINDERS and "valley" in get_parent():
				var point=get_parent().valley.floor_at(at+dir*(7.+fraction*46.))
				if point.y<0.:
					node.queue_free()
					continue
				ground=point.y-at.y
			clouds.append([node,dir,fraction,rng.randf(),kind,ground])
	advance(0.)

func advance(t:float):
	light.light_energy=26.*exp(-t*1.6)
	var swell=1.-exp(-t*3.6)
	var rise=1.-exp(-t*.51)
	var top=rise*66.+swell*7.+maxf(0.,t-4.)*2.
	light.position.y=top*.56
	# The pressure front outruns the slower sheet of lofted earth.
	var distance_to_front=32.*t-1.65*t*t
	var camera=get_viewport().get_camera_3d()
	veil.visible=false
	if camera:
		var distance=camera.global_position.distance_to(global_position)
		var density=smoothstep(-25.,7.,distance_to_front-distance)*(1.-smoothstep(4.65,7.8,t))
		veil.visible=density>.001
		veil.material_override.set_shader_parameter("age",t)
		veil.material_override.set_shader_parameter("opacity",density)
	for c in clouds:
		var node=c[0]
		var a=c[2]
		var b=c[3]
		var kind=c[4]
		# Skip expired shells before sampling the terrain and computing transforms.
		node.visible=(kind!=CINDERS or t>1.) and t<LIFETIME[kind]
		if not node.visible:continue
		var diameter=1.+swell*(23.+b*14.)
		var height=top
		var radius=0.
		var drift=Vector3(1.6,0.,-.6)*t*rise
		var aspect=1.
		match kind:
			CAP:
				var roll=t*(.72+.42*b)+a*3.6
				aspect=.74+.32*b
				radius=sqrt(a)*(swell*12.+rise*23.)+rise*4.*sin(roll)
				height+=rise*(b*17.-a*17.+6.*cos(roll))
				# A cooler skirt curls under the rolling crown.
				if a>.73:
					height-=rise*5.
					radius+=rise*(5.+5.*b)
					diameter*=.73+.24*b
				diameter*=1.13+.23*rise
			STEM:
				height*=a
				radius=(3.+pow(absf(a-.46)*2.,2.)*21.)*swell*b
				drift+=Vector3(sin(9.*a+t),0.,cos(7.*a+t))*rise*2.
				drift*=a
				diameter*=.68+.6*absf(a-.5)
				aspect=1.32
			DUST:
				radius=distance_to_front*(.74+.29*a) if a>.2 else swell*a*145.
				height=swell*(1.+b*3.)+rise*t*(1.+b*2.)
				diameter=swell*(12.+b*11.)+t*8.+.1
				aspect=.52+rise*.38
				if a<.2:
					height*=.28
					aspect=.35
				drift*=.12
				if land:
					var foot:Vector3=global_position+c[1]*radius+drift
					height+=land.h(foot.x,foot.z)-global_position.y
			EJECTA:
				# Fans of soil are brightest on their inner edges.
				var reach=(1.-exp(-1.38*t))*(25.+42.*b)
				var lift=maxf(0.,reach*(.38+.70*a)-3.8*t*t)
				var trail=c[1]*reach+Vector3.UP*lift
				node.material_override.set_shader_parameter("trail",trail)
				height=lift*.5
				radius=reach*.5
				diameter=2.+swell*(2.+6.*b)+3.*t
				drift=Vector3.ZERO
			CINDERS:
				radius=7.+a*46.
				height=c[5]+(5.+10.*b)*.24
				diameter=swell*(5.+10.*b)+.1
				drift=Vector3.ZERO
				aspect=1.2
			FRONT:
				height=1.7
				diameter=1.+t*168.
				drift=Vector3.ZERO
			GLOW:
				diameter=2.+swell*147.
				height*=.73
				drift.z+=.1
		node.position=c[1]*radius+Vector3.UP*height+drift
		var depth=diameter*(.75+.48*a) if kind<=DUST else diameter
		node.scale=Vector3(diameter,diameter*aspect,depth)
		node.material_override.set_shader_parameter("age",t)
