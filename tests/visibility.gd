# A controlled, level sight line above the terrain. Place foliage across
# a bin boundary to catch double counting and test both ray directions.
var checked=false
func hunter_test():
	var d=beast(0)
	d.p=Vector3(0,190,15)
	d.a=0.
	return d

func clump(z,top):
	var b=Vector2(0,z)
	valley.canopy[b]=top-valley.h(0,z)
	for i in range(-1,2):
		var key=Vector2i(0,i)
		if not valley.cover_bins.has(key):valley.cover_bins[key]=[]
		if not b in valley.cover_bins[key]:valley.cover_bins[key].append(b)

func notice(low,noise):
	var d=hunter_test()
	var u=players[1]
	u.low=low
	u.noise=noise
	for i in 60:
		tick+=6
		sense(d)
		if d.hunt.quarry:return i+1
	return -1

func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var u=players[1]
	u.p=Vector3(0,190,-5)
	var a=hunter_eye(u.p,false)
	var b=sight_eye(hunter_test())
	var open=notice(false,0.)
	clump(8.,192.)
	var thin=valley.foliage_visibility(a,b)
	var tips=notice(false,0.)
	if thin<=0. or thin>=1. or tips<=open:errors.append("tips")
	if valley.foliage_visibility(hunter_eye(u.p,true),b)>=thin:errors.append("crouch depth")
	clump(8.,193.)
	var deep=valley.foliage_visibility(a,b)
	if not is_equal_approx(deep,1.-2.*valley.COVER_RADIUS*.22):errors.append(["chord",deep])
	if not is_equal_approx(deep,valley.foliage_visibility(b,a)):errors.append("direction")
	var edge=valley.foliage_visibility(a+Vector3.RIGHT*1.38,b+Vector3.RIGHT*1.38)
	if edge<=deep or edge>=1.:errors.append("edge")
	var stand=notice(false,0.)
	var crouch=notice(true,0.)
	var walk=notice(false,18.)
	var sprint=notice(false,30.)
	if stand<=tips or crouch<=stand or walk>=stand or sprint>=walk or sprint<=1:errors.append("rates")
	var d=hunter_test()
	sense(d)
	if not d.hunt.sound_only or d.hunt.quarry:errors.append("sprint through partial cover")
	clump(3.,193.)
	if not valley.screened(a,b) or notice(false,30.)!=-1:errors.append("dense")
	d=hunter_test()
	sense(d)
	if not d.hunt.sound_only:errors.append("hearing")
	clump(12.,193.)
	var near=d.p+Vector3.FORWARD*4.
	if senses_at(d,near,false,0.,false,false)[5]!=1.:errors.append("close")
	print("recognition ticks (open/tips/deep/crouch/walk/sprint) ",[open,tips,stand,crouch,walk,sprint]," errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
