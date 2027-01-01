var checked_bamboo=false
func _process(_dt):
	if checked_bamboo or not playing:return
	checked_bamboo=true
	var errors=[]
	var q=Vector2i(0,4)
	valley.brush(q)
	var stands=valley.district.layout(q).bamboo
	if stands.is_empty():errors.append("missing wetland stands")
	for stand in stands:
		var p=stand.origin
		var pt=Vector2(p.x,p.z)
		if not valley.bamboo_sites.has(pt) or not valley.hidden(p) or brush_at(pt,1.4)!=3:
			errors.append(["missing cover",pt])
		var eye=hunter_eye(p,true)
		if valley.enclosing_cover(eye)<.99 or not valley.screened(eye+Vector3.RIGHT*3.,eye-Vector3.RIGHT*3.):
			errors.append(["bamboo sightline",pt])
	if not stands.is_empty():
		var u=players[1]
		u.p=stands[0].origin
		u.low=true
		u.noise=STEP_NOISE[0]
		check_grass(1,u,u.p+Vector3.RIGHT*.1)
		if u.get("grass_stride",0.)<=0. or not u.has("crunch"):errors.append("rustle")
		# Debris must not mute foliage or lose its stronger hearing record.
		u.next_contact=elapsed+.48
		u.grass_time=0.
		u.grass_stride=0.
		record_contact(u,u.p,0,[12.])
		var reach=u.crunch.reach
		check_debris(1,u,u.p+Vector3.RIGHT*.1)
		if u.grass_stride<=0. or u.crunch.reach!=reach:errors.append("brush during debris cooldown")
	# Isolate a single grass clump from terrain, trees and the player's camera.
	var d=beast(0)
	d.p=Vector3(0,190,92)
	d.a=0.
	var target=Vector3(0,190,0)
	if not senses_at(d,target,true,0.,false,false)[0]:errors.append("open ground")
	var patch=Vector2(1.12,0.)
	valley.register_cover(patch,192.-valley.h(patch.x,patch.y))
	if senses_at(d,target,true,0.,false,false)[0]:errors.append("92 m concealed")
	if not senses_at(d,target,false,0.,false,false)[0]:errors.append("standing")
	if valley.spot_limit(Vector3.ZERO,Vector3.RIGHT*92.)!=92.:errors.append("dense fog")
	print("bamboo stands ",stands.size()," errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
