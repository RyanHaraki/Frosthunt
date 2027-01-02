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
	sentry.herd.plan=1.
	sentry.herd.flight=4.
	sentry.herd.dir=Vector3.FORWARD
	sentry.speed=9.
	u.p=sentry.p+Vector3.BACK
	sim.advance(self,sentry,1./60.,11.2)
	if u.hp<=0.:errors.append("trample behind")
	u.p=sentry.p+Vector3.FORWARD
	sim.advance(self,sentry,1./60.,11.2)
	if u.hp>0.:errors.append("missed trample")
	print("Herd checks ",errors)
	get_tree().quit(int(not errors.is_empty()))
