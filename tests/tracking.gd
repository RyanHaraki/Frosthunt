var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	var errors=[]
	var d=beast(1)
	d.p=valley.ground(0,15)
	d.a=-PI/2.
	d.phase=PI
	d.speed=12.
	d.bleeding=true
	trails.pending.clear()
	trails.foot(d,elapsed)
	var e=trails.history[-1]
	d.bleeding=false
	d.speed=1.
	d.a=0.
	var label=tracking.describe(e,elapsed)
	if label[0]!="Fresh" or label[1]!="Running" or not label[4]:errors.append("historical data")
	if not tracking.heading(e[2]).ends_with(" E"):errors.append("compass")
	if tracking.describe(e,elapsed+120.)[0]!="Old":errors.append("age")
	var peer=preload("res://scripts/world/trails.gd").new()
	peer.batch(trails.pending,elapsed,70.)
	if tracking.describe(peer.history[-1],70.)!=label:errors.append("join")
	peer.free()
	var p=valley.ground(0,15)
	trails.put(p,0.,.85,3.,1.,elapsed)
	trails.refresh(p,elapsed)
	if tracking.imprint.get_pixel(64,64).b<.8:errors.append("grass")
	trails.refresh(p,elapsed+48.)
	if tracking.imprint.get_pixel(64,64).b>.01:errors.append("recovery")
	trails.refresh(p,elapsed+211.)
	# Permanent survey prints may overlap the test site after a new roll.
	if tracking.local_marks.any(func(mark):return is_finite(mark[6])):errors.append("expiry")
	var water=0
	for r in pack:
		var plan=raptors.territories.build(r)
		if not raptors.territories.feeding[r.id].is_finite():errors.append("no feeding site")
		if plan.sites[1].distance_to(plan.sites[2])<10.:errors.append("no separation")
		if plan.sites[4].is_finite():
			water+=1
			if absf(plan.sites[4].y-20.)>2.:errors.append("bank")
	if water==0:errors.append("no water")
	print("territories ",pack.size()," water ",water," issues ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
