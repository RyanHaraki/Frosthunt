extends Node3D

# Local death camera only. Tile transforms belong to this scene. Leave the
# valley's collision, cover and procedural placement data intact for the host.
const SPEED=79.0
const RADIUS=82.0
var land
var center:Vector3
var falls=[]
var brush=[]
var flights=[]
var breaks=[]
var burn=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()

func setup(game,at:Vector3):
	land=game.valley
	center=land.floor_at(at)
	rng.seed=hash(center)
	_make_burn()
	var radius=Vector3(RADIUS,0,RADIUS)
	var low:Vector2i=land.tile(center-radius)
	var high:Vector2i=land.tile(center+radius)
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var tile=land.tiles.get(Vector2i(x,z))
			if not tile:continue
			for node in tile.get_children():
				if node is MultiMeshInstance3D:
					_collect(node.multimesh)
				elif node is MeshInstance3D and node.mesh==land.grid:
					var patch=MeshInstance3D.new()
					patch.mesh=node.mesh
					patch.material_override=burn
					patch.custom_aabb=node.custom_aabb
					patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(patch)
					patch.global_transform=node.global_transform
	_splinters()
	_eject()
	advance(0.)

func _collect(mm:MultiMesh):
	var kind:int=land.grove.meshes.find(mm.mesh)
	# Outcrops are bedrock. Small loose stones use mesh 8.
	if kind in [9,10,11,12]:return
	var tree=kind in [0,1,2,3,4,13,14,15] or (kind==-1 and mm.mesh.get_aabb().size.y>5.)
	for i in mm.instance_count:
		var tr=mm.get_instance_transform(i)
		var delta=(tr.origin-center)*Vector3(1,0,1)
		var d=delta.length()
		if d>RADIUS:continue
		var out=delta/d if d>.01 else Vector3.RIGHT
		if tree:
			# Crown and trunk are separate draws with a common root. Use the
			# same hinge, lean and timing even for a wider crown.
			var noise=sin(tr.origin.x*17.+tr.origin.z*9.)
			if d>75.+noise*7.:continue
			out=out.rotated(Vector3.UP,noise*.19)
			if kind in [0,1] and d<57.:
				breaks.append([tr,out,d])
			var reach=10.*tr.basis.y.length()
			var end=tr.origin+out*reach
			var rise=land.h(end.x,end.z)-tr.origin.y
			var angle=atan2(reach,rise+.85)
			falls.append([mm,i,tr,d/SPEED,Vector3.UP.cross(out),angle,.48+d*.011+noise*.13])
		elif kind==8 and d<53.:
			_launch(mm,i,tr,out,d,(1.-d/65.)/maxf(1.,tr.basis.y.length()))
		elif d<60.+sin(tr.origin.x*2.+tr.origin.z)*6.:
			brush.append([mm,i,tr,d/SPEED])

func _splinters():
	if breaks.is_empty():return
	var batch=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	var wood=CylinderMesh.new()
	wood.radial_segments=5
	wood.rings=0
	wood.top_radius=.04
	wood.bottom_radius=.14
	wood.height=1.
	var bark=StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo=true
	wood.material=bark
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=wood
	mm.instance_count=mini(180,breaks.size()*3)
	batch.multimesh=mm
	add_child(batch)
	for i in mm.instance_count:
		var source=breaks[i%breaks.size()]
		var tree:Transform3D=source[0]
		var p=tree*Vector3.UP*rng.randf_range(1.5,8.)
		var out:Vector3=source[1].rotated(Vector3.UP,rng.randf_range(-.42,.42))
		var size=Vector3(rng.randf_range(.35,1.),rng.randf_range(.45,2.4),rng.randf_range(.3,.85))
		var tr=Transform3D(Basis.from_scale(size),p)
		mm.set_instance_color(i,Color("36231b").lerp(Color("c88953"),rng.randf()))
		mm.set_instance_transform(i,Transform3D(tr.basis,tree.origin-Vector3.UP*3.))
		_launch(mm,i,tr,out,source[2],rng.randf_range(.42,.96),true)

func _eject():
	# One draw for the hot, jagged clods thrown above the dust front.
	var batch=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=land.grove.meshes[8]
	mm.instance_count=224
	batch.multimesh=mm
	var coal=StandardMaterial3D.new()
	coal.vertex_color_use_as_albedo=true
	coal.roughness=1.
	batch.material_override=coal
	add_child(batch)
	for i in mm.instance_count:
		var out=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var d=rng.randf_range(2.,24.)
		var p:Vector3=land.floor_at(center+out*d)
		var size=.15+pow(rng.randf(),3.)*1.18
		var tr=Transform3D(Basis(out,rng.randf()*TAU).scaled(Vector3(size,size*.83,size*1.48)),p)
		mm.set_instance_color(i,Color("393029").lerp(Color("b26430"),rng.randf()))
		mm.set_instance_transform(i,Transform3D(tr.basis,p-Vector3.UP*3.))
		_launch(mm,i,tr,out,d,rng.randf_range(.76,1.4))

func _launch(mm:MultiMesh,i:int,tr:Transform3D,out:Vector3,d:float,power:float,wood:bool=false):
	var v=(out*rng.randf_range(11.,24.)+Vector3.UP*rng.randf_range(12.,25.))*power
	var spin=Vector3.UP.cross(out).rotated(out,rng.randf_range(-.75,.75))
	flights.append({wood=wood,mesh=mm,index=i,frame=tr,time=d/SPEED,velocity=v,axis=spin,rate=rng.randf_range(3.,10.),bounces=0})

func advance(t:float):
	burn.set_shader_parameter("age",t)
	for i in range(brush.size()-1,-1,-1):
		var b=brush[i]
		if t<b[3]:continue
		var tr:Transform3D=b[2]
		# Grounded grass shaders divide by vertical scale.
		tr.origin.y-=12.
		tr.basis=tr.basis.scaled(Vector3(.001,1.,.001))
		b[0].set_instance_transform(b[1],tr)
		brush.remove_at(i)
	for i in range(falls.size()-1,-1,-1):
		var f=falls[i]
		var u:float=(t-f[3])/f[6]
		if u<0.:continue
		var tr:Transform3D=f[2]
		var arc=pow(minf(1.,u),1.55)
		if u>1.:arc-=.063*sin(PI*clampf((u-1.)/.28,0.,1.))
		tr.basis=Basis(f[4],f[5]*arc)*tr.basis
		f[0].set_instance_transform(f[1],tr)
		if u>=1.28:falls.remove_at(i)
	for i in range(flights.size()-1,-1,-1):
		var piece=flights[i]
		if t<=piece.time:continue
		if _move(piece,t):flights.remove_at(i)

func _move(piece,t:float)->bool:
	var tr:Transform3D=piece.frame
	var v:Vector3=piece.velocity
	# Short steps prevent tunneling through ridges during a frame hitch.
	while piece.time<t:
		var dt=minf(.05,t-piece.time)
		piece.time+=dt
		tr.origin+=v*dt+Vector3.DOWN*4.905*dt*dt
		v.y-=9.81*dt
		tr.basis=Basis(piece.axis,piece.rate*dt)*tr.basis
		var clearance=.18*tr.basis.y.length()
		if piece.wood:clearance=.08+.5*absf(tr.basis.y.y)
		var floor_y=land.h(tr.origin.x,tr.origin.z)+clearance
		if tr.origin.y<floor_y and v.y<0.:
			tr.origin.y=floor_y
			var x=tr.origin.x
			var z=tr.origin.z
			var normal=Vector3(land.h(x-.5,z)-land.h(x+.5,z),1.,land.h(x,z-.5)-land.h(x,z+.5)).normalized()
			v=v.slide(normal)*.49-normal*minf(0.,v.dot(normal))*.23
			piece.rate*=.45
			piece.bounces+=1
			if piece.bounces>=2:
				if piece.wood:
					var along=tr.basis.y.slide(normal).normalized()
					if along.length_squared()<.1:along=normal.cross(Vector3.RIGHT).normalized()
					tr.basis=Basis(along.cross(normal),along,normal)*Basis.from_scale(tr.basis.get_scale())
					tr.origin.y=floor_y-clearance+.09
				break
	piece.mesh.set_instance_transform(piece.index,tr)
	piece.frame=tr
	piece.velocity=v
	return piece.bounces>=2

func _make_burn():
	# Reuse the actual tile triangles so the char follows steep slopes.
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode unshaded, depth_draw_never;
#include "res://shaders/terrain_height.gdshaderinc"
uniform vec2 origin;
uniform float age;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
varying vec2 offset;
void vertex(){
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y=height_at(p)+.055;
	offset=p-origin;
}
void fragment(){
	float d=length(offset);
	float grain=texture(ash,offset*.13).r;
	float cloud=texture(ash,offset*.019).r;
	float spoke=texture(ash,offset/max(d,1.)*1.6).r;
	float r=d+(cloud-.5)*21.+(spoke-.5)*13.+grain*3.;
	float heat=exp(-max(age-d/79.,0.)*1.2);
	ALBEDO=vec3(.022,.016,.014)*(.35+grain*1.45);
	EMISSION=vec3(1.,.17,.013)*heat*smoothstep(.54,.88,grain)*cloud;
	ALPHA=(1.-smoothstep(27.,61.,r))*.93*smoothstep(0.,6.,age*79.-d);
}
"""
	burn.shader=shader
	burn.set_shader_parameter("origin",Vector2(center.x,center.z))
	burn.set_shader_parameter("relief",land.relief)
	burn.set_shader_parameter("cell_size",land.CELL)
	burn.set_shader_parameter("ash",preload("res://textures/terrain/turbulence.png"))
