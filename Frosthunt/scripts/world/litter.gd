extends Node3D
# Identical deterministic cells for rendering and authoritative contact tests.
# Positions are inset from their cell edges so contact only needs the two
# endpoints of a short movement segment, even across a cell boundary.
const CELL=5.7
const EXTRA=[1.2,10.,40.]
const GAIN=[-23.,-10.,-2.]
var land
var center=Vector2i(9999,9999)
var batches=[]
var cells={}
var reserve=-1
var rng=RandomNumberGenerator.new()
func setup(valley):
	land=valley
	for kind in 2:
		var batch=MultiMeshInstance3D.new()
		batch.multimesh=MultiMesh.new()
		batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh=cluster(kind)
		batch.multimesh.instance_count=225
		batch.multimesh.visible_instance_count=0
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end=39.
		batches.append(batch.multimesh)
		add_child(batch)
func cluster(kind):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.96
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	if kind==0:
		var parts=[[Vector3(-.31,.022,.09),Vector3(.06,.023,-.04),.021,.014],[Vector3(.05,.022,-.04),Vector3(.31,.018,-.06),.015,.01],[Vector3(.02,.023,-.033),Vector3(.16,.032,-.19),.011,.005]]
		for part in parts:
			var stick=CylinderMesh.new()
			stick.radial_segments=6
			stick.rings=0
			stick.bottom_radius=part[2]
			stick.top_radius=part[3]
			stick.height=part[0].distance_to(part[1])
			var axis=(part[1]-part[0]).normalized()
			append(st,stick,Basis(Quaternion(Vector3.UP,axis)),part[0].lerp(part[1],.5),Color("825837"))
	else:
		var stones=[Vector3(.015,.022,0.),Vector3(-.11,.012,.055),Vector3(.093,.018,-.103),Vector3(-.006,.009,-.152),Vector3(.126,.011,.055)]
		for i in stones.size():
			var pebble=SphereMesh.new()
			pebble.radial_segments=6
			pebble.rings=2
			pebble.radius=1.
			pebble.height=2.
			var size=[.106,.063,.079,.034,.046][i]
			var shape=Basis(Vector3.UP,i*1.7).scaled(Vector3(1.,.56,.77)*size)
			append(st,pebble,shape,stones[i],Color("827865").lightened(.05*i))
	st.generate_normals()
	return st.commit()
func append(st,mesh,basis,p,color):
	for v in mesh.get_faces():
		st.set_color(color.lightened(.16) if v.y>mesh.get_aabb().size.y*.47 else color)
		st.add_vertex(p+basis*v)
func key(p):return Vector2i(floori(p.x/CELL),floori(p.z/CELL))
func reset_map():
	reserve=land.reserve
	cells.clear()
	center=Vector2i(9999,9999)

func item(k):
	if reserve!=land.reserve:reset_map()
	if cells.has(k):return cells[k]
	if cells.size()>1500:cells.clear()
	cells[k]=null
	rng.seed=hash(k)^0x2b35a91
	if rng.randf()>.22:return null
	var p=land.ground(k.x*CELL+rng.randf_range(.65,CELL-.65),k.y*CELL+rng.randf_range(.65,CELL-.65))
	# The winter map stores the ice mask in the shore channel.
	if land.reserve==land.FRONTIER and land.moisture(p.x,p.z)>.04:return null
	if p.y<20.09 or not land.accessible(p) or land.walk(p).distance_to(p)>.04:return null
	var g=land.gradient(p)
	var normal=Vector3(-g.x,1.,-g.y).normalized()
	var b=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf()*TAU)
	var scale_factor=rng.randf_range(.87,1.19)
	var thing={kind=rng.randi_range(0,1),at=p,pose=Transform3D(b.scaled(Vector3.ONE*scale_factor),p),size=scale_factor}
	cells[k]=thing
	return thing
func refresh(p):
	if reserve!=land.reserve:reset_map()
	var q=key(p)
	if center==q:return
	center=q
	var counts=[0,0]
	for i in range(-7,8):
		for j in range(-7,8):
			var thing=item(q+Vector2i(i,j))
			if thing==null:continue
			var k=thing.kind
			batches[k].set_instance_transform(counts[k],thing.pose)
			counts[k]+=1
	for i in 2:batches[i].visible_instance_count=counts[i]
func contact(a,b):
	if a.distance_squared_to(b)<.000001:return null
	var start=key(a)
	var end=key(b)
	for k in ([start] if start==end else [start,end]):
		var t=item(k)
		if t==null:continue
		var inv=t.pose.affine_inverse()
		var p=inv*a
		var q=inv*b
		var u=Vector2(p.x,p.z)
		var v=Vector2(q.x,q.z)
		var near=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,u,v)
		# A boot plus the width of the cluster. Only trigger on entry.
		var reach=Vector2(.44,.27) if t.kind==0 else Vector2(.33,.33)
		if (u/reach).length_squared()>1. and (near/reach).length_squared()<=1.:return t
	return null
