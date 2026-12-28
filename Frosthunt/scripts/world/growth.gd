extends RefCounted
# Three grammar productions give the scaffold: a tapering leader with
# alternating laterals, a low vase fork, and a spreading double leader.
const UP=Vector3.UP
var random=RandomNumberGenerator.new()
var points=[]
var parent=[]
var load_size=[]
var hits=[]
var trunk
var leaves
var flowers
var blossom_color
var form
func node(p,prev):
	points.append(p)
	parent.append(prev)
	load_size.append(1.)
	hits.append(0)
	if prev>=0:hits[prev]+=1
	return points.size()-1
func scaffold():
	var base=node(Vector3(0,-.5,0),-1)
	for i in 3:
		base=node(points[base]+Vector3(random.randf_range(-.11,.11),.98,random.randf_range(-.11,.11)),base)
	var phase=random.randf()*TAU
	for j in [5,4,3][form]:
		var stem=base
		var axis=Vector3.RIGHT.rotated(UP,phase+2.4*j)
		var slope=[.48,1.15,.87][form]
		if form==0 and j==0:slope=.04
		for k in 3:
			stem=node(points[stem]+(axis*slope+UP).normalized()*.75,stem)
			if k==1:
				node(points[stem]+axis.rotated(UP,.96)*.63+UP*.24,stem)
		if form==0:base=node(points[base]+UP*.56,base)
func colonize():
	var targets=[]
	var distances=[]
	var owners=[]
	var radii=[Vector3(3.4,3.2,3.1),Vector3(4.4,2.4,3.9),Vector3(4.9,2.05,3.7)][form]
	for i in 87:
		var q=Vector3(random.randf_range(-1.,1.),random.randf_range(-1.,1.),random.randf_range(-1.,1.))
		if q.length_squared()>1.:continue
		targets.append(q*radii+Vector3(0,[7.15,5.65,5.4][form],0))
		distances.append(1000.)
		owners.append(-1)
	# Each attractor votes for its nearest growing branch until absorbed.
	var first=3
	for step in 22:
		var votes={}
		for j in targets.size():
			if distances[j]<.79:continue
			for i in range(first,points.size()):
				var ds=targets[j].distance_squared_to(points[i])
				if ds<distances[j]:
					distances[j]=ds
					owners[j]=i
			if distances[j]<.79 or distances[j]>11.:continue
			var owner=owners[j]
			votes[owner]=votes.get(owner,Vector3.ZERO)+points[owner].direction_to(targets[j])
		first=points.size()
		for i in votes:
			var onward=points[parent[i]].direction_to(points[i])
			var dir=(votes[i].normalized()+onward*.32+UP*.095).normalized()
			node(points[i]+dir*.63,i)
		if points.size()==first:break
	for i in range(points.size()-1,0,-1):
		load_size[parent[i]]+=load_size[i]
# Continue the thickest limb through each fork. Share its end ring with
# the next segment, including normals and UVs, so indexing welds the bend.
func grow_wood():
	var leader=[]
	var rings=[]
	leader.resize(points.size())
	leader.fill(-1)
	rings.resize(points.size())
	for i in range(1,points.size()):
		var prev=parent[i]
		if leader[prev]<0 or load_size[i]>load_size[leader[prev]]:
			leader[prev]=i
	for i in range(1,points.size()):
		var prev=parent[i]
		var axis=points[prev].direction_to(points[i])
		var radius=.31*sqrt(load_size[i]/load_size[0])
		var lower=rings[prev]
		if prev==0 or leader[prev]!=i:
			var side=axis.cross(Vector3.RIGHT if abs(axis.x)<.88 else Vector3.FORWARD).normalized()
			lower=[points[prev],axis,side,radius*(1.37 if prev==0 else 1.08),7 if radius>.1 else 4,0.]
		var tangent=axis
		if leader[i]>=0:
			tangent=(axis+points[i].direction_to(points[leader[i]])).normalized()
		var normal=(Quaternion(lower[1],tangent)*lower[2]).normalized()
		var upper=[points[i],tangent,normal,radius,lower[4],lower[5]+points[prev].distance_to(points[i])*.37]
		rings[i]=upper
		for j in lower[4]:
			for off in [0,1,2,2,1,3]:
				var ring=lower if off<2 else upper
				var f=(j+float(off%2))/ring[4]
				var n=ring[2].rotated(ring[1],f*TAU if f<1. else 0.)
				trunk.set_color(Color("8b6949") if ring[0].y<.25 else Color("c5a483"))
				trunk.set_normal(n)
				trunk.set_uv(Vector2(f,ring[5]))
				trunk.add_vertex(ring[0]+n*ring[3])
func floret(p,n,size,col):
	var ray=n.cross(Vector3.FORWARD if abs(n.z)<.9 else Vector3.RIGHT).normalized()
	for i in 5:
		var q=ray.rotated(n,i*TAU/5.)
		var side=q.cross(n)*size*.49
		var rim=p+q*size+n*size*.44
		for x in [p,rim+side,rim-side]:
			flowers.set_normal((n+UP*.68).normalized())
			flowers.set_color(Color("f8bb48") if x==p else col)
			flowers.add_vertex(x)
func make(g,kind):
	form=kind
	random.seed=4819+form*19
	trunk=g.surface(g.bark(false))
	leaves=g.surface(g.branch(preload("res://textures/foliage/sprig.png")))
	flowers=g.surface(g.petals())
	blossom_color=[Color("ffe3aa"),Color("f1938c"),Color("fff4d7")][form]
	scaffold()
	colonize()
	grow_wood()
	for i in range(1,points.size()):
		var prev=parent[i]
		var a=points[prev]
		var b=points[i]
		if hits[i]>0:continue
		var axis=a.direction_to(b)
		# Tip -> paired leaf fans and a raceme of open blossoms.
		for j in 3:
			var yaw=j*2.4+float(i)
			var dir=Vector3.RIGHT.rotated(UP,yaw)
			var rise=random.randf_range(-.61,1.1)
			var length=random.randf_range(1.06,1.95)
			g.blade(leaves,b-axis*.33,dir,length,1.28,.24,rise,2,random.randf_range(.88,1.31))
			if j>=1 or (form==0 and i%3):continue
			var p=b-axis*.33+dir*length*.6+UP*(rise*.6+.24)
			for k in 3:
				var v=dir.rotated(UP,k*2.4)
				floret(p+v*.21+UP*random.randf_range(-.16,.12),(v+UP*.26).normalized(),random.randf_range(.071,.133),blossom_color)
	trunk.index()
	leaves.index()
	flowers.index()
	var mesh=trunk.commit()
	leaves.commit(mesh)
	flowers.commit(mesh)
	return mesh
func herb(g,kind):
	random.seed=721+kind
	flowers=g.surface(g.petals())
	var color=[Color("ffb740"),Color("ff8970"),Color("fff4c9")][kind]
	for j in 11:
		var side=Vector3.RIGHT.rotated(UP,j*2.4)
		var axis=side.cross(UP)
		var base=side*random.randf_range(.04,.46)-UP*.09
		var top=base+UP*random.randf_range(.48,.96)+side*.21
		for p in [base-axis*.012,base+axis*.012,top]:
			flowers.set_normal(UP)
			flowers.set_color(Color("637434"))
			flowers.add_vertex(p)
		for k in [-1,1]:
			var leaf=base.lerp(top,.47+.09*k)
			for p in [leaf-side*.056,leaf+side*.056,leaf+axis*.19*k+UP*.105]:
				flowers.set_normal(UP)
				flowers.set_color(Color("9dad47"))
				flowers.add_vertex(p)
		floret(top,(UP+side*.96).normalized(),random.randf_range(.055,.103),color)
	flowers.index()
	return flowers.commit()
