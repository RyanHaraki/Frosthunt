# Run with a real renderer. Use the same map, resolution and FPS cap across runs.
# godot --path Frosthunt --audio-driver Dummy --resolution 1280x720 --max-fps 60 --script ../tests/strike_performance.gd -- solo map=4
extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await create_timer(2.).timeout
	game.perimeter_warning(false)
	game.airstrike(1,game.pos,Vector3.FORWARD)
	game.down_hunter(game.players[1],Vector3.ZERO)
	var previous=Time.get_ticks_usec()
	var samples={"film":[],"flyover":[],"impact":[]}
	var seen={}
	while game.perimeter.strikes.has(1):
		var strike=game.perimeter.strikes[1]
		var phase="film" if strike.film else ("flyover" if strike.time<game.perimeter.PASS else "impact")
		if strike.film:seen[strike.film.frame]=true
		await process_frame
		var now=Time.get_ticks_usec()
		samples[phase].append((now-previous)/1000.)
		previous=now
	for phase in samples:
		var times=samples[phase]
		times.sort()
		if not times.is_empty():
			print("%s: %d frames, p95 %.2f ms, worst %.2f ms" % [phase,times.size(),times[int(.95*times.size())],times[-1]])
	await create_timer(.3).timeout
	print("Distinct film frames: ",seen.size(),", death menu: ",game.death_menu.visible)
	game.quit_game()
