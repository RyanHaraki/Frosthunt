
var tundra_checked=false
func _process(_dt):
	if not playing or tundra_checked:return
	tundra_checked=true
	var issues=[]
	var group=preload("res://scripts/world/fauna.gd").new()
	add_child(group)
	group.setup(valley)
	var seen={}
	for x in range(-850,900,150):
		for z in range(-850,900,150):
			group.refresh({1:{"p":valley.ground(x,z)}})
			for a in group.animals.values():
				seen[a.k]=seen.get(a.k,0)+1
				if a.k<group.SHOREBIRD:issues.append("foreign animal")
	print("Winter spawns ",seen)
	group.prune({})
	var peer=preload("res://scripts/world/fauna.gd").new()
	add_child(peer)
	peer.setup(valley)
	var base=valley.ground(555,-640)
	for k in [group.HARE,group.FOX,group.RAVEN,group.SAIGA]:
		if not seen.has(k):issues.append(["missing species",k])
		var p=base+UP*(group.cruise_height(k) if k==group.RAVEN else group.BELLY[k])
		group.spawn(k,k,p)
		var a=group.animals[k]
		a.call=0.
		group.animate(a,.016)
		if a.sound.stream!=group.WINTER_CALLS[k]:issues.append(["sound",k])
		if k!=group.RAVEN:
			a.state=group.FEED
			group.animate(a,.2)
			group.scare(p+Vector3.RIGHT*3.1,3.)
			if a.state!=group.FEED:issues.append(["too shy",k])
			group.scare(p+Vector3.RIGHT*2.9,3.)
			if a.state!=group.FLEE:issues.append(["proximity",k])
			a.startle=0.
			a.state=group.ROAM
		group.passing_shot(p+Vector3.LEFT*4.,p+Vector3.RIGHT*4.)
		if a.state!=group.FLEE:issues.append(["gunfire",k])
		a.dir=Vector3.RIGHT
		for i in 45:
			group.advance(1./60.,0.,{})
			snow_tracks.advance(group,p,1./60.)
		if a.node.position.distance_to(p)<1.:issues.append(["no escape",k])
		var frame=group.snapshot(p)
		peer.receive(frame)
		peer.interpolate(.02)
		if not peer.animals.has(k) or peer.animals[k].state!=group.FLEE:issues.append(["snapshot",k])
		var torso=a.rig.global_transform*a.rig.get_bone_global_pose(a.bones.Body)
		if not group.trace(torso.origin+Vector3.LEFT*2.,Vector3.RIGHT,4.):issues.append(["trace",k])
		group.strike(k)
		if not group.remains.has(k):issues.append(["ragdoll",k])
	if snow_tracks.multimesh.visible_instance_count==0:issues.append("tracks")
	print("Tundra errors ",issues)
	get_tree().quit(0 if issues.is_empty() else 1)
