# godot --headless --path Frosthunt --script ../tests/strike_film.gd
extends SceneTree

func _initialize():
	var film=load("res://scripts/world/strike_film.gd").new()
	if not film.open():
		push_error("Cannot open boundary film")
		quit(1)
		return
	var texture=film.texture
	for frame in film.COUNT:
		var ok=film.seek((frame+.5)/film.FPS)
		if not ok or film.frame!=frame or film.texture!=texture or texture.get_size()!=Vector2(1280,720):
			push_error("Boundary film frame %d failed"%frame)
			quit(1)
			return
	if not film.seek(0.) or film.frame!=0:
		push_error("Cannot rewind boundary film")
		quit(1)
		return
	# Exercise the nonblocking playback path, including a missed time interval.
	for target in [0,1,2,3,70,71,film.COUNT-1]:
		var deadline=Time.get_ticks_msec()+2000
		while true:
			if not film.present((target+.5)/film.FPS) or film.frame>target or film.pending.size()>film.LOOKAHEAD:
				push_error("Invalid buffered film frame")
				quit(1)
				return
			if film.frame==target:break
			if Time.get_ticks_msec()>deadline:
				push_error("Background decoder stalled")
				quit(1)
				return
			OS.delay_msec(1)
	print("Verified ",film.COUNT," boundary film frames")
	quit()
