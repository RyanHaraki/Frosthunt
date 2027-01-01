var checked=false
class TestLand:
	func ground(x,z):return Vector3(x,0,z)
	func clear_line(_eye,p):return p.x<9.

func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var dial=preload("res://scripts/ui/lidar_screen.gd")
	var viewer=Vector3(42.,25.,-130.)
	var contact=viewer+Vector3(0.,16.,-60.)
	if not dial.contact_offset(contact,viewer,0.,120.).is_equal_approx(Vector2(0.,-40.)):
		errors.append("contact horizontal range")
	# Facing west puts a northern contact on the right.
	if not dial.contact_offset(contact,viewer,PI/2.,120.).is_equal_approx(Vector2(40.,0.)):
		errors.append("contact rotation")
	if not dial.contact_offset(contact,viewer+Vector3.FORWARD*30.,0.,120.).is_equal_approx(Vector2(0.,-20.)):
		errors.append("contact after moving")
	if not dial.contact_offset(viewer+Vector3(90.,0.,120.),viewer,0.,120.).is_equal_approx(Vector2(48.,64.)):
		errors.append("contact clamped to dial rim")
	var previous=null
	for cycle in 8:
		var heard=[]
		for i in 4:
			var cue=scanner.next_burst()
			if cue==previous or heard.has(cue):errors.append("repeated burst")
			previous=cue
			heard.append(cue)
			if cue.get_length()<scanner.SWEEP+.18 or cue.get_length()>scanner.SWEEP+.25 or cue.loop_mode!=AudioStreamWAV.LOOP_DISABLED:
				errors.append("sweep audio duration or loop")
	var marks=[
		[3.,0.,3.12,.43,0.,0.,-INF],
		[5.,0.,-3.13,.43,0.,0.,10.],
		[7.,0.,3.11,.43,0.,0.,20.],
		[4.,0.,0.,.43,0.,0.,10.],
		[4.,1.,3.1,.47,0.,0.,10.],
		[11.,0.,3.1,.43,0.,0.,10.],
		[1.,0.,0.,.43,1.,0.,10.],
		[2.,0.,0.,.43,0.,0.,-220.],
		[-121.,0.,0.,.43,0.,0.,10.]]
	for mark in marks:mark.append(0)
	marks[5][7]=1 # A different animal's print outside the guidance line of sight.
	scanner.origin=Vector3.ZERO
	scanner.collect(TestLand.new(),marks,UP,25.)
	while not scanner.pending.is_empty():scanner.check_returns(TestLand.new())
	if scanner.hits.size()!=5:errors.append("range, age, obstruction or material")
	for i in 4:
		scanner.resolve(2.+2.*i)
		if scanner.samples!=i:errors.append(["confidence",i])
		if i==0 and scanner.direction!=null:errors.append("empty")
		if i>0 and absf(angle_difference(PI,scanner.direction))>.05:errors.append("bearing")
	# The glow covers both crossing trails even when only one supplies guidance.
	if scanner.visible_hits.size()!=6 or not scanner.visible_hits.has(marks[5]):errors.append("visual coverage")
	# A death removes its highlights and guidance, preserving unrelated tracks.
	scanner.age=1.
	tracking.candidate=marks[0]
	tracking.track(pos)
	scanner.pending.append([3.,marks[0],Vector3.ZERO])
	trails.retire(0)
	if scanner.samples or scanner.direction!=null or scanner.hits or scanner.pending or scanner.visible_hits!=[marks[5]]:
		errors.append("retired scan")
	if tracking.bearing!=null or trails.active(tracking.starts[survey.points[0]]):errors.append("retired survey")
	tracking.track(pos)
	if tracking.bearing!=null:errors.append("retired compass")
	# Crossing a dead animal's prints must leave an active guide intact.
	tracking.candidate=null
	tracking.carcass=tracking.starts[survey.points[1]]
	tracking.track(Vector3(3000.,0.,3000.))
	var guide=tracking.first_print
	var heading=tracking.bearing
	tracking.candidate=marks[0]
	tracking.track(pos)
	if guide==null or tracking.first_print!=guide or tracking.bearing!=heading:errors.append("retired crossing lost active guide")
	tracking.candidate=null
	tracking.carcass=null
	tracking.track(pos)
	var replacement=marks[1].duplicate()
	replacement[7]=pack.size()
	replacement[0]=6.
	tracking.candidate=replacement
	tracking.track(pos)
	scanner.collect(TestLand.new(),marks+[replacement],UP,25.)
	if scanner.visible_hits.size()!=2 or not scanner.visible_hits.has(marks[5]) or not scanner.visible_hits.has(replacement):
		errors.append("highlight all live tracks while tracking")
	while not scanner.pending.is_empty():scanner.check_returns(TestLand.new())
	if scanner.hits.size()!=1 or scanner.hits[0][1]!=replacement:errors.append("old prints revived")
	var distant=[-120.,0.,.85,.43,0.,0.,10.,1]
	scanner.collect(TestLand.new(),[distant,[-120.,1.,.85,.43,0.,0.,10.,1]],UP,25.)
	while not scanner.pending.is_empty():scanner.check_returns(TestLand.new())
	if scanner.hits.size()!=1:errors.append("120 m boundary")
	scanner.resolve(119.)
	if scanner.samples!=0:errors.append("early return")
	scanner.resolve(120.)
	if scanner.samples!=1:errors.append("distant return")
	trails.history.append(distant)
	if not trails.marks_in_area(Vector3.ZERO,25.,120.).has(distant):errors.append("missing distant track")
	if trails.marks_in_area(Vector3.ZERO,25.,46.).has(distant):errors.append("passive range")
	scanner.origin=pos
	scanner.age=.5
	scanner.dismissed=false
	scanner.advance(self,true,.1)
	if not scanner.cloud.visible:errors.append("missing wave")
	var start_radius=scanner.sweep_radius()
	var cooldown=scanner.ready_at
	scanner.held=true
	toggle_map(true)
	_physics_process(.016)
	if scanner.visible or not scanner.held or not scanner.cloud.visible or scanner.sweep_radius()<=start_radius:
		errors.append("map interrupted scan")
	toggle_map(false)
	scanner.advance(self,true,.016)
	if not scanner.visible or scanner.ready_at!=cooldown:errors.append("map lost handheld or reset cooldown")
	scanner.dismiss()
	var before=scanner.cloud.material_override.get_shader_parameter("radius")
	scanner.advance(self,true,.3)
	if scanner.visible or not scanner.cloud.visible:errors.append("stowed scanner")
	if scanner.cloud.material_override.get_shader_parameter("radius")<=before:errors.append("frozen wave")
	gear=2
	scanner.advance(self,true,1.8)
	if not scanner.cloud.visible or scanner.samples!=1:errors.append("distant print with binoculars")
	gear=1
	scanner.advance(self,true,1.)
	if scanner.visible or scanner.cloud.visible:errors.append("wave failed to fade")
	if scanner.visible_hits.is_empty():errors.append("early highlight fade")
	scanner.advance(self,true,3.)
	if not scanner.visible_hits.is_empty():errors.append("stale highlights")
	scanner.age=.1
	scanner.held=true
	scanner.advance(self,false,.1)
	if scanner.visible or scanner.held or not scanner.visible_hits.is_empty():errors.append("cancel")
	# Contacts are positions at wave arrival, not references to moving animals.
	var pings=[]
	scanner.contact_added.connect(func():pings.append(scanner.contacts.size()))
	var hunter=players[1]
	epoch=hunter.life
	scanner.age=0.
	scanner.last_burst=0
	scanner.ready_at=elapsed+scanner.COOLDOWN
	for d in pack:d.p=hunter.p+Vector3.RIGHT*150.
	pack[0].p=hunter.p+Vector3.RIGHT*2.
	pack[1].p=hunter.p+Vector3.LEFT*2.
	pack[1].hp=0.
	record_scan(1,epoch,0)
	scan_animals(1,hunter)
	if scanner.contacts:errors.append("early animal detection")
	elapsed+=1.
	scan_animals(1,hunter)
	var detected=pack[0].p
	if scanner.contacts.get(Vector2i(0,0))!=detected or scanner.contacts.size()!=1:errors.append("live animals only")
	pack[0].p+=Vector3.RIGHT
	elapsed+=2.
	scan_animals(1,hunter)
	if scanner.contacts.get(Vector2i(0,0))!=detected or hunter.has("scan_wave"):errors.append("fixed detection")
	scan_contacts(epoch-1,0,{Vector2i(1,2):pos})
	if scanner.contacts.size()!=1:errors.append("stale animal detection")
	scan_contacts(epoch,0,{Vector2i(0,0):detected})
	if pings!=[1]:errors.append("missing or repeated raptor ping")
	scan_contacts(epoch,0,{Vector2i(1,0):pos,Vector2i(1,2):pos+Vector3.RIGHT})
	if pings!=[1,2,3]:errors.append("one ping per new wildlife dot")
	elapsed=scanner.ready_at
	scanner.advance(self,true,.016)
	if scanner.contacts:errors.append("expired contact")
	scanner.add_contact(Vector2i(0,0),detected)
	if pings!=[1,2,3,1]:errors.append("redetection after expiry")
	print("lidar errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
