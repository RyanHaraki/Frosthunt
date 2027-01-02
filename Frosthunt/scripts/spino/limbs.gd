extends RefCounted

# Bind coordinates for the skin, gait, shot volumes and ragdoll.
const REAR=.91
const FRONT=.925
const CHEST=Vector3(0,2.29,-1.27)
const HIP=Vector3(0,2.39,1.22)
const RADIUS=.86
const JOINTS=[
	[Vector2(2.4,.87),Vector2(1.36,.22),Vector2(.735,1.13),Vector2(.185,.78),Vector2(.104,-.12)],
	[Vector2(2.14,-1.38),Vector2(1.39,-.755),Vector2(1.04,-1.72),Vector2(.71,-1.925),Vector2(.41,-1.73)]
]

static func joint(index:int,side:float,rear:bool)->Vector3:
	var yz:Vector2=JOINTS[0 if rear else 1][index]
	return Vector3(side*(REAR if rear else FRONT),yz.x,yz.y)

static func stride(speed:float)->float:
	return clampf(2.10+speed*.389,2.10,5.72)

static func stance(run:float)->float:
	return lerpf(.61,.329,run)

static func run(speed:float)->float:
	return smoothstep(2.,9.,speed)

# Rounded outline in Z,Y for the sail collision profile.
const SAIL=[Vector2(-2.18,3.05),Vector2(-1.95,3.28),Vector2(-1.52,4.1),Vector2(-1.29,4.53),Vector2(-.2,4.36),Vector2(.68,4.63),Vector2(1.56,4.89),Vector2(2.08,4.78),Vector2(2.51,4.39),Vector2(2.97,3.49),Vector2(3.32,2.78)]

static func fore_phase(_run:float)->float:
	return .8*PI

static func contacts(phase:float,speed:float)->Vector2i:
	return Vector2i(floori(phase/PI),floori((phase+fore_phase(run(speed)))/PI))
