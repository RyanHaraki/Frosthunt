extends RefCounted
# Angular displacement in radians. Positive X points right, positive Y up.
var lead=Vector2.ZERO
var offset=Vector2.ZERO

func reset():
	lead=Vector2.ZERO
	offset=Vector2.ZERO

# The camera consumes the full mouse delta. Only the gun retains a lead.
func steer(delta:Vector2,aim:float)->void:
	lead=(lead+delta*.30*(1.-smoothstep(0.,.9,aim))).limit_length(.08)

func settle(dt:float,inertia:float,aim:float)->void:
	# Lose 95% of turn displacement in about 110–155 ms for the field weapons.
	lead*=exp(-dt*(27./sqrt(inertia)+18.*aim))
	if aim>=.99 or lead.length_squared()<.00000001:lead=Vector2.ZERO

func pose(time,step,moving,low,aim,stride,sprint_yaw):
	var breath=Vector2(.013*sin(time*1.43)+.006*sin(time*2.51),.014*cos(time*1.97))
	var walk=Vector2(.033*sin(step*.5),.023*cos(step))*moving
	offset=(lead+(breath+walk)*(.64 if low else 1.))*(1.-aim)
	offset+=Vector2(-sprint_yaw,-.13)*stride

func rotation()->Basis:
	return Basis(Vector3.UP,-offset.x)*Basis(Vector3.RIGHT,offset.y)

func shot(view:Basis,spread:float)->Vector3:
	# Uniform disc around the last rendered barrel direction.
	var error=Vector2.RIGHT.rotated(randf()*TAU)*sqrt(randf())*spread
	return (view*rotation()*Vector3(error.x,error.y,-1.).normalized()).normalized()
