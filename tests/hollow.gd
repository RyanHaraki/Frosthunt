# Append to hunt.gd in a disposable project with _physics_process renamed.
# Run with --disable-vsync -- solo map=4 to isolate rendering from AI.
var sample_frame=0
var previous_us=0
var frame_ms=[]
func _process(_dt):
	var now=Time.get_ticks_usec()
	var shots=[[-4,-596,-4,-608,24.5],[-12,-592,-4,-604,25],[-4,-607,-3,-593,23],[-6,-544,1,-607,26]]
	var index=int(sample_frame/180.)
	var tick=sample_frame%180
	if sample_frame==0:
		ui.hide()
		gun.hide()
		for model in models:model.hide()
		print("Viewport ",get_viewport().size)
	if tick==0:
		var s=shots[index]
		pos=valley.ground(s[0],s[1])
		cam.position=pos+UP*1.67
		cam.look_at(Vector3(s[2],s[4],s[3]))
		cam.fov=64.
		valley.update_view(pos)
		mist.material_override.set_shader_parameter("hunting",true)
		mist.update(valley)
	if tick>=60:frame_ms.append((now-previous_us)*.001)
	previous_us=now
	if tick==179:
		frame_ms.sort()
		print("view ",index," median ",frame_ms[60]," p95 ",frame_ms[113]," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		frame_ms.clear()
	sample_frame+=1
	if sample_frame==shots.size()*180:quit_game()
