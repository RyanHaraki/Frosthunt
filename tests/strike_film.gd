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
	print("Verified ",film.COUNT," boundary film frames")
	quit()
