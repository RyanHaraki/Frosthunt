
var checked_routes=false
func _process(_dt):
	if checked_routes:return
	checked_routes=true
	var errors=[]
	var u=players[1]
	for pair in [[Vector3(42,24,89),Vector3(42,30,80)],[Vector3(42,24,80),Vector3(42,30,80)],[Vector3(-570,60,-55),Vector3(-570,63.42,-52)]]:
		for reverse in [false,true]:
			var d=beast(0)
			d.p=pair[1 if reverse else 0]
			u.p=pair[0 if reverse else 1]
			u.hp=100
			d.a=PI
			raptors.behavior.alert(d,1,4.5,false)
			d.hunt.mode="rush"
			d.hunt.quarry=true
			d.fresh=.17
			# Allow nine seconds to catch the hunter, then the full pin clock.
			for frame in 540+int(MAUL_TIME*60):
				if frame>=540 and not d.has("maul"):break
				tick+=1
				elapsed+=1./60.
				var before=d.p
				raptors.behavior.move_raptor(d,1./60.)
				if absf(d.p.y-before.y)>.29:errors.append(["drop",before,d.p]);break
				if u.hp<=0:break
			print("chase ",pair[0]," ",reverse," ",d.p," ",d.goal," ",d.hunt.mode," ",d.get("route",{}).get("index",-1))
			if u.hp>0 or absf(d.p.y-u.p.y)>.6:errors.append(["chase",d.p,u.p])
	u.hp=100
	for pair in [[Vector3(42,24,93.5),Vector3(42,25,93.5)],[Vector3(-570,63.42,-47),Vector3(-570,63.42,-49)],[Vector3(-568,63.42,-47),Vector3(-568,63.42,-49)]]:
		u.p=pair[1]
		if bite_clear(pair[0],u):errors.append(["through cover",pair])
	for x in [-24,-16,2,15]:
		var p=valley.walk(Vector3(x,0,518.2))
		var jump={}
		start_jump(jump)
		for i in 20:
			jump_tick(jump,p,1./60.)
			p=valley.hunter_move(p,p+Vector3.FORWARD*.075,jump)
		print("pier ",p)
		if p.z>517 or absf(p.y-20.65)>.03:errors.append(["pier",p])
	print("structure errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
