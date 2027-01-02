extends "res://scripts/animals/skinned_fall.gd"
const Limbs=preload("res://scripts/paras/limbs.gd")
const BONES=preload("res://scripts/paras/anatomy.gd").BONES
const MASS_KG=2500.
const MAX_GAPE=.25

func setup(r,valley,motion):
	begin(r,valley,motion,BONES,MASS_KG,MAX_GAPE)
	segment(0,-1,Limbs.CHEST,Limbs.HIP,Limbs.RADIUS,1190.,0.)
	var throat=Vector3(0,2.21,-2.)
	segment(1,0,r.NECK,throat,.38,150.,.6)
	segment(2,1,throat,r.HEAD,.28,95.,.68)
	segment(3,2,r.HEAD,Vector3(0,2.59,-3.53),.215,85.,.71)
	var crest=CapsuleShape3D.new()
	crest.radius=.097
	var tip=Vector3(0,3.34,-1.72)
	crest.height=tip.distance_to(r.HEAD)+.194
	collider(bodies.Skull,crest,offsets.Skull*((tip+r.HEAD)*.5),tip-r.HEAD)
	segment(4,3,r.JAW,Vector3(0,2.45,-3.62),.074,16.,MAX_GAPE)
	var tail=Vector3(0,1.704,2.86)
	segment(5,0,Vector3(0,2.,1.27),tail,.33,285.,.45)
	segment(6,5,tail,Vector3(0,1.59,5.1),.126,85.,.62)
	for s in [-1.,1.]:
		var i=7 if s<0 else 11
		var x=s*Limbs.REAR
		var knee=Vector3(x,1.177,.23)
		var ankle=Vector3(x,.57,.94)
		var heel=Vector3(x,.158,.724)
		segment(i,0,Vector3(x,1.96,.7),knee,.218,130.,1.08)
		segment(i+1,i,knee,ankle,.17,56.,.98)
		segment(i+2,i+1,ankle,heel,.124,28.,.73)
		segment(i+3,i+2,heel,Vector3(x,.125,.41),.133,21.,.63)
		i+=8
		x=s*Limbs.FRONT
		knee=Vector3(x,.91,-.83)
		ankle=Vector3(x,.247,-1.18)
		heel=Vector3(x,.121,-1.193)
		segment(i,0,Vector3(x,1.7,-1.069),knee,.151,44.,1.14)
		segment(i+1,i,knee,ankle,.124,24.,1.04)
		segment(i+2,i+1,ankle,heel,.096,12.,.49)
		segment(i+3,i+2,heel,Vector3(x,.106,-1.32),.1,9.,.37)
