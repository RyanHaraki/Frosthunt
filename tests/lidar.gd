var checked=false
class TestLand:
	func ground(x,z):return Vector3(x,0,z)
	func clear_line(_eye,p):return p.x<9.

func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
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
	scanner.origin=Vector3.ZERO
	scanner.collect(TestLand.new(),marks,UP,25.)
	while not scanner.pending.is_empty():scanner.check_returns(TestLand.new())
	if scanner.hits.size()!=5:errors.append("range, age, obstruction or material")
	for i in 4:
		scanner.resolve(2.+2.*i)
		if scanner.samples!=i:errors.append(["confidence",i])
		if i==0 and scanner.direction!=null:errors.append("empty")
		if i>0 and absf(angle_difference(PI,scanner.direction))>.05:errors.append("bearing")
	var distant=[-120.,0.,.85,.43,0.,0.,10.]
	scanner.collect(TestLand.new(),[distant,[-120.,1.,.85,.43,0.,0.,10.]],UP,25.)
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
	print("lidar errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
