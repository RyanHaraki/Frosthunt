extends RefCounted
# One host-owned state per hunter and weapon. Cool even when stowed.
var heat=0.
var vent=0.
var sounding=false
var started=-1.
var pending=0
var axis=Vector3.ZERO

func cancel():
	sounding=false
	started=-1.
	pending=0

func advance(dt,profile):
	if vent>0.:
		vent=maxf(0.,vent-dt)
		heat=vent/profile.vent_seconds
	else:
		heat=maxf(0.,heat-dt*profile.cooling_rate)

func add_heat(profile,shot):
	heat=minf(1.,heat+shot.heat_per_shot)
	if heat<1.:return false
	vent=profile.vent_seconds
	cancel()
	return true

func follow_up(profile):
	var n=profile.burst_count-pending
	var right=axis.cross(Vector3.UP).normalized()
	var up=right.cross(axis)
	var dx=randf_range(-1.,1.)*profile.burst_scatter*n
	return (axis+up*profile.burst_climb*n+right*dx).normalized()

func resolve(profile,now,available):
	var alternate=profile.charge_profile
	if alternate and started>=0. and now-started+.0001>=profile.charge_seconds and available>=alternate.ammo_cost:
		return alternate
	return profile

func commit(profile,shot,available,dir,continuation):
	if continuation:
		pending-=1
	else:
		axis=dir
		pending=mini(profile.burst_count,int(available/shot.ammo_cost))-1
	if shot.heat_per_shot>0.:add_heat(profile,shot)
	return profile.burst_recovery if profile.burst_count>1 and pending==0 else shot.interval
