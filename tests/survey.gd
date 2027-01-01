var checked=false
func _process(_dt):
	if not playing or checked:return
	checked=true
	var errors=[]
	if survey.points.size()!=24:errors.append("site count")
	var index=-1
	var last=Vector3.ZERO
	var count=0
	for j in range(0,survey.prints.size(),trails.STRIDE):
		var e=survey.prints.slice(j,j+trails.STRIDE)
		var p=valley.ground(e[0],e[1])
		if not valley.accessible(p) or p.y<=20.02:errors.append("unsafe")
		if e[4]==2.:
			if index>=0 and count<5:errors.append("short trail")
			index+=1
			count=0
			if p.distance_to(survey.points[index])>.1:errors.append("site")
			trails.refresh(p,elapsed+600.)
			if tracking.local_marks.is_empty():errors.append("expired")
		else:
			count+=1
			if last.distance_to(p)>5.6:errors.append("gap")
			if count<=5 and p.distance_to(survey.points[index])>50.:errors.append("far")
			if tracking.describe(e,elapsed)[0]!="Old":errors.append("age")
			var k=j+trails.STRIDE
			if k<survey.prints.size() and survey.prints[k+4]==0.:
				var next=Vector3(survey.prints[k],p.y,survey.prints[k+1])
				if p.direction_to(next).dot(Vector3.FORWARD.rotated(UP,e[2]))<.99:errors.append("bearing")
		last=p
	if index!=23 or count<5:errors.append("missing trail")
	if tracking.starts.size()!=24:errors.append("missing carcass targets")
	for site in survey.points:
		if not tracking.starts.has(site):continue
		var mark=tracking.starts[site]
		var foot=valley.ground(mark[0],mark[1])
		pos=site+(site-foot).normalized()*1.4
		cam.position=pos+UP*1.67
		cam.look_at(site+UP*.22)
		tracking.update(self,true,1./60.)
		if tracking.carcass!=mark:
			errors.append(["target",site])
			continue
		tracking.track(pos)
		var expected=atan2(pos.x-foot.x,pos.z-foot.z)
		if tracking.first_print!=mark or absf(angle_difference(tracking.bearing,expected))>.001:errors.append("guide")
		tracking.guide(foot)
		if tracking.first_print!=null or tracking.bearing!=mark[2]:errors.append("arrival")
		tracking.carcass=null
		tracking.track(foot)
		if tracking.bearing!=null:errors.append("clear")
		tracking.candidate=mark
		tracking.track(foot)
		if tracking.bearing!=mark[2]:errors.append("direct print")
	var tested=false
	valley.brush(Vector2i(-8,-4))
	for b in valley.fern_sites:
		var p=valley.ground(b.x,b.y)
		var before=p+Vector3.LEFT*.08
		if debris.contact(before,p)!=null:continue
		var d=beast(0)
		d.p=p
		d.speed=1.38
		players[1].p=p+Vector3.RIGHT*5.
		if brush_at(b,1.7)!=3 or raptor_surface(d,before)!=2:errors.append("fern")
		if raptor_surface(d,before)!=-1 or raptor_surface(d,p)!=-1:errors.append("repeat")
		if not (brush_mix(2,0,5.)<brush_mix(2,1,5.) and brush_mix(2,1,5.)<brush_mix(2,2,5.)):errors.append("gain")
		tested=true
		break
	if not tested:errors.append("no ferns")
	# No sightline is required, including while a hunter reads the tablet.
	toggle_map(true)
	sightings.dwell.clear()
	sightings.pins[1]=pack[1].p
	sightings.estimates.erase(1)
	for slot_id in [0,1]:
		scanner.contacts[Vector2i(0,slot_id)]=pack[slot_id].p
		die(pack[slot_id],1,"Blood loss")
		if scanner.contacts.has(Vector2i(0,slot_id)):errors.append(["dead scan contact",slot_id])
		if sightings.estimates.has(slot_id) or sightings.pins.has(slot_id):errors.append(["dead marker",slot_id])
	var late=preload("res://scripts/ui/sightings.gd").new()
	late.load_survey(survey.points,trails.owners)
	if late.estimates.size()!=pack.size()-2 or late.estimates.has(0) or late.estimates.has(1):
		errors.append("late join markers")
	if not sightings.estimates.has(2):errors.append("unrelated marker removed")
	print("sites ",index+1," signs ",survey.prints.size()/trails.STRIDE," errors ",errors.slice(0,5))
	get_tree().quit(0 if errors.is_empty() else 1)
