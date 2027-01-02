var calls_checked=false
func _process(_dt):
	if not playing or calls_checked:return
	calls_checked=true
	var errors=[]
	var a=beast(0)
	var b=beast(1)
	pack[0]=a
	pack[1]=b
	b.p=a.p+Vector3.RIGHT*40
	raptors.behavior.roaming_voice(a,0.)
	if a.call_wait<12 or a.call_wait>52:errors.append("first call")
	a.call_wait=0.
	for state in ["stalk","escape","search"]:
		a.hunt.mode=state
		raptors.behavior.roaming_voice(a,.1)
	a.hunt.mode="roam"
	a.hp=0
	raptors.behavior.roaming_voice(a,.1)
	a.hp=100
	a.mem=5.
	raptors.behavior.roaming_voice(a,.1)
	if a.has("called_at"):errors.append("non-roaming call")
	a.mem=0.
	raptors.behavior.roaming_voice(a,.1)
	if a.get("called_at",-1.)!=elapsed or a.call_wait<48 or a.call_wait>96 or a.cry>0:errors.append("patrol")
	b.call_wait=0.
	raptors.behavior.roaming_voice(b,.1)
	if b.has("called_at") or b.call_wait<15.:errors.append("overlap")
	var previous=a.get("call_take",-1)
	raptors.behavior.roaming_voice(a,100.)
	if a.get("call_take",-1)==previous:errors.append("repeat")
	print("contact call errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
