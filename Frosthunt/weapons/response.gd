extends RefCounted
# Independent springs for the shoulder, camera and weapon. Kick is sampled
# at physical time, so the impulse remains stable at low rendering rates.
var angle=Vector3.ZERO
var angular_speed=Vector3.ZERO
var push=0.
var push_speed=0.
var shake=0.
var clock=2.
var phase=0.
var tremor=Vector3.ZERO
var slide=Vector3.ZERO
var rng=RandomNumberGenerator.new()
func _init():
	rng.randomize()
func discharge(w,aim,low,walking):
	var brace=lerpf(1.,.77,aim)*(.79 if low else 1.)*(1.+.13*walking)
	var energy=w.impulse()*brace
	var lateral=rng.randf_range(-.22,.22)
	angular_speed+=Vector3(1.,lateral,-.075-lateral*.55)*4.45*energy*w.recoil_gain
	push_speed+=7.2*energy*w.recoil_gain
	phase=rng.randf_range(-PI,PI)
	shake=minf(2.,shake+energy*w.shake_gain)
	clock=0.
func advance(dt,w):
	clock+=dt
	# Closed-form damped oscillator with a small undershoot.
	var damp=12.4/w.inertia()
	var freq=14.5/w.inertia()
	var a=angular_speed+angle*damp
	var c=cos(freq*dt)
	var s=sin(freq*dt)
	var loss=exp(-damp*dt)
	var prev=angle
	angle=(prev*c+a*(s/freq))*loss
	angular_speed=(a*c-prev*freq*s)*loss-angle*damp
	var rate=34./w.inertia()
	var v=push_speed+rate*push
	push=(push+v*dt)*exp(-rate*dt)
	push_speed=v*exp(-rate*dt)-rate*push
	shake*=exp(-18.*dt/w.inertia())
	var beat=clock*109./w.inertia()
	tremor=Vector3(sin(beat+phase),cos(beat*.81),sin(beat*1.21+phase))*.009*shake
	slide=Vector3(.002*shake*cos(beat),.0018*shake*sin(beat),push*.19)
