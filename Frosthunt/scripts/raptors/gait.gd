extends RefCounted
const HIP=Vector3(0,-.53,-.35)
const CALF=Vector3(0,-.498,.562)
const PAD=Vector3(0,-.434,-.35)
func phase(speed):
	# Distance per alternating contact lengthens through the gait transition.
	return PI*speed/lerpf(.91,4.46,clampf((speed-1.38)/18.42,0.,1.))
func pose(d,r,base,tilt,bank,valley,clock):
	var h=d.hunt
	var feeding=d.activity>=3
	h.crouch=move_toward(h.crouch,1. if h.posture!=0 or d.activity==1 or feeding else 0.,.15 if h.posture==1 else .085)
	h.lean=move_toward(h.lean,float(h.posture)*.5 if abs(h.posture)==2 else 0.,.054)
	var low=smoothstep(0.,1.,h.crouch)
	var peek=smoothstep(-1.,1.,h.lean)*2.-1.
	var run=smoothstep(2.,13.,d.speed)
	var retreat=d.cool>.71
	var stride=1. if retreat else smoothstep(.05,1.3,d.speed)
	var jump=sin(PI*clampf(d.lunge/.53,0.,1.))
	var snap=jump if d.attack==1 else 0.
	var coil=sin(PI*clampf(d.check/.10,0.,1.)) if d.charge>0 else 0.
	jump-=snap*.9
	var bite=clampf((d.cool-.83)/.31,0.,1.)
	var dip=move_toward(d.get("dip",0.),1. if feeding else 0.,.055)
	d.dip=dip
	var pitch=tilt-dip*(.43+.1*sin(clock*3.+d.id))-.086*run-.14*bite+.048*jump-.085*snap+.065*coil-.067*clamp(d.stun*15.,0.,1.)
	r.rotation=Vector3(pitch,d.a,bank)
	var bounce=(-.028*cos(2.*d.phase-1.4)+.058*run*cos(2.*d.phase+1.2))*stride
	r.position=base+Vector3.UP*(bounce-.15*d.sneak-.42*low+.08*abs(peek)+.25*jump-.15*coil-.095*run+.014*sin(clock*2.3))
	# Rotate the chest, shoulder sockets and neck together around the hips.
	var core=r.get_node("Core")
	core.rotation=Vector3(-.091*low,.49*peek+.19*h.head_yaw*(1.-absf(peek)),-.12*peek)
	var sweep=-.59 if retreat else .46+.31*run
	var stance=lerpf(.55,.175,run)
	for side in ["L","R"]:
		var signum=1 if side=="L" else -1
		var cycle=fposmod(d.phase/TAU+(.5 if side=="L" else 0.),1.)
		var lift=clampf((cycle-stance)/(1.-stance),0.,1.)
		var arc=sin(lift*PI)
		var extension=lerpf(sweep,-sweep,cycle/stance) if cycle<stance else lerpf(-sweep,sweep,smoothstep(.07,.91,lift))
		var thigh=r.get_node("Thigh"+side)
		var shin=r.get_node("Shin"+side)
		var foot=r.get_node("Foot"+side)
		var pad=Vector3(thigh.position.x,0,-.138-extension*stride)
		var floor_pos=valley.floor_at(r.global_transform*pad)
		pad.y=(r.global_transform.affine_inverse()*floor_pos).y+arc*stride*(.18+.27*run)+.19*jump
		var foot_angle=-arc*(.4+.52*run)*(1.-lift)-tilt*.5+.36*jump
		var ankle=pad-PAD.rotated(Vector3.RIGHT,foot_angle)
		var delta=ankle-thigh.position
		var length=clampf(delta.length(),.24,HIP.length()+CALF.length()-.001)
		var alpha=acos(clampf((HIP.length_squared()+length*length-CALF.length_squared())/(2*HIP.length()*length),-1.,1.))
		var direction=atan2(-delta.z,-delta.y)
		thigh.rotation.x=direction+alpha-atan2(-HIP.z,-HIP.y)
		shin.position=thigh.position+thigh.basis*HIP
		delta=ankle-shin.position
		shin.rotation.x=atan2(-delta.z,-delta.y)-atan2(-CALF.z,-CALF.y)
		foot.position=shin.position+shin.basis*CALF
		foot.rotation.x=foot_angle
		var arm=r.get_node("Arm"+side)
		arm.position=core.position+core.basis*Vector3(-.29*signum,0.,-.88)
		arm.rotation.y=.49*peek
		arm.rotation.x=.48*low+signum*.14*sin(d.phase)*stride+.15*run+.82*jump+.42*bite
		arm.rotation.z=-signum*(.055+.19*jump)
	var tail=r.get_node("Tail")
	tail.rotation.y=-.31*peek+.12*sin(d.phase-.66)*stride-bank*1.84
	tail.rotation.x=.05*cos(d.phase)+pitch*.6+.15*jump
	var skull=r.get_node("Skull")
	skull.position=core.position+core.basis*Vector3(0,.54,-1.39)
	skull.rotation.y=h.head_yaw
	skull.rotation.z=-.12*peek
	skull.rotation.x=-.68*dip+.07*low-pitch*.72-.045*cos(2.*d.phase)*stride+.105*jump-.18*snap-.15*bite
	# Keep the horizontal bearing exact when the body banks on a slope.
	var angles=skull.global_rotation
	angles.y=d.a+h.head_yaw
	skull.global_rotation=angles
	var jaw=r.get_node("Jaw")
	jaw.position=skull.position+skull.basis*Vector3(0,-.10,-.15)
	var gape=.035+.027*sin(clock*3.)+.1*run+.22*float(d.charge>0)+.29*jump+.31*snap
	jaw.basis=skull.basis*Basis(Vector3.RIGHT,-gape*(1.-bite))
