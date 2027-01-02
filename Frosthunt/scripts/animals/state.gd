extends RefCounted
var observe=preload("res://scripts/animals/observe.gd").new()
# The compact network pose, tracking and debug overlays share these fields.
var mode="roam"
var head_yaw=0.
var quarry=false
var last_volley=-1
var posture=0
var voice_gap=0.
func eye(d):
	return d.p+d.eye_offset.rotated(Vector3.UP,d.a)
func flat(v):
	return Vector3(v.x,0,v.z).normalized()
