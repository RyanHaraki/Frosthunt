extends SceneTree

const Water=preload("res://scripts/animals/water.gd")
var errors=[]
func _initialize():run.call_deferred()

func check_sail(game):
	var rig=Node3D.new()
	var d={p=Vector3(20.,14.8,190.),speed=2.,swim=1.,dive=2.58}
	var start=game.elapsed
	var rings=game.foot_spray.ripples
	var count=rings.size()
	for i in 360:
		game.elapsed+=1./60.
		Water.stroke(game,d,rig,10.,Vector3.FORWARD)
	if rings.size()!=count:errors.append("deep paddle showed through river")
	for depth in [2.3,1.94,1.8]:
		d.dive=depth
		Water.stroke(game,d,rig,10.,Vector3.FORWARD)
	if rings.size()!=count+1 or rings.back().scale.x>1.:errors.append("expected one small sail ring")
	game.elapsed+=4.
	for depth in [1.72,2.41,1.81]:
		d.dive=depth
		Water.stroke(game,d,rig,10.,Vector3.FORWARD)
	if rings.size()!=count+1:errors.append("repeated sail rings")
	game.elapsed+=7.
	Water.stroke(game,d,rig,10.,Vector3.FORWARD)
	if rings.size()!=count+1:errors.append("steady sail leaves a trail")
	for depth in [2.55,1.79]:
		d.dive=depth
		Water.stroke(game,d,rig,10.,Vector3.FORWARD)
	if rings.size()!=count+2:errors.append("later sail ring missing")
	game.elapsed=start
	rig.free()

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(9182)
	# Spawn the Valley rigs and add the Basin species. Exercise them on the Basin
	# terrain without changing which animals a hunter can select there.
	game.start(0,0,3)
	game.set_physics_process(false)
	var land=game.valley
	var fog=game.mist.material_override
	game.mist.update(land)
	if land.water.render_priority>=fog.render_priority or fog.get_shader_parameter("blackwater"):
		errors.append("changed Valley water order")
	land.load_ground(4)
	game.mist.update(land)
	check_sail(game)
	# The depth buffer still contains submerged bodies. Mist must go
	# under the Basin surface, but the surface ripple must stay above it.
	game.foot_spray.ripple(Vector3(20.,20.,190.),1.5)
	var wake=game.foot_spray.ripples.back().material_override
	if not fog.get_shader_parameter("blackwater") or not (fog.render_priority<land.water.render_priority and land.water.render_priority<wake.render_priority):
		errors.append("Basin fog, water and wake order")
	var falls=[]
	var spino=game.kinds[&"spinosaurus"]
	spino.configure({key=&"spinosaurus",title="Spinosaurus",count=1},game.slots.size())
	game.slots.append(spino)
	game.dens.append(Vector2(1,190))
	game.models.append(spino.model(game,4,true))
	for slot in [0,24,spino.first]:
		for direction in [1.,-1.]:
			var d=game.beast(slot)
			game.pack=[d]
			d.partner=-1
			d.p=land.ground(20.-direction*21.,190.)
			# Raptors stop to look within three metres of a lost target.
			var exit_x=20.+direction*21.
			d.goal=land.ground(exit_x+direction*4.,190.)
			d.a=-direction*PI*.5
			if slot==0:
				d.mem=45.
				d.hunt.mode="rush"
			elif slot==spino.first:
				d.hunt.enter(d,d.hunt.RETREAT,30.)
			else:
				d.herd.flight=45.
				d.herd.trip=d.goal
			var waded=false
			var paddled=0
			var peak=0.
			var frames=0
			for i in 1800:
				game.tick+=1
				game.elapsed+=1./60.
				var before=d.p
				game.think(d,1./60.)
				frames+=1
				if d.wade>.1 and d.swim==0.:waded=true
				if land.h(d.p.x,d.p.z)<20.-d.kind.float_depth:
					paddled+=1
					peak=maxf(peak,absf(d.p.x-before.x)*60.)
					if d.swim<.999 or absf(20.-d.p.y-d.kind.float_depth)>.005:
						errors.append(["float depth",d.p])
						break
				if (d.p.x-exit_x)*direction>=0.:break
			print(d.species," crossing ",direction," frames ",frames," swimming ",paddled," peak ",peak," end ",d.p)
			if not waded or paddled<180 or d.wade>0. or (d.p.x-exit_x)*direction<0. or peak>d.kind.swim_speed+.05:
				errors.append([d.species,"crossing",waded,paddled,peak,d.p,d.goal])
		var animal=game.beast(slot)
		var rig=game.models[slot]
		animal.p=land.ground(20. if slot==spino.first else 12.+slot*.67,190.)
		Water.sample(land,animal)
		animal.kind.animate(game,animal,rig,animal.p,0.,0.,Vector3.FORWARD,10.,.016)
		var rag=animal.kind.new_ragdoll()
		root.add_child(rag)
		rag.setup(rig,land,Vector3.FORWARD*2.)
		falls.append([animal.kind,rig,rag])
		for z in [-380.,80.,300.]:
			var p=Vector3(-1.,20.47,z)
			animal.p=animal.navigation.travel(land,p,p+Vector3.RIGHT*2.,animal.kind)
			Water.sample(land,animal)
			if animal.wade>0. or animal.p.x<.99:errors.append(["deck",animal.p])
	for i in 315:await physics_frame
	for fall in falls:
		var center=fall[0].center(fall[1])
		print(fall[0].key," floating torso ",center)
		if absf(center.y-20.)>.75 or not fall[2].bodies.is_empty():errors.append(["ragdoll",center])
	print("Animal water errors ",errors)
	quit(0 if errors.is_empty() else 1)
