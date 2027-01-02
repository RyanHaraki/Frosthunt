extends RefCounted
# Use the replicated gait phase. Zero starts the power stroke: push back
# with the foot extended, then fold it towards the belly on recovery.
# Offsets are relative to the standing pad, in metres for a 1 m leg.
static func paddle(phase:float,length:float)->Vector3:
	return length*Vector3(0.,.29-.13*sin(phase),.19-.31*cos(phase))

static func bob(phase:float)->float:
	return .023*sin(2.*phase-.82)

static func roll(phase:float)->float:
	return .048*sin(phase-.45)

static func sweep(phase:float)->float:
	return .18*sin(phase-1.2)

# The hips can already float while the tail is still above a steep bank.
# Ease it up on approach, then let it settle behind the animal.
static func tail_lift(land,base:Vector3,yaw:float,wade:float,reach:float)->float:
	if wade<=0.:return 0.
	var tip=base+Vector3.BACK.rotated(Vector3.UP,yaw)*reach
	var rise=land.floor_at(tip).y-base.y
	return smoothstep(0.,.25,wade)*clampf((rise-1.14)/(reach*.76),0.,.46)
