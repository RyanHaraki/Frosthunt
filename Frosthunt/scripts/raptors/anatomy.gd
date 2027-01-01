extends RefCounted
# Ellipsoids use local coordinates of the moving bone. Rates are game units/s.
const ORGANS=[
 ["Brain","Skull",Vector3(0,.093,-.125),Vector3(.095,.082,.122),"e6b484",100,0.],
 ["Heart","Core",Vector3(0,-.14,-.78),Vector3(.128,.141,.145),"eb5146",18,24.],
 ["Left lung","Core",Vector3(-.155,.105,-.57),Vector3(.142,.175,.32),"db8d8a",14,4.5],
 ["Right lung","Core",Vector3(.155,.105,-.57),Vector3(.142,.175,.32),"db8d8a",14,4.5],
 ["Liver","Core",Vector3(0,-.116,-.397),Vector3(.226,.145,.201),"b36443",11,6.],
 ["Spine","Core",Vector3(0,.296,-.346),Vector3(.054,.05,.575),"dfce99",34,1.1],
 ["Gut","Core",Vector3(0,-.052,-.044),Vector3(.202,.176,.173),"ae9176",5,1.3]]
var trees={}
func prepare(model):
	for part in model.get_children():
		# Hidden rigid parts remain the hit proxies for the skinned body and face.
		if not part is MeshInstance3D or part.name=="Face":continue
		var tree=TriangleMesh.new()
		tree.create_from_faces(part.mesh.get_faces())
		trees[str(part.name)]=tree
func trace(model,origin,dir,limit):
	var inv=model.global_transform.affine_inverse()
	var p=inv*origin
	var ray=inv.basis*dir
	var spans=[]
	var pose={}
	for node in model.get_children():
		var label=str(node.name)
		pose[label]=node.transform
		if not trees.has(label):continue
		var local=node.transform.affine_inverse()
		var o=local*p
		var v=local.basis*ray
		var tree=trees[label]
		var cursor=-.002
		# Use both crossings of each closed mesh, including separated limbs.
		for pair in 12:
			var a=tree.intersect_ray(o+v*cursor,v)
			if a.is_empty():break
			var start=(a.position-o).dot(v)
			var b=tree.intersect_ray(a.position+v*.00025,v)
			if b.is_empty():break
			var end=(b.position-o).dot(v)
			if end>start+.0005:spans.append([start,end,label])
			cursor=end+.00025
	if spans.is_empty():return {}
	spans.sort_custom(func(a,b):return a[0]<b[0])
	if spans[0][0]>limit:return {}
	return {start=spans[0][0],spans=spans,p=p,ray=ray,pose=pose}
func organ_crossing(part,pose,p,ray):
	var inv=pose[part[1]].affine_inverse()
	var delta=(inv*p-part[2])/part[3]
	var v=(inv.basis*ray)/part[3]
	var a=v.length_squared()
	var b=delta.dot(v)
	var det=b*b-a*(delta.length_squared()-1.)
	if det<=0:return Vector2(INF,INF)
	return Vector2((-b-sqrt(det))/a,(-b+sqrt(det))/a)
# Closest point on a posed organ ellipsoid. Solve for the normal through
# the heat source, so a long narrow organ does not get a spherical hitbox.
func organ_distance(part,pose,source):
	var delta=pose[part[1]].affine_inverse()*source-part[2]
	var radii=part[3]
	if (delta/radii).length_squared()<=1.:return 0.
	var squared=radii*radii
	var lo=0.
	var hi=delta.length()*radii[radii.max_axis_index()]
	for i in 14:
		var mid=(lo+hi)*.5
		if (delta*radii/(squared+Vector3.ONE*mid)).length_squared()>1.:lo=mid
		else:hi=mid
	return delta.distance_to(delta*squared/(squared+Vector3.ONE*hi))

func burn(t,metres,owner,profile):
	var source=t.p+t.ray*t.start
	var radius=profile.burn_radius
	var region=t.spans[0][2]
	var regions=["Torso" if region=="Core" else region]
	var names=[]
	var power=sqrt(profile.wound_power())
	var damage=power*(15. if region=="Tail" else 28.)
	for part in t.get("organs",ORGANS):
		var distance=organ_distance(part,t.pose,source)
		if distance>=radius:continue
		var heat=1.-smoothstep(0.,radius,distance)
		if heat*power*part[5]<.5:continue
		names.append(part[0])
		var label="Torso" if part[1]=="Core" else part[1]
		if label not in regions:regions.append(label)
		damage+=part[5]*heat*power
	# The bolt deposits its energy at the skin. There is no projectile
	# channel, retained round, exit or ongoing blood loss.
	return {transfer=1.,pose=t.pose,entry=source,burn_radius=radius,normal=-t.ray.normalized(),
		parts=regions,organs=names,damage=clampi(roundi(damage),1,100),bleed=0.,lost=0.,
		age=0.,distance=metres,owner=owner}

func wound(t,metres,owner,profile):
	if profile.energy_bolt:return burn(t,metres,owner,profile)
	var power=profile.wound_power()
	var penetration=profile.penetration
	var budget=maxf(.005,penetration*sqrt(power)*lerp(.82,.38,smoothstep(9.,78.,metres)))
	var initial=budget
	var end=t.start
	var depth=0.
	var tissue=0.
	var regions=[]
	var exits=true
	for s in t.spans:
		var start=maxf(end,s[0])
		if s[1]<=start:continue
		var drag=1.12 if s[2]=="Skull" else (1.2 if s[2].begins_with("Thigh") else 1.)
		var length=minf(s[1]-start,budget/drag)
		if profile.soft_round and s[2]=="Skull":
			# Spend the remaining energy on the skull surface.
			length=minf(length,.012)
			budget=0.
		var kind="Torso" if s[2]=="Core" else s[2]
		if kind not in regions:regions.append(kind)
		depth+=length
		tissue+=length*(.42 if kind=="Tail" else 1.)
		end=start+length
		budget-=length*drag
		if budget<.00001:
			exits=false
			break
	var names=[]
	var hits=[]
	var damage=clampi(roundi(4+44*tissue*profile.tissue_damage_scale),4,39)
	var rate=minf(tissue*1.6,.84)
	for part in t.get("organs",ORGANS):
		if profile.soft_round and part[1]=="Skull":continue
		var cross=organ_crossing(part,t.pose,t.p,t.ray)
		var first=maxf(cross.x,t.start)
		if first>=minf(end,cross.y):continue
		var inside=false
		for span in t.spans:
			if span[2]==part[1] and maxf(first,span[0])<minf(minf(end,cross.y),span[1]):inside=true
		if not inside:continue
		hits.append([first,part])
	hits.sort_custom(func(a,b):return a[0]<b[0])
	for hit in hits:
		var part=hit[1]
		names.append(part[0])
		damage+=part[5]
		rate+=part[6]
		if profile.soft_round:break
	if "Brain" in names:rate=0.
	# Remaining penetration budget approximates remaining kinetic energy.
	var transfer=1.-sqrt(clampf(budget/initial,0.,1.))
	return {transfer=transfer,pose=t.pose,entry=t.p+t.ray*t.start,stop=t.p+t.ray*end,depth=depth,exit=exits,parts=regions,organs=names,damage=100 if "Brain" in names else clampi(roundi(damage*sqrt(power)),1,85),bleed=rate*profile.bleed_scale,bleed_limit=profile.bleed_limit,lost=0.,age=0.,distance=metres,owner=owner}
