extends Node3D
# Local -Z is the nose.
const SKY_LAYER=1<<17
const HEIGHT=142.
const RELEASE=2.85
const IMPACT=4.85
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

func loft(rows,mat):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last=[]
	for ring in rows:
		if last:
			for i in ring.size():
				var j=(i+1)%ring.size()
				for v in [last[i],ring[i],ring[j],last[i],ring[j],last[j]]:
					st.add_vertex(v)
		last=ring
	st.generate_normals()
	return part(self,st.commit(),mat,Vector3.ZERO)

func airframe():
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/wing.gdshader")
	var glass=StandardMaterial3D.new()
	glass.albedo_color=Color("182c3b")
	glass.metallic=.67
	glass.roughness=.085
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	# Each station defines the leading edge, trailing edge and crown height.
	for side in [-1.,1.]:
		var rows=[]
		for row in [[0.,-12.,7.,2.],[2.45,-9.8,9.2,1.8],[5.4,-7.2,6.5,1.58],
			[9.,-4.,9.8,.99],[13.,-.44,6.3,.68],[17.,3.12,9.9,.47],
			[24.,9.36,11.45,.21],[26.2,11.32,11.89,.065]]:
			var ring=[]
			var bottom=-minf(1.1,row[3]*.66)
			for f in [[0.,0.],[.025,.17],[.16,.61],[.36,.94],[.5,1.],[.72,.61],[1.,0.],
				[.78,-.55],[.58,-1.],[.28,-1.],[.08,-.49],[.015,-.11]]:
				var y=row[3]*f[1] if f[1]>=0. else -bottom*f[1]
				var z=lerpf(row[1],row[2],f[0])
				if row[0]<=2.45 and f[1]<0.:
					if f[0]==.58:z=4.6
					if f[0]==.28:z=-4.6
					if f[0]==.78:z=5.7
				ring.append(Vector3(side*row[0],y,z))
			rows.append(ring)
		loft(rows,skin)
		# Recessed inlet with a raised lip and tapered engine fairing.
		var duct=[]
		for r in [[-5.55,1.05,2.03],[-4.6,1.34,2.34],[-1.,1.36,2.02],[5.6,.96,.49]]:
			var x=side*4.65
			var cross_section=[]
			for f in [[-1.46,0.],[-1.,.73],[-.83,.92],[-.68,.99],[0.,1.04],[.68,.99],[.83,.92],[1.,.73],[1.46,0.]]:
				cross_section.append(Vector3(x+r[1]*f[0],lerpf(.29,r[2],f[1]),r[0]))
			duct.append(cross_section)
		loft(duct,skin)
		box(self,Vector3(side*4.65,1.46,-5.48),Vector3(1.66,1.03,.09),black)
		box(self,Vector3(side*4.65,2.03,-5.55),Vector3(1.65,.074,.13),steel)
		box(self,Vector3(side*4.65,.4,5.52),Vector3(1.94,.19,.26),black)
		var panes=[]
		for r in [[.035,-9.32,2.7],[1.19,-8.45,2.49],[1.72,-6.65,2.07]]:
			var x=side*r[0]
			panes.append([Vector3(x,1.04,r[1]),Vector3(x,r[2],-6.43),Vector3(x,1.55,-4.6)])
		loft(panes,glass)
	var spine=[]
	for r in [[-9.4,.12,1.12],[-6.38,1.54,2.63],[-5.,1.84,2.59],[-.3,2.1,1.98]]:
		spine.append([Vector3(-r[1],1.,r[0]),Vector3(-r[1]*.72,r[2],r[0]),
			Vector3(r[1]*.72,r[2],r[0]),Vector3(r[1],1.,r[0])])
	loft(spine,skin)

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
	payload.mesh=CapsuleMesh.new()
	payload.mesh.radius=.55
	payload.mesh.height=3.8
	var casing=ShaderMaterial.new()
	casing.shader=steel.shader
	casing.set_shader_parameter("casing",true)
	payload.material_override=casing
	payload.layers|=SKY_LAYER
	add_child(payload)
	payload.top_level=true
	payload.scale=Vector3.ONE*1.9
	var band=CylinderMesh.new()
	band.top_radius=.565
	band.bottom_radius=.565
	band.height=.057
	for offset in [-1.35,-1.21,-.8,.51,.94,1.28]:
		part(payload,band,steel,Vector3.UP*offset)
	for side in [-1.,1.]:
		box(payload,Vector3(side*.535,0.,0.),Vector3(.059,2.1,.12),steel)
		for z in [-2.4,1.84]:
			box(self,Vector3(side*1.16,.28,z),Vector3(.31,.89,.47),steel)
			box(self,Vector3(side*1.19,-.13,z),Vector3(.38,.15,.63),black)
		for i in 3:
			var line=CylinderMesh.new()
			line.top_radius=.044
			line.bottom_radius=.044
			line.height=8.4
			part(self,line,steel,Vector3(side*(1.67+i*.125),-.45,0.)).rotation.x=PI*.5
	for i in 4:
		var fin=box(payload,Vector3.UP*1.16,Vector3(.055,.92,.74),steel)
		fin.rotation.y=i*PI*.5+PI*.25
		fin.position+=fin.basis.z*.68
	advance(0.,at)

func advance(t:float,at:Vector3):
	# The approach is compressed into a few seconds between camera cuts.
	var run=(t-3.25)*84.
	if t<0.:
		run+=t*350.-minf(0.,t+4.)*240.
	global_position=at+across*run+Vector3.UP*(HEIGHT+maxf(0.,-t)*89.)+ahead*20.
	look_at(global_position+across)
	rotate_object_local(Vector3.FORWARD,.16*sin(t*1.6))
	trails.set_shader_parameter("flight",t)
	flames.set_shader_parameter("flight",t)
	flames.set_shader_parameter("thrust",smoothstep(-5.,-4.4,t)*(1.-smoothstep(-2.,-1.,t)))
	var open=smoothstep(-1.9,-.1,t)*(1.-smoothstep(3.4,4.7,t))
	for door in doors:
		door.rotation.z=signf(door.position.x)*open*1.69
	payload.visible=t<IMPACT and t>=-1.9
	if t<RELEASE:
		payload.global_transform=global_transform*Transform3D(Basis(Vector3.RIGHT,PI*.5).scaled(Vector3.ONE*1.9),Vector3.DOWN*(.33+1.67*smoothstep(2.55,RELEASE,t)))
	elif payload.visible:
		var f=(t-RELEASE)/(IMPACT-RELEASE)
		var start=(global_basis*Basis(Vector3.RIGHT,PI*.5)).orthonormalized()
		payload.basis=start.slerp(Basis.from_euler(Vector3(.68*(1.-f),f*2.,0.)),smoothstep(0.,.29,f)).scaled(Vector3.ONE*1.9)
		payload.global_position=at+Vector3.UP*(HEIGHT-2.)*(1.-f*f)+(ahead*20.-across*33.6)*(1.-f)
