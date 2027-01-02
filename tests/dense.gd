extends SceneTree

# Build 92 comparison. Keep the layout seeds, movement order and time limits
# fixed. Layout zero is the open control. Each other layout has 23 trees and
# 12 rocks. A crossing finishes when all four animals reach their own goals.
const MIN_GAP=1.65
var errors=[]
var finished=[0,0]
var controls=0
var closest=INF
var hits=0

func _initialize():run.call_deferred()

func choose_site(land):
	for i in 100:
		var site=land.ground(62+125*(i%10),62+125*(i/10))
		var safe=true
		for x in range(-20,21,4):
			for z in range(-20,21,4):
				var p=land.floor_at(site+Vector3(x,0,z))
				if p.y<24. or land.gradient(p).length()>.24:safe=false
		if safe:
			return site
	return Vector3.ZERO

func populate(land,center,layout):
	var q=land.tile(center)
	var rng=RandomNumberGenerator.new()
	rng.seed=8400+layout
	land.forest[q]=[]
	land.trunks.erase(q)
	land.stone_tiles[q]=[]
	land.stone_cells[q]={}
	if layout>0:
		for row in 5:
			for col in 7:
				var x=(col-3)*4.8+(row%2)*2.4-1.2+rng.randf_range(-1.,1.)
				var z=(row-2)*5.+rng.randf_range(-1.,1.)
				var p=land.floor_at(center+Vector3(x,0,z))
				if (row+col*2)%3!=0:
					land.forest[q].append(Vector4(p.x,p.y,p.z,rng.randf_range(.72,1.18)))
				else:
					var rock=land.stone(8,Transform3D(Basis(Vector3.UP,x).scaled(Vector3.ONE*rng.randf_range(1.65,2.6)),p))
					land.stone_tiles[q].append(rock)
					var area=rock.bounds.grow(.86)
					var lo=land.stone_cell(area.position)
					var hi=land.stone_cell(area.end)
					for a in range(lo.x,hi.x+1):
						for b in range(lo.y,hi.y+1):
							var key=Vector2i(a,b)
							if not land.stone_cells[q].has(key):land.stone_cells[q][key]=[]
							land.stone_cells[q][key].append(rock)

func crossing(game,center,layout,reverse,fast):
	var land=game.valley
	var pack=game.pack
	var herd=[]
	var axis=Vector3.BACK if reverse else Vector3.FORWARD
	for j in 4:
		var d=game.beast(24+j)
		var lane=center+Vector3.RIGHT*(j-1.5)*4.
		d.p=land.floor_at(lane-axis*19.)
		d.goal=land.floor_at(lane+axis*19.)
		d.a=PI if reverse else 0.
		d.herd.flight=90. if fast else 0.
		d.stats={finish=-1.,walked=0.,wait=0,max_wait=0,blocked=0,best=38.,last=0,stale=0,out=0.,hits=0}
		herd.append(d)
	game.pack=herd
	# Walk for up to 60 seconds or flee for up to 20 seconds at 60 Hz.
	var min_gap=INF
	var event=[]
	for i in (1200 if fast else 3600):
		game.tick+=1
		game.elapsed+=1./60.
		var done=true
		for d in herd:
			var st=d.stats
			if st.finish>0.:continue
			done=false
			var before=d.p
			d.kind.herd.advance(game,d,1./60.,11.2 if fast else 1.64)
			var moved=d.p.distance_to(before)
			st.walked+=moved
			st.wait=st.wait+1 if moved<.003 else 0
			st.max_wait=maxi(st.max_wait,st.wait)
			if d.herd.blocked>0.:st.blocked+=1
			st.out=maxf(st.out,absf(d.p.x-center.x))
			var gap=d.p.distance_to(d.goal)
			if gap<st.best-.5:
				st.best=gap
				st.last=i
			st.stale=maxi(st.stale,i-st.last)
			if land.push_stones(d.p,.82).distance_to(d.p)>.001:st.hits+=1
			for t in land.nearby(d.p):
				if Vector2(d.p.x-t.x,d.p.z-t.z).length()<.31+.26*t.w:st.hits+=1
			if gap<2.7:
				st.finish=(i+1)/60.
				d.speed=0.
				d.waypoint=d.p
		for a in herd:
			for b in herd:
				if a.id>=b.id:continue
				var gap=a.p.distance_to(b.p)
				if gap<min_gap:
					min_gap=gap
					event=[i,a.id,b.id,a.p-center,a.stats.finish,b.stats.finish]
		if done:break
	game.pack=pack
	closest=minf(closest,min_gap)
	if min_gap<MIN_GAP:errors.append(["spacing",layout,reverse,fast,min_gap,event])
	var complete=true
	# ROW records layout, direction, flight, animal ID, finish time, travel,
	# remaining distance, longest wait, longest time without 0.5 m of progress,
	# blocked time, maximum lateral offset, closest pair and solid overlaps.
	print("EVENT ",layout," ",reverse," ",fast," ",event)
	for d in herd:
		var s=d.stats
		hits+=s.hits
		if s.finish<0.:
			complete=false
			errors.append(["timeout",layout,reverse,fast,d.id])
		if s.hits>0:errors.append(["penetration",layout,reverse,fast,d.id,s.hits])
		print("ROW %d %d %d %d %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %d"%[
			layout,reverse,fast,d.id,s.finish,s.walked,d.p.distance_to(d.goal),
			s.max_wait/60.,s.stale/60.,s.blocked/60.,s.out,min_gap,s.hits])
	if complete:
		if layout==0:controls+=1
		else:finished[fast]+=1

func run():
	var game=load("res://hunt.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await process_frame
	seed(9182)
	game.start(0,0,3)
	game.set_physics_process(false)
	var land=game.valley
	var center=choose_site(land)
	if center==Vector3.ZERO:
		push_error("No suitable dense crossing test site")
		quit(1)
		return
	for layout in range(21):
		populate(land,center,layout)
		for reverse in [0,1]:
			for fast in [0,1]:
				crossing(game,center,layout,reverse,fast)
	print("Dense crossings walk %d/40 flee %d/40 open %d/4 minimum gap %.4f m solid overlaps %d"%[
		finished[0],finished[1],controls,closest,hits])
	print("Dense errors ",errors)
	quit(int(not errors.is_empty()))
