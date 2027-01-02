extends Node3D
# Local -Z is the nose.
const SKY_LAYER=1<<17
# Shot coordinates. Zero is rack release, with seven seconds to the flash.
const RELEASE=0.
const IMPACT=7.
const SPEED=218.
const HEIGHT=240.45
const RACK_Y=-.35
const SCALE=.84
const CROSSING=IMPACT*.56
var across:Vector3
var ahead:Vector3
var payload=MeshInstance3D.new()
var doors=[]
var trails=ShaderMaterial.new()
var steel=ShaderMaterial.new()
var black=StandardMaterial3D.new()
var lamp=StandardMaterial3D.new()

func part(parent,mesh,material,pos):
	var item=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=material
	item.position=pos
	item.layers|=SKY_LAYER
	parent.add_child(item)
	return item

func box(parent,pos,size,material):
	var mesh=BoxMesh.new()
	mesh.size=size
	return part(parent,mesh,material,pos)

func airframe():
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/wing.gdshader")
	var glass=skin.duplicate()
	glass.set_shader_parameter("canopy",true)
	var body=preload("res://models/flight/airframe.glb").instantiate()
	add_child(body)
	for mesh in body.find_children("*","MeshInstance3D"):
		mesh.material_override=glass if mesh.name.begins_with("Canopy") else skin
		mesh.layers|=SKY_LAYER
	for side in [-1.,1.]:
		box(self,Vector3(side*4.65,1.39,-5.54),Vector3(1.59,.93,.09),black)
		box(self,Vector3(side*4.65,1.86,-5.55),Vector3(1.61,.044,.13),steel)
		box(self,Vector3(side*4.65,.4,5.52),Vector3(1.94,.19,.26),black)

func bay():
	var panel=ShaderMaterial.new()
	panel.shader=preload("res://shaders/wing.gdshader")
	panel.set_shader_parameter("door",true)
	box(self,Vector3(0,.46,0),Vector3(4.92,.2,9.24),black)
	for side in [-1.,1.]:
		box(self,Vector3(0,-.34,side*4.61),Vector3(4.9,1.5,.055),black)
		box(self,Vector3(side*2.45,-.34,0),Vector3(.07,1.5,9.2),black)
		var hinge=Node3D.new()
		add_child(hinge)
		hinge.position=Vector3(side*2.45,-1.1,0)
		doors.append(hinge)
		box(hinge,Vector3(-side*1.22,.01,0),Vector3(2.43,.085,9.16),panel)
		for i in range(-4,5):
			box(hinge,Vector3(-side*1.2,.087,i),Vector3(2.26,.082,.082),steel)
			box(self,Vector3(side*2.31,-.34,i),Vector3(.2,1.48,.13),steel)
			if i%2==0:
				box(self,Vector3(side*2.15,-.64,i),Vector3(.17,.044,.37),lamp)
		for x in [.23,1.2,2.2]:
			box(hinge,Vector3(-side*x,.09,0),Vector3(.09,.1,9.08),steel)
		box(self,Vector3(side*1.49,.26,0),Vector3(.26,.43,8.7),steel)

var flames=ShaderMaterial.new()
func exhaust():
	trails.shader=Shader.new()
	trails.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float flight;
void vertex(){
	VERTEX.x+=UV.y*(sin(VERTEX.z*.23-flight*16.)*.23+VERTEX.x*1.9);
	VERTEX.y+=UV.y*(cos(VERTEX.z*.14-flight*10.)*.36-.9);
}
void fragment(){
	float x=abs(UV.x-.5)*2.;
	float fade=smoothstep(0.,.032,UV.y)*pow(1.-UV.y,1.8);
	ALBEDO=vec3(.79,.88,.97);
	ALPHA=fade*(.26*exp(-x*x*6.)+.23*exp(-x*x*95.));
}
"""
	flames.shader=Shader.new()
	flames.shader.code="""
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float thrust;
uniform float flight;
void vertex(){
	VERTEX.z*=.035+thrust;
}
float noise(vec2 p){
	vec2 q=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	vec4 h=fract(sin(dot(q,vec2(13.1,71.7))+vec4(0.,13.1,71.7,84.8))*4331.51);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
void fragment(){
	float t=UV.y;
	float x=UV.x*2.-1.;
	vec2 p=vec2(x*6.,t*18.-flight*31.+MODEL_MATRIX[3].y*.03);
	float eddies=noise(p)+.5*noise(p*2.9)+.25*noise(p*6.1)-.875;
	float r=abs(x+eddies*.14*t)/(.28+.08*t);
	float wave=cos(41.*t-3.*sin(t*2.)+flight*2.);
	float hot=exp(-r*r*(2.6+wave))*max(0.,1.-t*1.3);
	float fringe=exp(-r*r*1.55)*(.78+eddies*.85);
	vec3 fire=mix(vec3(.19,.46,1.),vec3(1.,.28,.048),smoothstep(.01,.25,t+eddies*.07));
	ALBEDO=fire*fringe*.82+vec3(.88,.77,.60)*hot+vec3(.35,.09,.015)*exp(-r*r*.38);
	ALPHA=(.03+.97*thrust)*pow(1.-t,.92)*(1.-smoothstep(.78,.99,abs(x)));
}
"""
	for side in [-1.,1.]:
		for angle in [0.,PI*.5]:
			var ribbon=PlaneMesh.new()
			ribbon.size=Vector2(1.7,78.)
			ribbon.subdivide_depth=64
			part(self,ribbon,trails,Vector3(side*25.87,0.,50.88)).rotation.z=angle
		box(self,Vector3(side*4.65,.8,5.65),Vector3(2.36,.58,.56),black)
		for y in [.54,1.1]:
			for slot in 12:
				var lip=box(self,Vector3(side*(3.57+slot*.196),y,5.79),Vector3(.18,.085,.57),steel)
				lip.rotation.x=.08 if y>1. else -.08
		for i in 2:
			var pos=Vector3(side*(4.11+i*1.08),.82,5.95)
			box(self,pos,Vector3(.94,.29,.06),lamp)
			for angle in [0.,PI*.5]:
				var plume=PlaneMesh.new()
				plume.size=Vector2(3.4,10.6)
				plume.center_offset=Vector3(0,0,5.3)
				var jet=part(self,plume,flames,pos)
				jet.rotation.z=angle
				jet.scale.y=.54
				jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func setup(at:Vector3,forward:Vector3):
	ahead=forward
	across=ahead.cross(Vector3.UP)
	steel.shader=preload("res://shaders/wing.gdshader")
	steel.set_shader_parameter("hardware",true)
	black.albedo_color=Color("0c1016")
	lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color=Color("ffaf59")
	airframe()
	bay()
	exhaust()
	var prop=preload("res://models/flight/payload.glb").instantiate()
	payload.mesh=prop.find_children("*","MeshInstance3D")[0].mesh
	prop.free()
	var casing=ShaderMaterial.new()
	casing.shader=steel.shader
	casing.set_shader_parameter("casing",true)
	payload.material_override=casing
	payload.layers|=SKY_LAYER
	add_child(payload)
	payload.top_level=true
	payload.scale=Vector3.ONE*SCALE
	var band=CylinderMesh.new()
	band.top_radius=.565
	band.bottom_radius=.565
	band.height=.057
	for offset in [-1.16,-.8,.51,.71]:
		part(payload,band,steel,Vector3.UP*offset)
	for side in [-1.,1.]:
		box(payload,Vector3(side*.535,0.,0.),Vector3(.059,1.43,.12),steel)
		for z in [-.67,.38]:
			box(self,Vector3(side*.62,.15,z),Vector3(.28,.50,.24),steel)
			box(self,Vector3(side*.32,.24,z),Vector3(.64,.26,.21),black)
			box(self,Vector3(side*.68,-.13,z),Vector3(.38,.15,.28),black)
		for i in 3:
			var line=CylinderMesh.new()
			line.top_radius=.044
			line.bottom_radius=.044
			line.height=8.4
			part(self,line,steel,Vector3(side*(1.67+i*.125),-.45,0.)).rotation.x=PI*.5
	for i in 4:
		var fin=box(payload,Vector3.UP*1.16,Vector3(.055,.92,.74),steel)
		fin.rotation.y=i*PI*.5+PI*.25
		fin.position+=fin.basis.z*.57
	advance(0.,at)

func advance(t:float,at:Vector3):
	# The approach is compressed into a few seconds between camera cuts.
	var run=(t-CROSSING)*SPEED
	global_position=at+across*run+Vector3.UP*(HEIGHT+maxf(0.,-t-2.)*89.)
	look_at(global_position+across)
	rotate_object_local(Vector3.FORWARD,.16*sin(t*1.6)*(1.-smoothstep(-3.,-1.9,t)))
	trails.set_shader_parameter("flight",t)
	flames.set_shader_parameter("flight",t)
	flames.set_shader_parameter("thrust",smoothstep(-5.,-4.4,t)*(1.-smoothstep(-2.,-1.,t)))
	var open=smoothstep(-1.9,-.45,t)*(1.-smoothstep(1.2,2.,t))
	for door in doors:
		door.rotation.z=signf(door.position.x)*open*1.69
	payload.visible=t>=-2. and t<IMPACT
	if not payload.visible:return
	# Keep the rack pose through door travel. Pitch only after the fins clear.
	var f=clampf((t-RELEASE)/(IMPACT-RELEASE),0.,1.)
	var lag=maxf(0.,(f-.1)/.9)
	var pitch=PI*.5-atan2(2.*(HEIGHT+RACK_Y)*f,SPEED*IMPACT*(1.-.88*lag/.9))*smoothstep(.84,1.65,t)
	var pose=global_basis*Basis(Vector3.RIGHT,pitch)
	var center=to_global(Vector3.UP*RACK_Y)
	if t>RELEASE:
		# The animation starts with the carrier's tangent and eases behind it.
		center=at+across*(SPEED*IMPACT*(f-.44*lag*lag-.56))+Vector3.UP*(HEIGHT+RACK_Y)*(1.-f*f)
	payload.global_transform=Transform3D(pose.scaled(Vector3.ONE*SCALE),center)
