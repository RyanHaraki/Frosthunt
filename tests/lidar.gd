var checked=false
class TestLand:
	func ground(x,z):return Vector3(x,0,z)
	func clear_line(_eye,p):return p.x<9.

func _process(_dt):
	if checked or not playing:return
	checked=true
	var errors=[]
	var marks=[
		[3.,0.,3.12,.43,0.,0.,-INF],
		[5.,0.,-3.13,.43,0.,0.,10.],
		[7.,0.,3.11,.43,0.,0.,20.],
		[4.,0.,0.,.43,0.,0.,10.],
		[4.,1.,3.1,.47,0.,0.,10.],
		[11.,0.,3.1,.43,0.,0.,10.],
		[1.,0.,0.,.43,1.,0.,10.],
		[2.,0.,0.,.43,0.,0.,-220.],
		[-15.,0.,0.,.43,0.,0.,10.]]
	scanner.origin=Vector3.ZERO
	scanner.collect(TestLand.new(),marks,UP,25.)
	if scanner.hits.size()!=5:errors.append("range, age, obstruction or material")
	for i in 4:
		scanner.resolve(2.+2.*i)
		if scanner.samples!=i:errors.append(["confidence",i])
		if i==0 and scanner.direction!=null:errors.append("empty")
		if i>0 and absf(angle_difference(PI,scanner.direction))>.05:errors.append("bearing")
	scanner.age=.1
	scanner.held=true
	scanner.advance(self,false,.1)
	if scanner.visible or scanner.held or not scanner.visible_hits.is_empty():errors.append("cancel")
	print("lidar errors ",errors)
	get_tree().quit(0 if errors.is_empty() else 1)
