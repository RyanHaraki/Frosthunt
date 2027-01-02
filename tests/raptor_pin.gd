# Append to hunt.gd and run with --fixed-fps 60 -- solo map=4.
var pin_checked=false
func _process(_dt):
	if not playing or pin_checked:return
	pin_checked=true
	var errors=[]
	var u=players[1].duplicate(true)
	players[2]=u
	var d=pack[0]
	var dt=1./60.
	u.p=valley.ground(0,15)
	u.hp=78.
	d.p=valley.ground(0,12.8)
	d.a=PI
	d.hunt.mode="rush"
	d.hunt.quarry=true
	raptors.behavior.alert(d,2,10.,false)
	d.fresh=1.
	d.reaction=0.
	d.cry=1.
	for i in 60:
		elapsed+=dt
		think(d,dt)
		if i==0 and not d.get("warned",false):errors.append("silent ambush")
		if d.has("maul"):
			if i<21:errors.append("early contact")
			break
	if not d.has("maul"):
		print("missing pounce ",d.p)
		get_tree().quit(1)
		return
	for i in 90:think(d,dt)
	if not is_equal_approx(u.hp,39.) or not is_equal_approx(hunter_state(u),-2.5):errors.append("health clock")
	if not is_equal_approx(d.kind.encode_pose(d),33.5):errors.append("bite clock")
	set_gear(2,1,0)
	queue_travel(2,Vector2.ZERO)
	if u.gear!=0 or u.has("journey"):errors.append("input during attack")
	startled(d,1,Vector3.RIGHT,1,true)
	if d.prey!=2 or not d.has("maul"):errors.append("nonfatal wound released hunter")
	var skull=models[0].get_node("Skull")
	animate(dt)
	var shooter=players[1]
	shooter.p=valley.ground(4,14)
	shooter.gear=1
	shooter.cd=0.
	var brain=skull.to_global(Vector3(0,.093,-.125))
	fire(1,(shooter.p+UP*1.67).direction_to(brain),false)
	ballistics(dt)
	if d.hp>0 or not u.has("recovery"):errors.append("rescue shot")
	for i in 54:server(dt)
	if restrained(u) or not is_equal_approx(u.hp,39.):errors.append("recovery")
	var second=pack[1]
	second.p=valley.ground(0,13.66)
	if not raptors.behavior.pounce(second,2):errors.append("second attack")
	for i in 179:think(second,dt)
	if u.hp<=0.:errors.append("early death")
	think(second,dt)
	if u.hp!=0 or restrained(u) or second.hunt.mode!="escape":errors.append("death or escape")
	print("Raptor pin errors ",errors)
	get_tree().quit(int(not errors.is_empty()))
