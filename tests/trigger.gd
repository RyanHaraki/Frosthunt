var fired_test=false
func _process(_dt):
	if not playing or fired_test:return
	fired_test=true
	var errors=[]
	var u=players[1]
	if stock()!=[5,5,2,10,30,100]:
		print("Incorrect loadout ",stock())
		get_tree().quit(1)
		return
	draw_gear(1,4)
	u.cd=0.
	fire(1,Vector3.FORWARD,false)
	fire(1,Vector3.FORWARD,false)
	if projectiles.size()!=1 or u.ammo!=29:errors.append("first round")
	for i in 24:
		u.cd-=1./60.
		update_actions(1,u,1./60.)
	if u.ammo!=27 or projectiles.size()!=3 or reports.size()!=3:errors.append("burst count")
	if projectiles.back().v.y<=projectiles.front().v.y:errors.append("climb")
	u.ammo=2
	u.cd=0.
	fire(1,Vector3.FORWARD,false)
	u.cd=0.
	update_actions(1,u,.1)
	if u.ammo!=0 or projectiles.size()!=5:errors.append("short burst")
	u.ammo=30
	u.cd=0.
	fire(1,Vector3.FORWARD,false)
	draw_gear(1,5)
	u.cd=0.
	update_actions(1,u,.2)
	if projectiles.size()!=6:errors.append("burst on switch")
	var state=action_for(u,5)
	set_charge(1,5,true)
	elapsed+=.06
	fire(1,Vector3.FORWARD,false)
	if u.ammo!=95 or projectiles.back().charged:errors.append("tap")
	u.cd=0.
	for i in 2:
		set_charge(1,5,true)
		elapsed+=1.41
		update_actions(1,u,1.41)
		fire(1,Vector3.FORWARD,false)
		u.cd=0.
		if not projectiles.back().charged or projectiles.back().v.length()!=55.:errors.append("charged projectile")
	if not u.has("charge_noise") or u.ammo!=45 or state.vent<=0.:errors.append("heat/noise")
	fire(1,Vector3.FORWARD,false)
	if u.ammo!=45:errors.append("vent lock")
	draw_gear(1,3)
	update_actions(1,u,3.)
	draw_gear(1,5)
	if state.vent>0. or state.heat>0. or u.ammo!=45:errors.append("stow")
	u.cd=0.
	set_charge(1,5,true)
	set_charge(1,5,false)
	if state.started>=0.:errors.append("cancel")
	fire(1,Vector3.FORWARD,true)
	if u.reload<=0.:errors.append("cell swap")
	server(u.reload+.01)
	if u.ammo!=100:errors.append("refill")
	print("trigger errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
