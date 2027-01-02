extends "res://scripts/animals/wounds.gd"
# Skinned species share the same bind-space hit test. Each volume follows
# its own animated bone, including after the body falls or floats.
var labels
var volumes=[]
func volume(i,point,radius):
	volumes.append([null,labels[i],point,radius])

func _init(names,vitals):
	labels=names
	organs=vitals

# Optional additional surfaces attached to a bone, e.g. a sail.
func trace_surfaces(_pose,_p,_ray,_spans):pass

func trace(model,origin,dir,limit):
	var inv=model.global_transform.affine_inverse()
	var p=inv*origin
	var ray=inv.basis*dir
	var pose={animation=model.get_meta("pose",{})}
	for i in labels.size():pose[labels[i]]=model.get_bone_pose(i)
	var spans=[]
	for part in volumes:
		var hit=organ_crossing(part,pose,p,ray)
		if hit.x<INF and hit.y>0.:spans.append([maxf(0.,hit.x),hit.y,part[1]])
	trace_surfaces(pose,p,ray,spans)
	if spans.is_empty():return {}
	spans.sort_custom(func(a,b):return a[0]<b[0])
	if spans[0][0]>limit:return {}
	return {start=spans[0][0],spans=spans,p=p,ray=ray,pose=pose}
