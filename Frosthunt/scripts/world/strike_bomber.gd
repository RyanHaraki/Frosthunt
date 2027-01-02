extends Node3D
# Local -Z is the nose. A faceted spine joins the continuous cranked wing.
const SKY_LAYER=1<<17
const HEIGHT=142.
const RELEASE=2.85
const IMPACT=4.85
var across:Vector3
var ahead:Vector3
var payload=MeshInstance3D.new()
func setup(at:Vector3,forward:Vector3):
	ahead=forward
	across=ahead.cross(Vector3.UP)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections=[
		[0.,-12.,9.,2.2],[2.,-10.,10.,1.75],[5.,-7.,6.,1.65],
		[8.,-4.,10.,1.2],[12.,-.4,6.,.78],[17.,4.,10.,.55],
		[24.,10.,12.,.16],[27.,12.,12.5,.06]]
	for side in [-1.,1.]:
		var last=[]
		for row in sections:
			var x=row[0]*side
			var ring=[Vector3(x,0,row[1]),Vector3(x,row[3],lerpf(row[1],row[2],.48)),Vector3(x,0,row[2]),Vector3(x,-.55*row[3],lerpf(row[1],row[2],.57))]
			if last:
				for i in 4:
					var j=(i+1)%4
					st.set_color(Color(["384555","242d3c","111926","202a38"][i]))
					for v in [last[i],ring[i],ring[j],last[i],ring[j],last[j]]:
						st.set_uv(Vector2(absf(v.x),v.z))
						st.add_vertex(v)
			last=ring
	var shell=MeshInstance3D.new()
	st.generate_normals()
	shell.mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/wing.gdshader")
	shell.material_override=mat
	add_child(shell)
	for side in [-1.,1.]:
		for k in 3:
			var light=MeshInstance3D.new()
			light.mesh=BoxMesh.new()
			light.mesh.size=Vector3(2.6,.28,.55)
			light.position=Vector3(side*5.,-.9,4.+k*.74)
			light.material_override=StandardMaterial3D.new()
			light.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			light.material_override.albedo_color=Color("69e5ff")
			add_child(light)
	payload.mesh=CapsuleMesh.new()
	payload.mesh.radius=.55
	payload.mesh.height=3.8
	payload.material_override=StandardMaterial3D.new()
	payload.material_override.albedo_color=Color("161b21")
	add_child(payload)
	payload.top_level=true
	payload.scale=Vector3.ONE*1.9
	var band=MeshInstance3D.new()
	band.mesh=CylinderMesh.new()
	band.mesh.top_radius=.565
	band.mesh.bottom_radius=.565
	band.mesh.height=.32
	band.position.y=-.94
	band.material_override=StandardMaterial3D.new()
	band.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	band.material_override.albedo_color=Color("ff9b38")
	payload.add_child(band)
	for i in 4:
		var fin=MeshInstance3D.new()
		fin.mesh=BoxMesh.new()
		fin.mesh.size=Vector3(.09,.92,.74)
		fin.rotation.y=i*PI*.5
		fin.position=Vector3.UP*1.16+fin.basis.z*.68
		fin.material_override=payload.material_override
		payload.add_child(fin)
	for part in find_children("*","MeshInstance3D",true,false):part.layers|=SKY_LAYER
	advance(0.,at)
func advance(t:float,at:Vector3):
	global_position=at+across*(t-3.25)*84.+Vector3.UP*HEIGHT+ahead*20.
	look_at(global_position+across)
	rotate_object_local(Vector3.FORWARD,.28*sin(t*1.6))
	payload.visible=t>=RELEASE and t<IMPACT
	if payload.visible:
		var f=(t-RELEASE)/(IMPACT-RELEASE)
		payload.rotation=Vector3(.68*(1.-f),f*2.,0.)
		payload.global_position=at+Vector3.UP*(HEIGHT-2.)*(1.-f*f)+(ahead*20.-across*33.6)*(1.-f)
