var caller_checked=false
func _process(_dt):
	if caller_checked or not playing:return
	caller_checked=true
	var errors=[]
	caller.rng.seed=73
	var u=players[1]
	var r=pack[0]
	r.p=u.p+Vector3.RIGHT*45.
	r.look=0.
	use_caller(1,u.life+1)
	if u.has("call_ready"):errors.append("stale life")
	use_caller(1,u.life)
	use_caller(1,u.life)
	if r.get("calls_heard",[]).size()!=1:errors.append("cooldown")
	var start=valley.walk(Vector3(-940,0,-385))
	var source=start+Vector3.RIGHT*94.
	var replied=0
	var walked=0
	var ran=0
	for i in 40:
		var d=beast(0)
		d.p=start
		caller.hear(d,start+Vector3.RIGHT*(caller.RANGE+1.),elapsed,valley)
		if d.has("calls_heard"):errors.append("range")
		caller.hear(d,source,elapsed,valley)
		if d.has("called_at") or d.has("detour"):errors.append("instant reply")
		elapsed+=5.
		caller.update(self,d)
		if d.has("detour"):
			walked+=1
			var site=d.detour.site
			if site.distance_to(source)<18. or site.distance_to(source)>=94. or absf(site.z-source.z)<5.:errors.append("direction")
			move_raptor(d,.016)
			if d.speed>1.4 or not d.has("detour"):errors.append("walk")
		elif d.has("called_at"):replied+=1
		if d.mem>0 or d.prey or d.hunt.mode!="roam" or not d.traces.is_empty():errors.append("alert")
		caller.hear(d,source,elapsed,valley)
		if d.hunt.mode=="escape":errors.append("early flight")
		caller.hear(d,source,elapsed+3.,valley)
		if d.hunt.mode=="escape":
			ran+=1
			if d.has("reply") or d.has("detour") or d.hunt.escape.x>=0:errors.append("flight")
		d.hunt.mode="rush"
		d.prey=1
		caller.update(self,d)
		caller.hear(d,source,elapsed+6.,valley)
		if d.has("reply") or d.has("detour") or d.hunt.mode!="rush":errors.append("threat priority")
	if not walked or not replied or not ran or ran==40:errors.append("variety")
	print("caller walk ",walked," reply only ",replied," flee ",ran," errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
