# Run in a Frostpine solo hunt. Use live terrain, sound and cover queries.
var herd_checked=false
func _process(_dt):
	if not playing or herd_checked:return
	herd_checked=true
	var errors=[]
	seed(72165)
	select_animals(0,2)
	var grazer=slots[0]
	var sim=grazer.herd
	var rng=RandomNumberGenerator.new()
	rng.seed=951
	for kind in sim.CALLS.size():
		var bank=sim.CALLS[kind]
		var last=-1
		if bank.size()<3:errors.append("too few calls")
		for cycle in 8:
			var used={}
			for j in bank.size():
				var take=sim.next_take(rng,-1,kind)
				if last==take or used.has(bank[take]):errors.append("repeated call")
				used[bank[take]]=true
				last=take
	var sites=sim.roll_dens(valley,12)
	var u=players[1]
	var raptor=raptors.Entity.create(12,raptors,Vector3.ZERO,raptors.TACTICS.new())
	pack.resize(13)
	dens=sites
	elapsed=0.
	for i in 12:
		var member=beast(i)
		pack[i]=member
		if not valley.accessible(member.p) or member.p.y<20.:errors.append("bad site")
		if member.p.distance_to(pack[member.herd.group].p)>22.:errors.append("split group")
	pack[12]=raptor
	var sentry=pack[0]
	raptor.p=sentry.p+Vector3.RIGHT*102.
	u.p=sentry.p+Vector3.LEFT*256.
	for d in pack.slice(0,12):sim.think(self,d,1./60.)
	if sentry.activity!=sim.ALERT or pack[1].activity!=sim.GRAZE:errors.append("grazing")
	# A scan prompts a look without starting a stampede.
	u.p=sentry.p+Vector3.BACK*38.
	u.low=true
	u.noise=0.
	u.scan_noise={life=u.life,origin=u.p,until=elapsed+.2,listeners={}}
	sentry.a=0.
	sim.sense(self,sentry)
	if sentry.herd.watch<=0. or pack[1].herd.watch<=0. or sentry.herd.flight>0.:errors.append("look")
	u.erase("scan_noise")
	u.p=sentry.p+Vector3.LEFT*256.
	for i in 198:
		tick+=1
		elapsed+=1./60.
		sim.think(self,sentry,1./60.)
	if sentry.herd.watch>0. or sentry.herd.flight>0.:errors.append("did not calm")
	u.p=sentry.p+Vector3.BACK*52.
	use_caller(1,u.life)
	if pack.slice(0,4).filter(func(d):return d.herd.has("reply")).size()!=1:errors.append("reply count")
	# Repeated loud footfalls behind the sentry confirm a threat.
	u.low=false
	u.p=valley.floor_at(sentry.p+Vector3.BACK*12.)
	u.noise=39.
	for i in 5:sim.sense(self,sentry)
	for i in 4:
		if pack[i].herd.flight<=0.:errors.append("missed alarm")
	if pack[4].herd.flight>0.:errors.append("remote alarm")
	if raptor.hunt.mode!="search" or raptor.goal!=sentry.p or raptor.prey:errors.append("predator clue")
	u.p=sentry.p+Vector3.BACK*256.
	u.noise=0.
	if sentry.herd.has("reply"):errors.append("reply after alarm")
	pack[1].mobility=.42
	pack[1].hp=70.
	sim.alarm(self,pack[1],u.p)
	var start_time=Time.get_ticks_usec()
	for i in 600:
		tick+=1
		elapsed+=1./60.
		for j in 12:think(pack[j],1./60.)
		if i==140 and pack[1].activity!=sim.CALL:errors.append("no distress call")
	print("herd simulation us/tick ",(Time.get_ticks_usec()-start_time)/600.)
	print("Flight distance ",sentry.p.distance_to(sentry.home)," m, injured ",pack[1].p.distance_to(pack[1].home)," m")
	if sentry.p.distance_to(sentry.home)<50.:errors.append("short flight")
	if pack[1].p.distance_to(pack[1].home)>=sentry.p.distance_to(sentry.home):errors.append("wounded animal kept pace")
	# Hunters must be within reach of a running animal and in front.
	sentry.a=0.
	sentry.p=sentry.home
	sentry.avoid=1.
	sentry.navigation.last_goal=sentry.goal
	sentry.herd.flight=4.
	sentry.navigation.direction=Vector3.FORWARD
	sentry.speed=9.
	u.p=sentry.p+Vector3.BACK
	sim.advance(self,sentry,1./60.,11.2)
	if u.hp<=0.:errors.append("trample behind")
	u.p=sentry.p+Vector3.FORWARD
	sim.advance(self,sentry,1./60.,11.2)
	if u.hp>0.:errors.append("missed trample")
	check_social(sim,errors)
	print("Herd checks ",errors)
	get_tree().quit(int(not errors.is_empty()))

func check_social(sim,errors):
	elapsed=0.
	for i in 4:pack[i]=beast(i)
	var calls=[]
	var looked=false
	# Observe a full minute without a hunter or a nearby predator. Count the
	# onset of the visible speaking pose, not every frame of an open mouth.
	for frame in 3600:
		elapsed+=1./60.
		tick+=1
		for i in 4:
			var d=pack[i]
			var previous=d.activity
			think(d,1./60.)
			if previous!=sim.CALL and d.activity==sim.CALL:
				calls.append([i,elapsed])
			if d.herd.has("social") and d.activity==sim.ALERT and absf(d.hunt.head_yaw)>.28:
				looked=true
	print("Contact exchanges ",calls)
	if not looked:errors.append("no social head turn")
	if calls.size()<4 or calls.size()>15:errors.append("contact frequency")
	var replies=0
	for i in range(1,calls.size()):
		var gap=calls[i][1]-calls[i-1][1]
		if gap<2.1:errors.append("overlapping calls")
		if gap<3.2:
			replies+=1
			if calls[i][0]==calls[i-1][0]:errors.append("self reply")
	if replies<2:errors.append("no replies")
	for i in 4:
		pack[i].herd.voice=0.
		pack[i].herd.erase("social")
	# Neither a remote listener nor a dead one may answer.
	var first=pack[0]
	pack[1].hp=0.
	pack[2].p=first.p+Vector3.LEFT*120.
	sim.exchange(self,first)
	if pack[1].herd.has("social") or pack[2].herd.has("social") or not pack[3].herd.has("social"):
		errors.append("wrong listeners")
	sim.hear_caller(self,first,first.p+Vector3.BACK*50.)
	if not first.herd.has("reply") or pack[3].herd.has("social"):errors.append("caller priority")
	sim.alarm(self,first,first.p+Vector3.FORWARD*15.)
	if first.herd.has("reply") or first.herd.has("social"):errors.append("alarm priority")
