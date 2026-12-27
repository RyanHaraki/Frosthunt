extends RefCounted
# Angular displacement in radians. Positive X points right, positive Y up.
const TRAVEL=Vector2(.22,.15)
var lead=Vector2.ZERO
var offset=Vector2.ZERO
var previous_aim=0.
var turn_spread=0.

func reset():
	lead=Vector2.ZERO
	offset=Vector2.ZERO
	previous_aim=0.
	turn_spread=0.

func steer(delta:Vector2,aim:float)->void:
	# Independent stops let the player move vertically at either horizontal edge.
	var motion=delta*.78*(1.-smoothstep(0.,.9,aim))
	lead=(lead+motion).clamp(-TRAVEL,TRAVEL)
	turn_spread=minf(.015,turn_spread+motion.length()*.075)

func pose(dt,step,moving,low,aim,stride,sprint_yaw):
	# Only the extra spread from a fast turn decays when the mouse stops.
	turn_spread=move_toward(turn_spread,0.,dt*.10)
	# Consume the offset as the sights rise. Lowering them never restores it.
	if aim>previous_aim:
		lead*=(1.-aim)/(1.-previous_aim)
	previous_aim=aim
	var walk=Vector2(.033*sin(step*.5),.023*cos(step))*moving
	offset=lead+walk*(.64 if low else 1.)*(1.-aim)
	offset+=Vector2(-sprint_yaw,-.13)*stride

func rotation()->Basis:
	return Basis(Vector3.UP,-offset.x)*Basis(Vector3.RIGHT,offset.y)

func shot(view:Basis,spread:float)->Vector3:
	# Uniform disc around the last rendered barrel direction.
	var error=Vector2.RIGHT.rotated(randf()*TAU)*sqrt(randf())*spread
	return (view*rotation()*Vector3(error.x,error.y,-1.).normalized()).normalized()
