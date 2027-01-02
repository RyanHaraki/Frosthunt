# Exercise streamed rocks with the normal walk speed and jump integration.
func _process(_dt):
	if not playing:return
	set_process(false)
	set_physics_process(false)
	var checked=0
	var tall=false
	var failures=[]
	var winter=valley.reserve==valley.FRONTIER
	var radius=8 if winter else 5
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			for rock in valley.stones(Vector2i(x,z)):
				var center=rock.frame.origin
				var height=rock.bounds.end.y-center.y
				if not tall and height>1.5 and height<3. and valley.gradient(center).length()<.25:
					var span=rock.frame.basis.z*2.
					var edge=valley.floor_at(center-span)
					if valley.walk(edge,true).distance_to(edge)<.01:
						var leap={}
						start_jump(leap)
						jump_tick(leap,edge,.31)
						var end=move_hunter(1,edge,center+span,leap)
						if (end-center).dot(span)>0. or rock.push(end,.30)!=end:failures.append(["tall",center])
						tall=true
				if height<.28 or height>.67 or valley.gradient(center).length()>(.3 if winter else .09):continue
				var axis=rock.frame.basis.z.normalized()
				var start=valley.floor_at(center-axis*1.65)
				if valley.walk(start,true).distance_to(start)>.01 or absf(start.y-center.y)>(.2 if winter else .07):continue
				# Skip rocks with a tree trunk in the landing area.
				if valley.nearby(center).any(func(t):return Vector2(t.x-center.x,t.z-center.z).length()<1.8):continue
				# Also exercise the host path with an unobstructed teammate.
				if checked%2==1:players[2]={hp=100,p=center+UP*5.}
				var p=start
				var state={}
				var stop=move_hunter(1,p,center,state)
				if rock.push(stop,.30)!=stop:failures.append(["walk",center])
				start_jump(state)
				for frame in 60:
					jump_tick(state,p,1./60.)
					if frame<23:p=move_hunter(1,p,p+axis*4.3/60.,state)
				print("rock ",rock.kind," ",center," height ",height," landing ",p)
				if Vector2(p.x-center.x,p.z-center.z).length()>.09 or p.y<center.y+height*.75 or state.has("rise"):
					failures.append(["landing",center])
				for frame in 60:
					jump_tick(state,p,1./60.)
					if frame<23:p=move_hunter(1,p,p-axis*4.3/60.,state)
				if p.distance_to(start)>.1 or state.has("rise") or state.has("rock_base"):failures.append(["return",center,p])
				players.erase(2)
				checked+=1
				if checked==(1 if winter else 4):
					if not tall:failures.append("missing tall rock")
					print("rock jump failures ",failures)
					get_tree().quit(int(not failures.is_empty()))
					return
	push_error("Too few test rocks")
	get_tree().quit(1)
