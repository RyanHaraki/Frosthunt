extends RefCounted
const WaterPose=preload("res://scripts/animals/water_pose.gd")
const HIP=Vector3(0,-.53,-.35)
const CALF=Vector3(0,-.498,.562)
const PAD=Vector3(0,-.434,-.35)
func step_distance(speed):
	return lerpf(.91,4.46,clampf((speed-1.38)/18.42,0.,1.))
func phase(speed):
	# Distance per alternating contact lengthens through the gait transition.
	return PI*speed/step_distance(speed)
func pose(d,r,base,tilt,bank,valley,clock):
	r.set_meta("gait_base",base)
	r.set_meta("gait_bank",bank)
	var h=d.hunt
	var feeding=d.activity>=3
	h.crouch=move_toward(h.crouch,1. if h.posture!=0 or d.activity==1 or feeding else 0.,.15 if h.posture==1 else .085)
	h.lean=move_toward(h.lean,float(h.posture)*.5 if abs(h.posture)==2 else 0.,.054)
	var swim=d.get("swim",0.)
	var wade=d.get("wade",0.)
	var low=smoothstep(0.,1.,h.crouch)*(1.-wade)
	var peek=smoothstep(-1.,1.,h.lean)*2.-1.
	var run=smoothstep(2.,13.,d.speed)
	var retreat=d.cool>.75
	var stride=1. if retreat else smoothstep(.05,1.3,d.speed)
	# Carry the airborne pose through impact, then brace for each bite.
	var pin=d.has("maul")
	var time=d.get("maul",0.)
	var cycle_time=fposmod(time,.75)
	var drive=smoothstep(.15,.40,cycle_time)*(1.-smoothstep(.46,.71,cycle_time)) if pin else 0.
	var jump=1.-smoothstep(0.,.19,time) if pin else sin(PI*clampf(d.lunge*d.get("mobility",1.)/.53,0.,1.))
	if pin:
		low=0.
		peek=0.
		run=0.
		stride=0.
	var snap=jump if d.attack==1 else 0.
	var coil=sin(PI*clampf(d.check/.10,0.,1.)) if d.charge>0 else 0.
	if not pin:jump-=snap*.15
	var bite=clampf((d.cool-.83)/.31,0.,1.)
	var dip=move_toward(d.get("dip",0.),1. if feeding else 0.,.055)
	d.dip=dip
	dip*=1.-wade
	var pitch=tilt-dip*(.43+.1*sin(clock*3.+d.id))-.086*run-.14*bite+.048*jump-.085*snap+.065*coil-.067*clamp(d.stun*15.,0.,1.)
	var stance=.43 if retreat else lerpf(.55,.24,run)
	var step_length=-step_distance(3.45) if retreat else step_distance(d.speed)
	var beat=d.phase-PI*stance
	var roll=.045*cos(beat)*stride
	var twist=.085*sin(d.phase+.3)*stride
	pitch+=.022*sin(2.*beat)*stride
	pitch=lerpf(pitch,.088+.015*cos(2.*d.phase),swim)
	roll=lerpf(roll,WaterPose.roll(d.phase),swim)
	if pin:
		pitch=tilt*1.48-.31-.24*drive+.26*jump
	r.rotation=Vector3(pitch,d.a,bank+roll)
	var bounce=lerpf(-.065*cos(2.*beat)*stride,WaterPose.bob(d.phase),swim)
	r.position=base+Vector3.UP*(bounce-.15*d.sneak*(1.-wade)-.42*low+.08*abs(peek)+.25*jump-.15*coil-.095*run+.014*sin(clock*2.3)*(1.-run))
	if pin:
		r.position=base+Vector3.UP*(.51*jump-.19-.07*drive)
	# Rotate the chest, shoulder sockets and neck together around the hips.
	var core=r.get_node("Core")
	core.rotation=Vector3(-.091*low,.49*peek+.19*h.head_yaw*(1.-absf(peek)),-.12*peek)
	core.rotation.y+=twist
	if pin:core.rotation.y=.052*sin((time-.40)*TAU/1.5)
	var sweep=step_length*stance
	var root_shift=Vector3(0.,1.48,0.)-r.basis*Vector3(0.,1.48,0.)
	var heading=Basis(Vector3.UP,d.a)
	r.position+=root_shift+heading*Vector3(.028*cos(beat)*stride,0,0)
	var local=r.global_transform.affine_inverse()
	for side in ["L","R"]:
		var signum=1 if side=="L" else -1
		var stroke=d.phase+(PI if side=="L" else 0.)
		var cycle=fposmod(stroke/TAU,1.)
		var lift=clampf((cycle-stance)/(1.-stance),0.,1.)
		var arc=sin(lift*PI)
		var swing=lift*lift*(3.-2.*lift)
		var extension=lerpf(sweep,-sweep,cycle/stance) if cycle<stance else lerpf(-sweep,sweep,swing)-2.*step_length*(1.-stance)*lift*(1.-lift)*(1.-2.*lift)/(1.+1.6*arc*arc)
		var thigh=r.get_node("Thigh"+side)
		var shin=r.get_node("Shin"+side)
		var foot=r.get_node("Foot"+side)
		thigh.position=core.position+core.basis*Vector3(-.29*signum,-.02,0.)
		# Plant in the horizontal heading frame, independent of pitch and bank.
		var target=base+heading*Vector3(-.22*signum,0,-.11-extension*stride)
		if pin:
			target=base+heading*Vector3(-.39*signum,0,-.51-.22*signum)
		# Blend off the bed as the hips float. Never pull a leg down a drop.
		var pad=local*valley.floor_at(target) if swim<1. else Vector3.ZERO
		if swim>0.:pad.y=maxf(pad.y,-.12)
		# Lift the heel past the hips, fold the ankle, then cast the foot forward.
		var gather=smoothstep(.0,.40,lift)*(1.-smoothstep(.40,.71,lift))
		var reach=smoothstep(.45,.73,lift)*(1.-smoothstep(.75,1.,lift))
		var push=smoothstep(.39,1.,cycle/stance)*(1.-smoothstep(.26,.61,lift))
		var trail=smoothstep(.0,.22,lift)*(1.-smoothstep(.24,.57,lift))
		var heel=-.4*arc*(1.-lift) if retreat else -.52*push-.99*trail+.85*reach
		var foot_angle=heel*stride-pitch+.36*jump
		var toe_pitch=heel if retreat else (-1.55*smoothstep(.0,.28,lift)*(1.-smoothstep(.25,.55,lift))+.43*reach)*stride+.36*jump
		# Keep the hock behind the moving knee until the foot starts its forward sweep.
		var tuck=smoothstep(.145,.415,lift)*(1.-smoothstep(.415,.66,lift))
		var rise=.18*arc if retreat else (.206*gather+.25*reach+.095*arc)*stride+.19*jump
		rise+=.105*arc*stride*wade
		pad.y+=rise
		if not retreat:pad.z+=(.46*trail+.24*gather-.13*reach+.30*tuck)*stride
		foot_angle=lerpf(foot_angle,-.48-.27*sin(stroke),swim)
		toe_pitch=lerpf(toe_pitch,foot_angle+pitch,swim)
		var flex=Basis(Vector3.RIGHT,toe_pitch-pitch-foot_angle)
		var joint=Vector3(0,-.404,-.25)
		var digits=Transform3D(flex,joint-flex*joint)
		foot.get_node("Flex").set_bone_pose(1,digits)
		var contact=digits*PAD
		pad.y+=.01+maxf(0.,.36*sin(-toe_pitch)-rise*.83)
		if swim>0.:
			pad=pad.lerp(Vector3(-.30*signum,0,-.11)+WaterPose.paddle(stroke,1.45),swim)
		var ankle=pad-contact.rotated(Vector3.RIGHT,foot_angle)
		var delta=ankle-thigh.position
		# A soft knee limit prevents the folded calf from passing through the thigh.
		# Keep the heel's fore/aft path and lower the ankle through recovery.
		var min_reach=.737
		var max_height=-sqrt(maxf(.04,min_reach*min_reach-delta.z*delta.z))
		var soft=.17
		var t=clampf((delta.y-max_height+soft)/(2.*soft),0.,1.)
		if lift>0. or swim>0.:
			ankle.y-=(maxf(delta.y-max_height-soft,0.)+soft*t*t)*maxf(stride,swim)
			delta=ankle-thigh.position
		var lateral=atan2(delta.x,-delta.y)
		var outturn=Basis(Vector3.BACK,lateral)
		delta=outturn.transposed()*delta
		var length=clampf(delta.length(),.24,HIP.length()+CALF.length()-.001)
		var alpha=acos(clampf((HIP.length_squared()+length*length-CALF.length_squared())/(2*HIP.length()*length),-1.,1.))
		# Let the knee track outside the ribcage as the heel comes forward.
		var guide=Basis((ankle-thigh.position).normalized(),-signum*(.32-.12*cos(beat)*signum*stride))
		var direction=atan2(-delta.z,-delta.y)
		thigh.basis=guide*outturn*Basis(Vector3.RIGHT,direction+alpha-atan2(-HIP.z,-HIP.y))
		shin.position=thigh.position+thigh.basis*HIP
		delta=outturn.transposed()*guide.transposed()*(ankle-shin.position)
		shin.basis=guide*outturn*Basis(Vector3.RIGHT,atan2(-delta.z,-delta.y)-atan2(-CALF.z,-CALF.y))
		foot.position=shin.position+shin.basis*CALF
		foot.rotation.x=foot_angle
		var arm=r.get_node("Arm"+side)
		arm.position=core.position+core.basis*Vector3(-.29*signum,0.,-.88)
		arm.rotation.y=.49*peek+twist
		arm.rotation.x=.48*low+signum*.20*sin(d.phase+.38)*stride+.47*run+.82*jump+.42*bite
		arm.rotation.x=lerpf(arm.rotation.x,-.48+.24*cos(stroke),swim)
		arm.rotation.z=-signum*(.055+.15*run+.19*jump)
		if pin:
			arm.rotation.x=.66+.18*drive+.43*jump
			arm.rotation.z=-signum*.25
	var tail=r.get_node("Tail")
	tail.position=core.position+core.basis*Vector3(0,0,.50)
	tail.rotation.y=-.31*peek+.095*sin(d.phase-1.22)*stride-bank*1.84
	tail.rotation.y=lerpf(tail.rotation.y,WaterPose.sweep(d.phase),swim)
	tail.rotation.x=.012*cos(2.*beat-.4)-pitch*.84+.15*jump-WaterPose.tail_lift(valley,base,d.a,wade,3.48)
	if pin:tail.rotation.y=-.16*sin(time*TAU/1.5)
	var skull=r.get_node("Skull")
	skull.position=core.position+core.basis*Vector3(0,.54,-1.39)
	skull.rotation.y=h.head_yaw
	skull.rotation.z=-.12*peek-roll*.85
	skull.rotation.x=.24*h.observe.lift-.68*dip+.07*low-pitch*.72+.054*cos(2.*beat)*stride+.105*jump-.18*snap-.15*bite
	# Keep the horizontal bearing exact when the body banks on a slope.
	var angles=skull.global_rotation
	angles.y=d.a+h.head_yaw
	if pin:
		angles.x=tilt-.40-.67*drive+.26*jump
		angles.y=d.a+.14*sin((time-.40)*TAU/1.5)
		angles.z=.14*sin(time*TAU/1.5)
	skull.global_rotation=angles
	var jaw=r.get_node("Jaw")
	jaw.position=skull.position+skull.basis*Vector3(0,-.10,-.15)
	var gape=.035+.027*sin(clock*3.)+.1*run+.22*float(d.charge>0)+.29*jump+.31*snap
	if pin:
		var open=(1.-smoothstep(.29,.40,cycle_time))+smoothstep(.55,.75,cycle_time)
		gape=.065+.54*open
	jaw.basis=skull.basis*Basis(Vector3.RIGHT,-gape*(1.-bite))
