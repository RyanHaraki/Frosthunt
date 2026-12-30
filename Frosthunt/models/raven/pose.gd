extends RefCounted

static func turn(a, bone, x, y, z):
	a.rig.set_bone_pose_rotation(a.bones[bone],Quaternion.from_euler(Vector3(x,y,z)))

static func animate(a, dt, airborne):
	# Alternate wingbeats and long glides. Acceleration interrupts a glide.
	var t=a.phase
	var effort=clampf((a.velocity.length()-6.)*.27,0.,1.)
	var beat=maxf(effort,smoothstep(-.35,.32,sin(t*.132)))
	var spread=move_toward(a.get("spread",0.),beat if airborne else 0.,dt*3.8)
	a.spread=spread
	# Roll into turns and keep the head level as the shoulders tilt.
	var yaw=a.node.rotation.y
	var rate=angle_difference(a.get("last_yaw",yaw),yaw)/maxf(.001,dt)
	a.last_yaw=yaw
	var bank=move_toward(a.get("bank",0.),clampf(.53*rate,-.54,.54),dt*1.6)
	a.bank=bank
	turn(a,"Body",-.065*spread*sin(t-.6),0.,bank)
	turn(a,"Tail",.1*sin(.47*t)-.08*spread*sin(t),-.8*bank,0.)
	turn(a,"Head",.05*spread*sin(t-.6)-.12,.17*sin(.22*t),-bank)
	for side in [-1,1]:
		turn(a,"Wing"+str(side),.11*spread*cos(t),0.,side*(.13+.74*spread*sin(t)))
		turn(a,"Wrist"+str(side),.13*spread*cos(t-.8),-side*.18*spread*maxf(0.,cos(t)),side*(-.11-.46*spread*cos(t-.19)))
