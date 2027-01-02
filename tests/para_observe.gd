extends SceneTree
var game
var errors=[]
const DT=1./60.

func _initialize():run.call_deferred()

func advance(d,frames):
	for i in frames:
		game.tick+=1
		game.elapsed+=DT
		game.think(d,DT)

func scan(u,origin):
	u.scan_noise={life=u.life,origin=origin,until=game.elapsed+.2,listeners={}}

func run():
	game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(72165)
	game.start(0,0,2)
	game.set_physics_process(false)
	var d=game.pack[0]
	var mate=game.pack[1]
	var u=game.players[1]
	# Keep the hunter behind a trunk, away from their last scan.
	game.valley.trees(Vector2i.ZERO).append(Vector4(12,190,13.5,1.4))
	u.p=Vector3(12,190,12)
	u.noise=0.
	d.p=Vector3(12,190,20)
	d.a=0.
	d.herd.next_call=30.
	mate.p=d.p+Vector3.RIGHT*3.
	var origin=d.p+Vector3.FORWARD*4.
	scan(u,origin)
	advance(d,6)
	if not d.hunt.observe.active or d.herd.focus!=origin:errors.append("missed fixed clue")
	if mate.herd.watch<=0. or mate.herd.inspect:errors.append("neighbour copied sniff")
	advance(d,193)
	if not d.hunt.observe.active or d.speed!=0. or d.herd.flight>0.:errors.append("interrupted scan")
	advance(d,35)
	if d.hunt.observe.active or d.herd.watch>0.:errors.append("repeated sniff")
	scan(u,d.p+Vector3.FORWARD*8.)
	advance(d,6)
	if d.herd.watch<=0. or d.hunt.observe.active:errors.append("distant sound")
	scan(u,origin)
	advance(d,30)
	if not d.hunt.observe.active:errors.append("new close sound")
	u.p=d.p+Vector3.FORWARD*3.4
	advance(d,6)
	if d.hunt.observe.active or d.herd.flight<=0. or mate.herd.flight<=0.:errors.append("missed alarm")
	print("Herd observation ",errors)
	quit(int(not errors.is_empty()))
