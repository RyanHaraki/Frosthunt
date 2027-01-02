extends RefCounted

# Pairs of fishing shelves on the two banks of each Blackwater pool.
# x and y are the western and eastern roots. z is the crossing latitude.
const POOLS=[
	[Vector3(-60,-30,-230),Vector3(-53,-24,-215),Vector3(-44,-18,-200)],
	[Vector3(-11,17,-120),Vector3(-8,21,-85),Vector3(-9,18,-70)],
	[Vector3(-2,27,174),Vector3(6,35,190),Vector3(13,42,205)]
]
const UP=Vector3.UP

static func den(land,row,side):
	var x=row.x if side<0 else row.y
	# Pick a clear stretch of mud above the high-water line. Only the
	# host chooses it. The exact anchor travels in the normal survey.
	for i in range(5,12):
		var p=land.ground(x+i*side,row.z)
		if p.y>20.48 and land.walk(p,false,1.2).distance_to(p)<.02 and land.gradient(p).length_squared()<.22:return p
	return Vector3.INF

static func roll(land):
	var choices=PackedVector2Array()
	for pool in POOLS:
		for row in pool:
			for side in [-1.,1.]:
				var p=den(land,row,side)
				if p.is_finite():choices.append(Vector2(p.x,p.z))
	return PackedVector2Array([choices[randi()%choices.size()]])

static func habitat(land,anchor):
	var best=INF
	var rows=[]
	var first=0
	for pool in POOLS:
		for i in pool.size():
			var gap=absf(pool[i].z-anchor.y)
			if gap<best:
				best=gap
				first=i
				rows=pool
	var route=[]
	var deep=[]
	var hides=[]
	for j in rows.size():
		var row=rows[(j+first)%rows.size()]
		var middle=(row.x+row.y)*.5
		# Alternate crossings with walks along the same bank.
		var side=signf(anchor.x-(rows[first].x+rows[first].y)*.5)*(-1. if j%2 else 1.)
		deep.append(land.ground(middle,row.z))
		# A direct crossing can miss the deep channel. Find the closest
		# stretch where the entire sail fits below the waterline.
		var hide=Vector3.INF
		var cost=INF
		for z in range(-15,16):
			for x in range(-10,11):
				var dist=x*x+z*z
				if dist>=cost:continue
				var p=land.ground(middle+x,row.z+z)
				if land.water_level(p)-p.y>=5.2:
					hide=p
					cost=dist
		hides.append(hide)
		for bank in [side,-side]:
			var x=row.x if bank<0 else row.y
			var shore=den(land,row,bank)
			route.append({p=land.ground(x,row.z),face=Vector3.LEFT*bank,shore=shore})
	return {route=route,deep=deep,hides=hides}

static func closest_pool(d):
	var best=d.river.deep[0]
	for p in d.river.deep:
		if p.distance_squared_to(d.p)<best.distance_squared_to(d.p):best=p
	return best

# Fish scraps identify the start of the fresh trail. Use the same wildlife
# model as the fish in the channel. Align each body with the mud below it.
static func feeding_site(land,anchor):
	for i in 2:
		var p=land.ground(anchor.x+.72*i,anchor.y+.82*i)
		var fish=preload("res://models/fauna/Fish.glb").instantiate()
		land.add_child(fish)
		var g=land.gradient(p)
		var ground=Basis(Quaternion(UP,Vector3(-g.x,1.,-g.y).normalized()))
		var turn=ground*Basis(UP,.63+i*2.4)*Basis(Vector3.FORWARD,PI*.5)
		fish.transform=Transform3D(turn.scaled(Vector3.ONE*(1.9-.4*i)),p+UP*.048)
