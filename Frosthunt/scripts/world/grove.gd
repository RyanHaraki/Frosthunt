extends RefCounted
const UP=Vector3.UP
var rng=RandomNumberGenerator.new()
var meshes=[]
var range_end=[]
var short_grass
var uvquad=[Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]
# Keep one continuous texture across strips that can follow separate terrain triangles.
func strip_uvs(count):
	var result=PackedVector2Array()
	for i in count:
		for uv in uvquad:result.append(Vector2((i+uv.x)/count,uv.y))
	return result
func register(m,d=0):
	meshes.append(m)
	range_end.append(d)
func branch(tex):
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/foliage.gdshader")
	m.set_shader_parameter("leaf",tex)
	return m
func surface(m):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	return st
func blade(st,p,axis,len_,width,bend,rise,ribs,tint,rooted=false):
	var side=axis.cross(UP)
	var a=rng.randf_range(-.36,.36)
	# Grounded blades get their slope from the terrain, never from random roll.
	var wing=side if rooted else side.rotated(axis,a)
	var strip=strip_uvs(2) if rooted else uvquad
	for j in ribs:
		for uv in strip:
			var t=(j+1.-uv.y)/ribs
			var point=p+axis*len_*t+UP*(rise*t+4*t*(1.-t)*bend)
			var n=(UP*.85+axis*(bend*(t-.2)-rise*.2)).normalized()
			st.set_normal(n)
			st.set_uv(Vector2(uv.x,1.-t))
			st.set_color(Color(tint*(.64+t*.56),tint*(.69+t*.54),tint*(.58+t*.47)))
			st.add_vertex(point+wing*(uv.x-.5)*width)
const GROWTH=preload("res://scripts/world/growth.gd")
func petals():
	var m=StandardMaterial3D.new()
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.roughness=.77
	m.backlight_enabled=true
	m.backlight=Color(.18,.14,.09)
	return m
func physical(tex,detail,tiling):
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/surface.gdshader")
	m.set_shader_parameter("albedo",tex)
	m.set_shader_parameter("detail",detail)
	m.set_shader_parameter("tiling",tiling)
	return m
func bark(palm):
	return physical(preload("res://textures/foliage/trunk.png") if palm else preload("res://textures/foliage/cedar.png"),preload("res://textures/foliage/bark_pbr.png"),1.25)
func trunk(palm):
	var m=bark(palm)
	var st=surface(m)
	var rows=[[-.65,.55],[.07,.44],[.62,.322],[2.,.29],[5.,.25],[9.,.213],[12.,.17],[13.45,.16],[14.,.23 if palm else .02]]
	for j in range(rows.size()-1):
		for i in 11:
			for uv in uvquad:
				var row=rows[j+int(uv.y)]
				var a=(i+uv.x)*TAU/11.
				var d=Vector3(cos(a),0,sin(a))
				var y=row[0]
				var r=row[1]*(.82 if palm else 1.)*(1.+.22*max(0.,1.-y)*sin(a*5.))
				var v=clamp(.71+y*.22,.47,1.)
				st.set_color(Color(v,v,v))
				st.set_normal(d)
				st.set_uv(Vector2((i+uv.x)/11.,y*.43))
				st.add_vertex(d*r+UP*y+Vector3.RIGHT*(.58 if palm else .22)*pow(max(0.,y)/14.,2.))
	st.index()
	return st.commit()
func crown(kind):
	var st=surface(branch([preload("res://textures/effects/spray0.png"),preload("res://textures/foliage/sprig.png"),preload("res://textures/foliage/frond.png")][kind]))
	var count=[28,19,17][kind]
	for i in count:
		var t=i/float(count)
		var axis=Vector3.RIGHT.rotated(UP,i*2.4+rng.randf_range(-.38,.38))
		var shade=rng.randf_range(.71,1.08)
		if kind==2:
			blade(st,Vector3(.58,13.79,0),axis,(4.53-1.57*t)*shade,2.02,1.76-t*.93,-2.3+5.53*t,3,shade*(.79+.44*t))
		elif kind==1:
			blade(st,Vector3(.22,7.8+t*5.88,0),axis,(5.-t*2.5)*shade,3.56,.48,2.3*t+rng.randf_range(-.84,.6),2,shade)
		else:
			blade(st,Vector3(.15,6.6+t*7.25,0),axis,(3.63-2.74*t)*shade,3.16-t*1.8,.4,-1.+2.8*t,2,shade*1.14)
	st.index()
	return st.commit()
func plant(tex,kind):
	var m=branch(tex)
	m.set_shader_parameter("wind",.025)
	var st=surface(m)
	for i in [8,7,3][kind]:
		var axis=Vector3.RIGHT.rotated(UP,i*2.4)
		if kind<2:
			var f=rng.randf_range(.28,1.)
			blade(st,Vector3.DOWN*.055,axis,(1.55-f)*(.86 if kind==0 else 1.1),.53 if kind==0 else .84,.37,f*.9,2,rng.randf_range(.79,1.23))
		else:
			blade(st,-axis*.07-UP*.09,axis,.14,.96,.0,.58,1,1.05,true)
	st.index()
	return st.commit()
func rock():
	var m=physical(preload("res://textures/terrain/granite.png"),preload("res://textures/terrain/mineral_pbr.png"),1.92)
	var st=surface(m)
	var sphere=SphereMesh.new()
	sphere.radial_segments=9
	sphere.rings=5
	for v in sphere.get_faces():
		var n=v.normalized()
		var p=v*(1.+.14*sin(v.x*16.+v.z*9.)+.19*sin(v.y*12.))
		st.set_normal(n)
		st.set_uv(Vector2(v.x+v.y,v.z+v.y))
		st.set_color(Color("94a156") if n.y>.46 else Color("afa997"))
		st.add_vertex(p*Vector3(1.59,.87,1.))
	st.index()
	return st.commit()
func _init():
	rng.seed=284
	register(trunk(false))
	register(trunk(true))
	for k in 3:register(crown(k))
	register(plant(preload("res://textures/foliage/fern.png"),0),84.)
	register(plant(preload("res://textures/foliage/fan.png"),1),103.)
	short_grass=plant(preload("res://textures/foliage/reed.png"),2)
	register(short_grass,64.)
	register(rock(),136.)

	register(outcrop(true),125.)
	register(outcrop(false),125.)
	register(outcrop(2),125.)
	register(outcrop(3),125.)
	for i in 3:register(GROWTH.new().make(self,i))
	for i in 3:register(GROWTH.new().herb(self,i),96.)
func outcrop(red):
	var st=SurfaceTool.new()
	var m=physical(preload("res://textures/terrain/granite.png"),preload("res://textures/terrain/mineral_pbr.png"),1.84)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var rows=[[-.48,1.4],[.02,1.2],[.19,.91],[.38,.83],[.4,.72],[.65,.58],[.69,.76],[.76,.94],[.91,.88],[1.,.56],[1.026,.001]] if red else [[-.45,1.22],[.02,1.01],[.31,.9],[.74,.74],[1.,.47],[1.04,.001]]
	if int(red)==2:rows=[[-.46,1.32],[.02,1.21],[.2,.91],[.27,.94],[.33,.71],[.64,.68],[.83,.54],[.92,.56],[1.,.32],[1.024,.001]]
	if int(red)==3:rows=[[-.46,1.31],[.04,1.31],[.15,1.13],[.18,1.16],[.36,.93],[.47,.91],[.55,.83],[.77,.64],[.98,.32],[1.,.001]]
	var n=13
	for j in range(rows.size()-1):
		for i in n:
			var normal=Vector3.RIGHT.rotated(UP,(i+.5)*TAU/n)
			for uv in uvquad:
				var y=j+int(uv.y)
				var angle=(i+uv.x)*TAU/n
				var point=Vector3.RIGHT.rotated(UP,angle)
				var t=rows[y][0]
				var r=rows[y][1]*(1.+.11*sin(angle*3.+2.*t)+.084*cos(5*angle))
				var tint=Color("ffac84") if red else Color("828690")
				if not red and t>.75:tint=Color("e4eaef")
				if red and y in [2,4,6,9]:tint=Color("ffdeaf")
				st.set_color(tint)
				st.set_normal((normal+UP*(1.2 if y>=rows.size()-2 else .35)).normalized())
				st.set_uv(Vector2(angle*.78,t*3.2))
				st.add_vertex(point*r*Vector3(1.,1.,.91)+UP*(t+.046*sin(angle*3.+t))+Vector3.RIGHT*t*.21)
	st.index()
	return st.commit()
