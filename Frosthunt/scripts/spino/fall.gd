extends "res://scripts/animals/skinned_fall.gd"
const Limbs=preload("res://scripts/spino/limbs.gd")
const Anatomy=preload("res://scripts/spino/anatomy.gd")
const MASS_KG=6500.
const MAX_GAPE=.49
const SEGMENT_MASS=[[320.,158.,73.,49.],[105.,80.,42.,23.]]
const FLEX=[[.93,.96,.69,.54],[1.09,.91,.5,.44]]

func setup(r,valley,motion):
	var afloat=valley.has_method("water_level") and valley.water_level(r.position)-r.position.y>2.
	begin(r,valley,motion,Anatomy.BONES,MASS_KG,MAX_GAPE,20,1.5 if afloat else 4.8)
	segment(0,-1,Limbs.CHEST,Limbs.HIP,Limbs.RADIUS,2970.,0.)
	# The sail lies along the spine. Its thin collision hull stops the
	# back from rolling through the ground without adding a heavy link.
	var profile=PackedVector3Array()
	for point in Limbs.SAIL:
		for side in [-.072,.072]:
			profile.append(offsets.Core*Vector3(side,point.y,point.x))
	var sail=ConvexPolygonShape3D.new()
	sail.points=profile
	collider(bodies.Core,sail,Vector3.ZERO)
	var throat=Vector3(0,2.58,-2.61)
	segment(1,0,r.NECK,throat,.45,390.,.64)
	segment(2,1,throat,r.HEAD,.35,248.,.66)
	segment(3,2,r.HEAD,Vector3(0,2.73,-5.03),.154,175.,.56)
	var skull=SphereShape3D.new()
	skull.radius=.302
	collider(bodies.Skull,skull,offsets.Skull*Vector3(0,2.82,-3.68))
	segment(4,3,r.JAW,Vector3(0,2.48,-5.02),.092,47.,MAX_GAPE)
	var tail=Vector3(0,2.2,4.15)
	segment(5,0,Vector3(0,2.34,1.5),tail,.37,690.,.38)
	segment(6,5,tail,Vector3(0,2.03,7.66),.138,280.,.61)
	# Support the paddle on edge as well as on its side.
	var blade=ConvexPolygonShape3D.new()
	var border=PackedVector3Array()
	for z in [4.23,5.4,7.64]:
		var t=(z-4.15)/3.51
		for sy in [-1.,1.]:
			for sx in [-1.,1.]:
				border.append(offsets["Tail tip"]*Vector3((.15-.1*t)*sx,2.2-.17*t+sy*(.59-.48*t*t),z))
	blade.points=border
	collider(bodies["Tail tip"],blade,Vector3.ZERO)
	for j in 4:
		var side=-1. if j%2==0 else 1.
		var pair=0 if j<2 else 1
		for k in 4:
			var i=7+j*4+k
			var a=Limbs.joint(k,side,j<2)
			var b=Limbs.joint(k+1,side,j<2)
			segment(i,0 if k==0 else i-1,a,b,Anatomy.RADII[pair][k],SEGMENT_MASS[pair][k],FLEX[pair][k])

func strike(label,local_point,impulse):
	super("Core" if label=="Sail" else label,local_point,impulse)

# A hard landing can leave a few centimetres of solver tolerance between
# joint anchors. Close each hinge at its actual pivot, then rotate outward
# only as far as needed to keep the folded link clear of the rib cage.
func limb_pose(i,pose):
	var torso=model.get_bone_pose(0)
	var local=torso.affine_inverse()*pose
	var pivot=pivots[i]
	var parent=torso.affine_inverse()*model.get_bone_pose(parents[i])
	var start=parent*pivot
	var side=signf(pivot.x)
	var k=(i-7)%4
	var tip=Limbs.joint(k+1,side,i<15)
	var extent=Limbs.RADIUS+Anatomy.RADII[0 if i<15 else 1][k]
	var axis=local.basis*(tip-pivot)
	for n in 2:
		var end=start+axis
		var nearest=Geometry3D.get_closest_point_to_segment(end,Limbs.CHEST,Limbs.HIP)
		var offset=end-nearest
		if offset.length_squared()>=extent*extent:break
		end.x=side*sqrt(maxf(0.,extent*extent-offset.y*offset.y-offset.z*offset.z))
		var adjustment=Basis(Quaternion(axis.normalized(),(end-start).normalized()))
		local.basis=adjustment*local.basis
		axis=adjustment*axis
	local.origin=start-local.basis*pivot
	return torso*local
