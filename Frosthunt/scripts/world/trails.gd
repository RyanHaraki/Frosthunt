extends MultiMeshInstance3D
# Each event stores x, z, yaw, width, type, variation, time and owner token.
# Only the host chooses the location and amount. The clients draw the same trail.
const LIFE=210.
const LIMIT=12288
const STRIDE=8
# Each life gets a distinct token, including after a pack slot is reused.
# Late joiners receive the current tokens alongside the initial survey.
var owners=PackedInt32Array()
func active(mark):
	var token=int(mark[7])
	return token>=0 and not owners.is_empty() and owners[token%owners.size()]==token

func retire(index):
	owners[index]+=owners.size()
	sign_reader.forget_retired()
	scanner.forget_retired()
	next_update=0.

var history=[]
var scanner

# Static pre-hunt impressions use -INF for age and never enter the live
# history queue. Index by tile so ordinary refreshes skip distant tracks.
var survey_marks={}
func load_survey(data):
	for i in range(0,data.size(),STRIDE):
		var e=data.slice(i,i+STRIDE)
		# The survey sends each rib site followed by its prints in travel order.
		if e[4]==2. and i+2*STRIDE<=data.size() and data[i+STRIDE+4]==0.:
			sign_reader.starts[land.ground(e[0],e[1])]=data.slice(i+STRIDE,i+2*STRIDE)
		var tile=land.tile(Vector3(e[0],0.,e[1]))
		if not survey_marks.has(tile):survey_marks[tile]=[]
		survey_marks[tile].append(e)

var first=0
var pending=PackedFloat32Array()
var rng=RandomNumberGenerator.new()
var land
var sign_reader=preload("res://scripts/world/sign.gd").new()
var next_update=0.
var last=Vector3.INF
func setup(valley):
	land=valley
	sign_reader.trails=self
	sign_reader.setup(land)
	rng.randomize()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/traces.gdshader")
	mat.set_shader_parameter("relief",land.relief)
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
func put(p,yaw,size,kind,variant,now,token=-1):
	if land.h(p.x,p.z)<20.02:return
	var event=PackedFloat32Array([p.x,p.z,yaw,size,kind,variant,now,token])
	history.append(event)
	pending.append_array(event)
func foot(d,now):
	d.kind.record_feet(self,d,now)

func biped_step(d,now):
	var step=int(d.phase/PI)
	if step==d.print_step:return
	d.print_step=step
	if d.speed<.34 or d.lunge>0:return
	if d.p.distance_squared_to(d.last_print)<d.print_gap*d.print_gap:return
	d.last_print=d.p
	var side=step%2
	var p=d.p+Vector3(.206 if side else -.206,0.,-.36).rotated(Vector3.UP,d.a)
	var surface=sign_reader.soil(land,p)
	var gait=2 if d.speed>=6. else (1 if d.hunt.mode=="stalk" else 0)
	d.print_gap=rng.randf_range(2.5,4.4)*[1.,.78,1.52][gait]*[1.,.85,1.5,.87][surface]
	if surface==2 and rng.randf()<.34:return
	impression(d,p,d.a+(.055 if side else -.055),side,surface,gait,d.kind.print_width(d.id),now)

func impression(d,p,yaw,foot_flags,surface,gait,size,now):
	var flags=d.kind.print_flags|foot_flags|(gait<<1)|(int(d.get("bleeding",false))<<3)|(surface<<4)
	put(p,yaw,size,0.,float(flags),now,owners[d.id])

func disturb(d,now):
	if d.hp<=0 or d.speed<.34 or d.lunge>0 or d.p.y<20.02:return
	if d.p.distance_squared_to(d.get("last_bend",Vector3.INF))<1.44:return
	d.last_bend=d.p
	if not land.hidden(d.p):return
	var force=1. if d.speed>6. else (.36 if d.hunt.mode=="stalk" else .63)
	put(d.p,d.a,rng.randf_range(.69,1.13),3.,force,now)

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
# Both queries fit inside the 125 m tile and its eight neighbours.
func marks_in_area(pos,now,reach):
	var nearby=[]
	for i in range(history.size()-1,first-1,-1):
		var e=history[i]
		if absf(e[0]-pos.x)>reach or absf(e[1]-pos.z)>reach:continue
		if e[4]==3. and now-e[6]>46.:continue
		nearby.append(e)
	var tile=land.tile(pos)
	for x in range(tile.x-1,tile.x+2):
		for z in range(tile.y-1,tile.y+2):
			for e in survey_marks.get(Vector2i(x,z),[]):
				if absf(e[0]-pos.x)<=reach and absf(e[1]-pos.z)<=reach:nearby.append(e)
	return nearby

func refresh(pos,now):
	if now<next_update and pos.distance_squared_to(last)<4.:return
	next_update=now+.125
	last=pos
	while first<history.size() and (now-history[first][6]>LIFE or history.size()-first>LIMIT):first+=1
	if first>1024:
		history=history.slice(first)
		first=0
	var count=0
	var nearby=marks_in_area(pos,now,46.)
	sign_reader.rebuild(land,pos,nearby,now)
	# Add distant prints from the scan without duplicating local decals.
	if scanner!=null and not scanner.visible_hits.is_empty():
		for e in scanner.visible_hits:
			if is_finite(e[6]) and now-e[6]>=LIFE:continue
			if absf(e[0]-pos.x)>46. or absf(e[1]-pos.z)>46.:nearby.append(e)
	if nearby.size()>multimesh.instance_count:multimesh.instance_count=nearest_po2(nearby.size())
	for e in nearby:
		var p=land.ground(e[0],e[1])
		var age=now-e[6] if is_finite(e[6]) else 115.
		var basis=Basis(Vector3.UP,e[2]).scaled(Vector3(e[3],1.,e[3]))
		multimesh.set_instance_transform(count,Transform3D(basis,p))
		var variant=e[5]/255. if e[4]==0. else e[5]
		var fade=1.-smoothstep(8.,46.,age) if e[4]==3. else 1.-smoothstep(LIFE*.8,LIFE,age)
		# Dead tracks keep their ordinary decal, but only live tracks react to LiDAR.
		var kind=-1. if e[4]==0. and active(e) else e[4]
		multimesh.set_instance_custom_data(count,Color(kind,variant,1.-smoothstep(14.,LIFE,age),fade))
		count+=1
	multimesh.visible_instance_count=count
