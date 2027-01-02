extends "res://scripts/animals/skinned_anatomy.gd"
const Limbs=preload("res://scripts/spino/limbs.gd")
const BONES=["Core","Neck","Throat","Skull","Jaw","Tail","Tail tip",
	"ThighL","ShinL","HockL","FootL","ThighR","ShinR","HockR","FootR",
	"ArmL","ForelegL","WristL","ClawL","ArmR","ForelegR","WristR","ClawR"]
const VITALS=[
	["Brain","Skull",Vector3(0,2.86,-3.67),Vector3(.137,.105,.166),"e6b484",100,0.],
	["Heart","Core",Vector3(0,2.07,-1.17),Vector3(.25,.29,.34),"eb5146",18,24.],
	["Left lung","Core",Vector3(-.33,2.47,-.64),Vector3(.295,.38,.8),"db8d8a",14,4.5],
	["Right lung","Core",Vector3(.33,2.47,-.64),Vector3(.295,.38,.8),"db8d8a",14,4.5],
	["Liver","Core",Vector3(0,1.96,-.25),Vector3(.45,.26,.43),"b36443",11,6.],
	["Spine","Core",Vector3(0,3.03,-.03),Vector3(.11,.09,1.36),"dfce99",34,1.1],
	["Gut","Core",Vector3(0,2.13,.63),Vector3(.55,.46,.64),"ae9176",5,1.3]]
const RADII=[[.26,.203,.148,.134],[.17,.138,.119,.092]]

func _init():
	super(BONES,VITALS)
	volume(0,Vector3(0,2.31,0),Vector3(.88,1.02,2.08))
	volume(0,Vector3(0,2.34,-1.08),Vector3(.67,.81,.98))
	volume(1,Vector3(0,2.45,-2.04),Vector3(.55,.62,.72))
	volume(2,Vector3(0,2.65,-2.9),Vector3(.39,.48,.72))
	volume(3,Vector3(0,2.82,-3.68),Vector3(.326,.335,.53))
	volume(3,Vector3(0,2.74,-4.46),Vector3(.19,.151,.75))
	volume(3,Vector3(0,2.72,-4.98),Vector3(.218,.143,.21))
	volume(4,Vector3(0,2.52,-4.31),Vector3(.177,.092,.81))
	# The tail narrows sideways but retains a deep paddle near the tip.
	for i in 15:
		var z=1.64+.42*i
		var t=float(i)/14.
		var width=lerpf(.51,.064,sqrt(t))
		var height=lerpf(.71,.15,pow(t,3))
		volume(5 if z<4.15 else 6,Vector3(0,2.34-.31*t,z),Vector3(width,height,.54-.24*t))
	for j in 4:
		var side=-1. if j%2==0 else 1.
		var rear=j<2
		for k in 4:
			var a=Limbs.joint(k,side,rear)
			var b=Limbs.joint(k+1,side,rear)
			var radius=RADII[0 if rear else 1][k]
			for f in [.16,.5,.84]:
				var size=Vector3.ONE*radius+(a-b).abs()*.17
				if rear and k==0:size+=Vector3(.115,.1,.18)*(1.-f)
				if k==3:size.x+=.11 if rear else .085
				volume(7+4*j+k,a.lerp(b,f),size)

# Clip the shot against each trapezoidal section. A thin crest hit
# transfers little energy and never counts as a torso hit on its own.
func trace_surfaces(pose,p,ray,spans):
	pose.Sail=pose.Core
	var inv=pose.Core.affine_inverse()
	var at=inv*p
	var dir=inv.basis*ray
	for i in Limbs.SAIL.size()-1:
		var a=Limbs.SAIL[i]
		var b=Limbs.SAIL[i+1]
		var slope=(b.y-a.y)/(b.x-a.x)
		# Positive distances face into the section.
		var gaps=[.072-at.x,.072+at.x,at.z-a.x,b.x-at.z,at.y-2.78,a.y+(at.z-a.x)*slope-at.y]
		var speeds=[-dir.x,dir.x,dir.z,-dir.z,dir.y,dir.z*slope-dir.y]
		var enter=0.
		var leave=INF
		for j in gaps.size():
			if absf(speeds[j])<.000001:
				if gaps[j]<0.:leave=0.;break
			elif speeds[j]>0.:enter=maxf(enter,-gaps[j]/speeds[j])
			else:leave=minf(leave,-gaps[j]/speeds[j])
		if leave>enter:spans.append([enter,leave,"Sail"])
