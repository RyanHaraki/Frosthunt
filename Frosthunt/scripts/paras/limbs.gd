extends RefCounted
# Mesh, gait, shot volumes and rigid joints must agree on the stance.
const REAR=.59
const FRONT=.54
const CHEST=Vector3(0,1.84,-.96)
const HIP=Vector3(0,1.94,.97)
const RADIUS=.73

static func stride(speed:float)->float:
	return clampf(1.6+speed*.44,1.6,5.75)

static func stance(run:float)->float:
	return lerpf(.62,.35,run)

static func fore_phase(run:float)->float:
	return lerpf(2.65,PI,run)

static func run(speed:float)->float:
	return smoothstep(1.9,7.,speed)

# Keep the wrists loaded through a normal walk. The midpoint is the
# last possible forefoot contact for tracks and footstep audio.
static func biped(speed:float)->float:
	return smoothstep(2.2,5.8,speed)
