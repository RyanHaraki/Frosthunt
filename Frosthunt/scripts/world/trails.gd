extends MultiMeshInstance3D
# Each event stores x, z, yaw, width, type, variation and creation time.
# Only the host chooses the location and amount. The clients draw the same trail.
const LIFE=210.
const LIMIT=12288
const STRIDE=7
var history=[]
var first=0
var pending=PackedFloat32Array()
var rng=RandomNumberGenerator.new()
var land
var next_update=0.
var last=Vector3.INF
func setup(valley):
	land=valley
	rng.randomize()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/traces.gdshader")
	var heights=Image.create_from_data(1025,1025,false,Image.FORMAT_RF,land.heights.to_byte_array())
	mat.set_shader_parameter("relief",ImageTexture.create_from_image(heights))
	var plane=PlaneMesh.new()
	plane.size=Vector2.ONE
	plane.subdivide_width=5
	plane.subdivide_depth=5
	plane.material=mat
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=plane
	multimesh.instance_count=512
	multimesh.visible_instance_count=0
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func put(p,yaw,size,blood,variant,now):
	if land.h(p.x,p.z)<20.02:return
	var event=PackedFloat32Array([p.x,p.z,yaw,size,blood,variant,now])
	history.append(event)
	pending.append_array(event)
func foot(d,now):
	var step=int(d.phase/PI)
	if step==d.print_step:return
	d.print_step=step
	if d.speed<.34 or d.lunge>0:return
	if d.p.distance_squared_to(d.last_print)<d.print_gap*d.print_gap:return
	d.last_print=d.p
	d.print_gap=rng.randf_range(2.4,5.8)
	var side=step%2
	var p=d.p+Vector3(.206 if side else -.206,0.,-.36).rotated(Vector3.UP,d.a)
	put(p,d.a+(.08 if side else -.08),rng.randf_range(.405,.46),0.,float(side),now)
func bleed_mark(d,rate,side,dt,now):
	if rate<=.0001:return
	d.drip+=rate*dt
	d.since_drop+=dt
	var severity=clampf(sqrt(rate/10.),0.,1.)
	if d.drip<.19+.38*severity or d.since_drop<.095:return
	# Use both fluid loss and actual travel, so a stationary animal never
	# draws dozens of overlapping decals. Fast bleeds shorten the gaps.
	if d.p.distance_squared_to(d.last_drop)<d.drop_gap*d.drop_gap:return
	d.last_drop=d.p
	d.drop_gap=lerpf(5.75,2.24,severity)*rng.randf_range(.78,1.38)
	var p=d.p+Vector3(clampf(side,-.45,.45)+rng.randf_range(-.14,.14),0.,rng.randf_range(-.28,.28)).rotated(Vector3.UP,d.a)
	put(p,d.a+rng.randf_range(-.65,.65),(.155+.28*severity)*rng.randf_range(.81,1.16),1.,rng.randf(),now)
	d.drip=0.
	d.since_drop=0.
func batch(data,host_time,now):
	for i in range(0,data.size(),STRIDE):
		var e=data.slice(i,i+STRIDE)
		e[6]+=now-host_time
		history.append(e)
func refresh(pos,now):
	if now<next_update and pos.distance_squared_to(last)<4.:return
	next_update=now+.125
	last=pos
	while first<history.size() and (now-history[first][6]>LIFE or history.size()-first>LIMIT):first+=1
	if first>1024:
		history=history.slice(first)
		first=0
	var count=0
	var nearby=[]
	for i in range(history.size()-1,first-1,-1):
		var e=history[i]
		if absf(e[0]-pos.x)>46. or absf(e[1]-pos.z)>46.:continue
		nearby.append(e)
	if nearby.size()>multimesh.instance_count:multimesh.instance_count=nearest_po2(nearby.size())
	for e in nearby:
		var p=land.ground(e[0],e[1])
		var age=now-e[6]
		var basis=Basis(Vector3.UP,e[2]).scaled(Vector3(e[3],1.,e[3]))
		multimesh.set_instance_transform(count,Transform3D(basis,p))
		multimesh.set_instance_custom_data(count,Color(e[4],e[5],1.-smoothstep(14.,LIFE,age),1.-smoothstep(LIFE*.8,LIFE,age)))
		count+=1
	multimesh.visible_instance_count=count
