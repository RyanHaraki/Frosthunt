extends MultiMeshInstance3D
# Wildlife prints light up with the sweep but never steer the raptor bearing.
const LIMIT=192
var cursor=0
var clock=0.

func _ready():
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/snow_tracks.gdshader")
	plane.material=mat
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=plane
	multimesh.instance_count=LIMIT
	multimesh.visible_instance_count=0
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_sweep(origin:Vector3,radius:float,reveal:float):
	var mat=multimesh.mesh.material
	mat.set_shader_parameter("sweep",Vector4(origin.x,origin.z,radius,reveal))
	mat.set_shader_parameter("sweep_height",origin.y)

func advance(fauna,viewer,dt):
	clock+=dt
	multimesh.mesh.material.set_shader_parameter("now",clock)
	for a in fauna.animals.values():
		if a.k not in [fauna.HARE,fauna.FOX,fauna.SAIGA]:continue
		var p=a.node.position
		if p.distance_squared_to(viewer)>32.*32.:continue
		var hare=a.k==fauna.HARE
		var hoof=a.k==fauna.SAIGA
		var gap=.56 if hare else (.64 if hoof else .34)
		if a.state==fauna.FLEE:gap*=2.
		var last=a.get("last_pad",p)
		if not a.has("last_pad") or last.distance_to(p)>4.:
			a.last_pad=p
			continue
		var delta=Vector3(p.x-last.x,0.,p.z-last.z)
		if delta.length_squared()<gap*gap:continue
		var land=fauna.land
		var feet=land.ground(p.x,p.z)
		if absf(p.y-feet.y-fauna.BELLY[a.k])>.06:continue
		a.last_pad=p
		if land.zone(p.x,p.z).g>.4 or land.moisture(p.x,p.z)>.04:continue
		var slope=land.gradient(feet)
		if slope.length_squared()>.16:continue
		var up=Vector3(-slope.x,1.,-slope.y).normalized()
		var basis=Basis.looking_at(delta.slide(up),up)
		a.pad_side=-a.get("pad_side",1.)
		var at=feet+Vector3.UP*.009
		if not hare:at+=basis.x*a.pad_side*(.08 if hoof else .03)
		var size=.40 if hare else (.16 if hoof else .12)
		multimesh.set_instance_transform(cursor,Transform3D(basis.scaled(Vector3.ONE*size),at))
		multimesh.set_instance_custom_data(cursor,Color(0. if hare else (2. if hoof else 1.),clock,0.))
		cursor=(cursor+1)%LIMIT
		multimesh.visible_instance_count=mini(LIMIT,multimesh.visible_instance_count+1)
