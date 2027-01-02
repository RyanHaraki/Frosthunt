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
func roll_dens(valley,count=valley.population):
	var dens=PackedVector2Array()
	var edge=valley.extent*.90
	var separation=minf(300.,edge*.29)
	while dens.size()<count:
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
			if dens.size()<count and dens.size()<=valley.paired:dens.append(a)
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

# Each bone follows a continuous strip of the atlas. W is the radius at
# each cross section. Use one mesh and one material for the entire carcass.
func bone(st,path,strip=0,guide=Vector3.BACK,aspect=1.,sides=5):
	var previous=[]
	for k in path.size():
		var a=path[maxi(0,k-1)]
		var b=path[mini(k+1,path.size()-1)]
		var axis=Vector3(b.x-a.x,b.y-a.y,b.z-a.z).normalized()
		var cross=axis.cross(guide).normalized()
		var along=cross.cross(axis)
		var p=path[k]
		var center=Vector3(p.x,p.y,p.z)
		var ring=[]
		for j in sides+1:
			var angle=TAU*(j%sides)/sides-(PI*.5 if strip==2 else 0.)
			ring.append([center+(along*cos(angle)*aspect+cross*sin(angle))*p.w,
				Vector2((strip+.04+.92*j/sides)*.25,.02+.96*k/(path.size()-1))])
		for j in sides:
			if k>0:
				for v in [previous[j],ring[j],ring[j+1],previous[j],ring[j+1],previous[j+1]]:
					st.set_uv(v[1])
					st.add_vertex(v[0])
			if k==0 or k==path.size()-1:
				st.set_uv(Vector2((strip+.5)*.25,.02))
				st.add_vertex(center)
				for v in ([ring[j],ring[j+1]] if k==0 else [ring[j+1],ring[j]]):
					st.set_uv(v[1])
					st.add_vertex(v[0])
		previous=ring

func ribs(fresh=false):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://textures/terrain/remains.png")
	mat.roughness=1.
	st.set_material(mat)
	bone(st,[Vector4(-.93,.05,0,.055),Vector4(-.5,.075,0,.082),Vector4(.3,.07,0,.07),Vector4(.79,.075,.03,.056)],1)
	for j in 9:
		var x=.49-.126*j
		var size=.16+.13*sin(.39*j+.28)
		for side in [-1,1]:
			var arc=[]
			var broken=(j+side)%5==0
			for k in (4 if broken else 6):
				var angle=k*(.54+.02*sin(j))+side*.045
				arc.append(Vector4(x-(.012+j*.002)*k,.086+size*(1.-cos(angle))*.83,
					side*size*sin(angle),.034-.0045*k))
			bone(st,arc,(j+side+3)%2,Vector3.RIGHT,1.25)
	# Vertebral processes, pelvis, and two disarticulated long bones.
	for j in 12:
		var x=-.74+.121*j
		bone(st,[Vector4(x,.065,0,.05),Vector4(x-.02,.125,0,.042),Vector4(x-.045,.176+.022*sin(j),0,.018)],j%2,Vector3.BACK,.75,4)
	for s in [-1,1]:
		bone(st,[Vector4(-.73,.065,0,.052),Vector4(-.84,.074,s*.11,.083),
			Vector4(-1.03,.112,s*.2,.048)],1,Vector3.UP,1.3)
		var root=.1*s
		bone(st,[Vector4(root,.041,-s*.43,.068),Vector4(root+.11*s,.047,-s*.45,.037),
			Vector4(root+.43*s,.048,-s*.5,.03),Vector4(root+.68*s,.054,-s*.59,.059),
			Vector4(root+.73*s,.049,-s*.61,.039)],1)
	# The cheek arches frame open eye sockets above a broken lower jaw.
	bone(st,[Vector4(.69,.083,.03,.067),Vector4(.79,.14,.03,.131),
		Vector4(.9,.188,.04,.086),Vector4(1.03,.129,.065,.074),Vector4(1.24,.075,.12,.045)],2,Vector3.BACK,1.15,7)
	for s in [-1,1]:
		bone(st,[Vector4(.76,.12,.03+s*.084,.056),Vector4(.88,.084,.04+s*.144,.035),
			Vector4(1.02,.116,.065+s*.069,.034)],0)
		bone(st,[Vector4(.825,.081,.03+s*.118,.043),Vector4(.945,.037,.04+s*.1,.032),
			Vector4(1.12,.024,.09+s*.071,.021),Vector4(1.24,.027,.12+s*.032,.026)])
	if fresh:
		for j in 4:
			var x=-.66+.397*j
			var z=.078*sin(j*4.)
			bone(st,[Vector4(x-.21,.02,z,.044),Vector4(x-.09,.051,z+.025,.126),
				Vector4(x+.075,.046,z-.03,.1),Vector4(x+.184,.012,z,.028)],3,Vector3.BACK,1.47,6)
	st.generate_normals()
	st.index()
	return st.commit()

func build(d):
	var food=feeding[d.id-d.kind.first]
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
	var skeleton=ribs(true)
	for i in points.size():
		var p=points[i]
		var remains=MeshInstance3D.new()
		remains.mesh=skeleton
		remains.visibility_range_end=68.
		var g=land.gradient(p)
		var normal=Vector3(-g.x,1.,-g.y).normalized()
		remains.transform=Transform3D(Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,i*2.4),p)
		land.add_child(remains)
