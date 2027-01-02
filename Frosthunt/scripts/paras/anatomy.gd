extends "res://scripts/animals/wounds.gd"
const Limbs=preload("res://scripts/paras/limbs.gd")
# Skeleton transforms map bind-space points directly into model space.
const BONES=["Core","Neck","Throat","Skull","Jaw","Tail","Tail tip",
	"ThighL","ShinL","HockL","FootL","ThighR","ShinR","HockR","FootR",
	"ArmL","ForelegL","WristL","HoofL","ArmR","ForelegR","WristR","HoofR"]
const VITALS=[
	["Brain","Skull",Vector3(0,2.81,-2.91),Vector3(.13,.11,.145),"e6b484",100,0.],
	["Heart","Core",Vector3(0,1.58,-.96),Vector3(.225,.25,.26),"eb5146",18,24.],
	["Left lung","Core",Vector3(-.26,1.99,-.55),Vector3(.225,.34,.64),"db8d8a",14,4.5],
	["Right lung","Core",Vector3(.26,1.99,-.55),Vector3(.225,.34,.64),"db8d8a",14,4.5],
	["Liver","Core",Vector3(0,1.46,-.29),Vector3(.39,.24,.36),"b36443",11,6.],
	["Spine","Core",Vector3(0,2.44,-.07),Vector3(.097,.075,1.04),"dfce99",34,1.1],
	["Gut","Core",Vector3(0,1.62,.43),Vector3(.44,.39,.47),"ae9176",5,1.3]]
var volumes=[]
func volume(i,point,radius):
	volumes.append([null,BONES[i],point,radius])
func _init():
	organs=VITALS
	volume(0,Vector3(0,1.86,.03),Vector3(.73,1.02,1.72))
	volume(0,Vector3(0,1.83,-.88),Vector3(.58,.74,.88))
	volume(1,Vector3(0,2.07,-1.71),Vector3(.41,.49,.61))
	volume(2,Vector3(0,2.43,-2.36),Vector3(.31,.35,.58))
	volume(3,Vector3(0,2.75,-2.94),Vector3(.25,.275,.39))
	volume(3,Vector3(0,2.58,-3.45),Vector3(.207,.14,.405))
	volume(4,Vector3(0,2.46,-3.3),Vector3(.145,.078,.45))
	for i in 5:volume(3,Vector3(0,3.04+i*.083,-2.84+i*.274),Vector3(.14-i*.014,.13,.21))
	for i in 9:
		var z=1.41+.412*i
		volume(5 if i<5 else 6,Vector3(0,clampf(2.03-(z-1.6)*.17,1.59,2.03),z),Vector3(.393-.042*i,.57-.06*i,.53))
	for side in [-1.,1.]:
		var b=7 if side<0 else 11
		volume(b,Vector3(side*Limbs.REAR,1.65,.52),Vector3(.37,.79,.49))
		volume(b+1,Vector3(side*Limbs.REAR,.91,.59),Vector3(.18,.41,.44))
		volume(b+2,Vector3(side*Limbs.REAR,.395,.83),Vector3(.13,.31,.17))
		volume(b+3,Vector3(side*Limbs.REAR,.13,.61),Vector3(.18,.14,.32))
		volume(b+8,Vector3(side*Limbs.FRONT,1.39,-1.),Vector3(.17,.63,.23))
		volume(b+9,Vector3(side*Limbs.FRONT,.59,-1.),Vector3(.116,.42,.19))
		volume(b+10,Vector3(side*Limbs.FRONT,.23,-1.17),Vector3(.11,.16,.13))
		volume(b+11,Vector3(side*Limbs.FRONT,.094,-1.24),Vector3(.12,.098,.2))

func trace(model,origin,dir,limit):
	var inv=model.global_transform.affine_inverse()
	var p=inv*origin
	var ray=inv.basis*dir
	var pose={animation=model.get_meta("pose",{})}
	for i in BONES.size():pose[BONES[i]]=model.get_bone_pose(i)
	var spans=[]
	for part in volumes:
		var hit=organ_crossing(part,pose,p,ray)
		if hit.x<INF and hit.y>0.:spans.append([maxf(0.,hit.x),hit.y,part[1]])
	if spans.is_empty():return {}
	spans.sort_custom(func(a,b):return a[0]<b[0])
	if spans[0][0]>limit:return {}
	return {start=spans[0][0],spans=spans,p=p,ray=ray,pose=pose}
