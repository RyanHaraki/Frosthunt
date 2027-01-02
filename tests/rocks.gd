# Exhaustive audit of each streamed tile without constructing its render nodes.
var checked_stones=false
func _process(_dt):
	if not playing or checked_stones:return
	checked_stones=true
	var errors=[]
	var count={}
	var rushed={}
	var n=ceili(valley.extent/valley.TILE)
	for x in range(-n,n):
		for z in range(-n,n):
			for rock in valley.stones(Vector2i(x,z)):
				var kind=rock.kind
				count[kind]=count.get(kind,0)+1
				var p=rock.frame.origin
				var at=p+UP*.052*rock.frame.basis.y.length()
				var span=rock.frame.basis.x*2.
				if not rock.blocks(at-span,at+span) or rock.push(p,.31).distance_to(p)<.31:
					if errors.size()<8:errors.append(["missing hull",p])
				# Test each profile in real movement at exaggerated tick length.
				if rushed.get(kind,0)>=10 or maxf(absf(p.x),absf(p.z))>valley.extent-10.:continue
				var start=valley.ground(p.x-span.x,p.z-span.z)
				if valley.walk(start,true,.51).distance_to(start)>.01:continue
				var finish=valley.ground(p.x+span.x,p.z+span.z)
				if not valley.rock_blocked(at-span,at+span):errors.append(["ray",p])
				for stop in [raptors.behavior.raptor_move(start,finish),valley.hunter_move(start,finish)]:
					if (stop-p).dot(span)>0. or rock.push(stop,.30).distance_to(stop)>.01:
						errors.append(["crossed",kind,start,p,stop])
				rushed[kind]=rushed.get(kind,0)+1
	for kind in count:
		if rushed.get(kind,0)<1:errors.append(["no movement check",kind])
	if count.is_empty():errors.append("no rocks")
	if valley.district and valley.district.site_geometry.size()!=8:errors.append("missing site geometry")
	print("reserve ",valley.reserve," rocks ",count," rushes ",rushed," errors ",errors.slice(0,10))
	get_tree().quit(0 if errors.is_empty() else 1)
