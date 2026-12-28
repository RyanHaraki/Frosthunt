extends Node3D
# Sparse, host-owned populations. Cell IDs persist when hunters leave a site.
enum {SKIMMER, FROG, FISH, RUNNER, GLIDER}
const STEP=34
const UP=Vector3.UP
var animals={}
var lost={}
var meshes=[]
var land

func setup(world):
	land=world
	var g=world.district
	for k in 5:
		g.st=SurfaceTool.new()
		g.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		g.st.set_material(g.material)
		var tint=["199e96","88a142","80ae98","bd7737","785442"][k]
		var length_=[.26,.22,.53,.52,.45][k]
		var rise=[.04,.13,.17,.23,.15][k]
		g.shape(g.ball,Vector3.ZERO,Vector3(rise,rise,length_),tint)
		var head=Vector3(0,rise*.53,-length_*.42)
		if k>=RUNNER:
			head+=Vector3(0,.14,-.12)
			g.beam(Vector3.ZERO,head,.052,tint)
			g.beam(head,head+Vector3(0,-.03,-.22),.035,"dcad53")
		g.shape(g.ball,head,Vector3.ONE*rise*.79,tint)
		for side in [-1,1]:
			g.shape(g.ball,head+Vector3(side*.31,.14,-.18)*rise,Vector3.ONE*.22*rise,"201b15")
			if k==GLIDER or k==SKIMMER:
				g.shape(g.ball,Vector3(side*.55,.13,.08)*length_,Vector3(1.5,.065,.44)*length_,"c1c3ab" if k==SKIMMER else "a47556",Basis(Vector3.BACK,side*.25))
			elif k==FISH:
				g.beam(Vector3(0,0,.18),Vector3(0,side*.1,.36),.035,"567473")
			else:
				var knee=Vector3(side*.55,-.22,.14)*rise
				g.beam(Vector3.ZERO,knee,.042,tint)
				g.beam(knee,knee-UP*rise*.75,.022,"654424")
		if k==RUNNER:g.beam(Vector3.ZERO,Vector3(0,.09,.78),.044,"854723")
		meshes.append(g.st.commit())
	g.st=null

func spawn(id,k,p):
	var m=MeshInstance3D.new()
	m.mesh=meshes[k]
	m.position=p
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	animals[id]={node=m,k=k,home=p,target=p,startle=0.,dir=Vector3.ZERO}

func refresh(players):
	var keep={}
	for u in players.values():
		var cell=Vector2i(floori(u.p.x/STEP),floori(u.p.z/STEP))
		for x in range(cell.x-2,cell.x+3):
			for z in range(cell.y-2,cell.y+3):
				var id=(x+32)*64+z+32
				if lost.has(id) or hash(id)%5==0:continue
				keep[id]=true
				if animals.has(id):continue
				var p=land.ground(x*STEP+5+hash(id*23)%24,z*STEP+5+hash(id*17)%24)
				if absf(p.x)>799 or absf(p.z)>799:continue
				var k=RUNNER if id%3 else GLIDER
				if p.y<19.7:k=FISH if id%2 else SKIMMER
				elif p.y<23.:k=FROG if id%2 else SKIMMER
				spawn(id,k,p)
	prune(keep)

func prune(keep):
	for id in animals.keys():
		if not keep.has(id):
			animals[id].node.queue_free()
			animals.erase(id)

func scare(p,r):
	for a in animals.values():
		var away=a.node.position-p
		away.y=0
		if away.length_squared()<r*r and a.startle<.2:
			a.dir=away.normalized()
			a.startle=1.6

func advance(dt,t,players):
	for u in players.values():scare(u.p,6.)
	for id in animals:
		var a=animals[id]
		var phase=t*.65+id
		a.startle=maxf(a.startle-dt,0.)
		var m=a.node
		var goal=a.home+Vector3(sin(phase),0,cos(phase*.72))*3.
		var dir=goal-m.position
		dir.y=0
		if a.startle>0.:dir=a.dir*5.
		var v=m.position+dir.limit_length(5. if a.startle>0 else 1.75)*dt
		var h=land.h(v.x,v.z)
		if a.k==FISH and h>19.72 or a.k==RUNNER and h<20.:
			v=m.position
			h=land.h(v.x,v.z)
		v.y=maxf(h,20.)
		match a.k:
			FISH:v.y=19.82
			SKIMMER:v.y+=1.1+.36*sin(phase*7.)
			GLIDER:v.y+=6.+sin(phase*3.)+2.*sin(a.startle*1.96)
			FROG:v.y+=.11+.26*maxf(0.,sin(phase*10.))
			RUNNER:v.y+=.23+.07*absf(sin(phase*19.))
		m.position=v
		m.rotation.y=atan2(-dir.x,-dir.z)

func snapshot(p):
	var data=PackedFloat32Array()
	for id in animals:
		var a=animals[id]
		var v=a.node.position
		if p.distance_squared_to(v)<90.*90.:
			data.append_array(PackedFloat32Array([id,a.k,v.x,v.y,v.z,a.node.rotation.y]))
	return data

func receive(data):
	var keep={}
	for i in range(0,data.size(),6):
		var id=int(data[i])
		keep[id]=true
		var p=Vector3(data[i+2],data[i+3],data[i+4])
		if not animals.has(id):spawn(id,int(data[i+1]),p)
		animals[id].target=p
		animals[id].node.rotation.y=data[i+5]
	prune(keep)

func interpolate(dt):
	for a in animals.values():
		a.node.position=a.node.position.lerp(a.target,minf(1.,dt*14.))

func trace(p,dir,limit):
	var result=null
	for id in animals:
		var a=animals[id]
		var v=a.node.position-p
		var d=v.dot(dir)
		if d<0 or d>limit:continue
		var r=.12 if a.k<=FROG else .21
		if (v-dir*d).length_squared()>r*r:continue
		result=[id,d]
		limit=d
	return result

func strike(id):
	lost[id]=true
	animals[id].node.queue_free()
	animals.erase(id)
