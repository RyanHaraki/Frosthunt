extends RefCounted
# Six pairs share feeding grounds. Individuals pick separate beds and hunting
# lanes. Only the host plans routes. Bone sites use the same world seed on peers.
const REST=1
const HUNT=2
const FEED=3
const DRINK=4
var feeding=[]
var land

# Re-roll the eighteen feeding grounds each hunt. Keep a few near water.
func roll_dens(valley):
	var dens=PackedVector2Array()
	var edge=valley.extent*.90
	var separation=minf(300.,edge*.29)
	while dens.size()<valley.population:
		for attempt in 2000:
			var a=Vector2(randf_range(-edge,edge),randf_range(-edge,edge))
			var p=valley.ground(a.x,a.y)
			if p.y<21. or not valley.accessible(p) or valley.gradient(p).length_squared()>.08:continue
			if dens.size()<4 and attempt<500 and valley.moisture(a.x,a.y)<.02:continue
			var spaced=true
			for other in dens:
				if a.distance_squared_to(other)<separation*separation:
					spaced=false
					break
			if not spaced or valley.walk(p).distance_to(p)>.03:continue
			dens.append(a)
			if dens.size()<=valley.paired:dens.append(a)
			break
	return dens

func setup(valley,dens):
	land=valley
	feeding.clear()
	var mesh=ribs()
	for i in dens.size():
		if i<land.paired and i%2==1:
			feeding.append(feeding[-1])
			continue
		var anchor=dens[i]
		var site=Vector3.INF
		for j in 1156:
			var c=anchor+Vector2.from_angle(j*2.4+i)*sqrt(j)*8.
			var p=land.ground(c.x,c.y)
			if absf(p.x)>land.extent*.94 or absf(p.z)>land.extent*.94 or p.y<20.65 or not land.accessible(p) or land.gradient(p).length_squared()>.11:continue
			if land.walk(p).distance_to(p)>.03:continue
			site=p
			break
		feeding.append(site)
		if not site.is_finite():continue
		var remains=MeshInstance3D.new()
		remains.mesh=mesh
		remains.visibility_range_end=64.
		var g=land.gradient(site)
		var normal=Vector3(-g.x,1.,-g.y).normalized()
		remains.transform=Transform3D(Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,i*2.4),site)
		land.add_child(remains)

func bone(st,a,b,r):
	var axis=(b-a).normalized()
	var side=axis.cross(Vector3.UP if absf(axis.y)<.97 else Vector3.RIGHT).normalized()
	var tangent=axis.cross(side)
	for j in 6:
		var v=side*cos(j*PI/3.)+tangent*sin(j*PI/3.)
		var w=side*cos((j+1)*PI/3.)+tangent*sin((j+1)*PI/3.)
		for p in [a+v*r,b+v*r,b+w*r*.9,a+v*r,b+w*r*.9,a+w*r]:
			st.add_vertex(p)
func ribs():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("b4a17c")
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1.
	st.set_material(mat)
	bone(st,Vector3(-.95,.04,0),Vector3(.78,.08,0),.065)
	for j in 8:
		var base=Vector3(j*.145-.54,.06,0.)
		var radius=.19+.11*sin(j*.48)
		for side in [-1,1]:
			var a=base
			for k in range(1,4 if (j+side)%4 else 3):
				var b=base+Vector3(k*.036,radius*(1.-cos(.86*k)),side*radius*sin(.86*k))
				bone(st,a,b,.03-.003*k)
				a=b
	bone(st,Vector3(.12,.05,-.42),Vector3(.95,.04,-.68),.042)
	bone(st,Vector3(-.17,.04,.51),Vector3(-.84,.04,.42),.036)
	# Knuckles along the spine, a broken pelvis and a tapered jaw.
	for i in 12:
		var x=-.84+.13*i
		bone(st,Vector3(x,.08,0),Vector3(x-.04,.17,0),.045)
	for side in [-1,1]:
		bone(st,Vector3(-.79,.08,0),Vector3(-.97,.13,.2*side),.072)
		bone(st,Vector3(.74,.1,0),Vector3(.9,.21,.13*side),.086)
		bone(st,Vector3(.9,.21,.13*side),Vector3(1.26,.085,.055*side),.064)
		bone(st,Vector3(.83,.045,.1*side),Vector3(1.27,.04,.055*side),.036)
	st.generate_normals()
	return st.commit()

func build(d):
	var food=feeding[d.id]
	if not food.is_finite():food=d.home
	var bed=food
	var blind=food
	var water=Vector3.INF
	var water_edge=Vector3.INF
	var best_rest=-INF
	var best_hunt=-INF
	# Search outwards for a dry bank with water immediately beyond it.
	for ray in 24:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,ray*TAU/24.+d.id*.21)
		for step in range(1,23):
			var q=land.floor_at(food+dir*step*6.)
			if absf(q.x)>land.extent-4. or absf(q.z)>land.extent-4.:break
			if q.y<=20.:
				for k in range(1,8):
					var bank=land.floor_at(q-dir*k)
					if bank.y<20.08 or bank.y>21.5 or not land.accessible(bank):continue
					if bank.distance_to(food)<water.distance_to(food):
						water=land.walk(bank)
						water_edge=q
					break
				break
			if step>12 or step%3 or not land.accessible(q):continue
			var p=land.walk(q)
			var cover=d.hunt.shelter(land,p)
			var outer=p+dir*9.
			var open=1.-d.hunt.shelter(land,outer)
			var shelter=cover+float(land.hidden(p))*.55-.25*land.gradient(p).length()
			if shelter>best_rest:
				best_rest=shelter
				bed=p
			var score=cover+open*.8+float(land.clear_line(p+Vector3.UP*1.6,land.floor_at(outer)+Vector3.UP*1.6))*.55
			if score>best_hunt and p.distance_to(bed)>14.:
				best_hunt=score
				blind=p
	if bed.distance_to(blind)<12.:
		for ray in 24:
			var alternate=land.walk(food+Vector3.FORWARD.rotated(Vector3.UP,ray*2.4)*32.)
			if alternate.y>20.35 and land.accessible(alternate) and alternate.distance_to(bed)>15.:
				blind=alternate
				break
	var stops=[HUNT,REST,HUNT,FEED]
	if water.is_finite():stops.insert(2,DRINK)
	return {water_edge=water_edge,sites=[food,bed,blind,food,water],stops=stops,index=d.id%stops.size(),pause=0.,next=0.,timeout=0.,visits=0}

func roam(d,dt):
	if not d.has("range_plan"):
		# Distribute initial cover queries over the first 24 physics ticks.
		if not d.has("scout"):d.scout=d.id
		if d.scout>0:
			d.scout-=1
			d.speed=0.
			return true
		d.range_plan=build(d)
	var plan=d.range_plan
	var activity=plan.stops[plan.index]
	var site=plan.sites[activity]
	var distance=d.p.distance_to(site)
	plan.next-=dt
	plan.timeout+=dt
	if plan.pause>0.:
		plan.pause-=dt
		if plan.pause>0. and distance<4.:
			d.activity=activity
			d.speed=0.
			d.goal=site
			if activity in [FEED,DRINK]:
				var face=plan.water_edge if activity==DRINK else site
				d.a=rotate_toward(d.a,atan2(d.p.x-face.x,d.p.z-face.z),dt*1.85)
			return true
		plan.index=(plan.index+1)%plan.stops.size()
		plan.next=0.
		plan.timeout=0.
		site=plan.sites[plan.stops[plan.index]]
		distance=d.p.distance_to(site)
	elif distance<(3.6 if activity in [REST,HUNT] else 2.3):
		plan.visits+=1
		plan.pause=randf_range(4.,10.) if activity in [REST,HUNT] else randf_range(3.,6.)
		d.speed=0.
		d.activity=activity
		return true
	elif plan.timeout>135.:
		# A blocked approach must not pin the animal to one obstacle.
		plan.index=(plan.index+1)%plan.stops.size()
		site=plan.sites[plan.stops[plan.index]]
		distance=d.p.distance_to(site)
		plan.timeout=0.
		plan.next=0.
	if plan.next<=0. or d.p.distance_to(d.goal)<1.8 or d.prey:
		plan.next=randf_range(7.,11.)
		d.goal=waypoint(d,site,distance)
	return false

func waypoint(d,site,distance):
	if distance<5. or (distance<17. and land.clear_line(d.p+Vector3.UP,site+Vector3.UP)):return site
	var best=-INF
	var result=site
	var direct=d.hunt.flat(site-d.p)
	for angle in [0.,.36,-.36,.74,-.74,1.18,-1.18,1.55,-1.55]:
		var offset=direct.rotated(Vector3.UP,angle)*minf(distance,randf_range(10.,22.))
		var p=land.walk(d.p+offset)
		var mid=land.floor_at(d.p+offset*.5)
		if minf(p.y,mid.y)<20. or not land.accessible(p):continue
		if not land.clear_line(d.p+Vector3.UP,p+Vector3.UP):continue
		var score=distance-p.distance_to(site)+10.*d.hunt.shelter(land,p)+6.*d.hunt.shelter(land,mid)-absf(d.p.y-p.y)
		if score>best:
			best=score
			result=p
	return result

# Leftovers at the start of a survey trail are scenery, not hunter kills.
func place_remains(points):
	var skeleton=ribs()
	var scraps=SphereMesh.new()
	scraps.radial_segments=8
	scraps.rings=4
	scraps.material=StandardMaterial3D.new()
	scraps.material.albedo_color=Color("622f24")
	scraps.material.roughness=.87
	for i in points.size():
		var p=points[i]
		var remains=MeshInstance3D.new()
		remains.mesh=skeleton
		remains.visibility_range_end=68.
		var g=land.gradient(p)
		var normal=Vector3(-g.x,1.,-g.y).normalized()
		remains.transform=Transform3D(Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,i*2.4),p)
		land.add_child(remains)
		for j in 4:
			var meat=MeshInstance3D.new()
			meat.mesh=scraps
			meat.visibility_range_end=45.
			meat.scale=Vector3(.48-.068*j,.24-.035*j,.42-.042*j)
			meat.position=Vector3(-.64+j*.41,.055,.12*sin(j*4.+i))
			meat.rotation.y=.43*j
			remains.add_child(meat)
