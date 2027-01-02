@abstract
extends "res://scripts/animals/species.gd"

# Bind-space rigs share impact marks, inspection, live snapshots and the
# settled bone transforms. The species only supplies its animation inputs.
const Impact=preload("res://scripts/impact.gd")

@abstract func apply_pose(r,pose)
func impact_joint(label):
	return anatomy.BONES.find(label)

func landmarks(r):
	return [center(r),r.head.global_position]
func center(r):
	return r.global_transform*(r.body_frame*r.CENTER)
func marks(r,hits):
	r.set_meta("hits",hits)
	upload(r,hits)
func upload(r,hits):
	var mapped=[]
	for hit in hits:
		var joint=impact_joint(hit[0])
		if joint>=0:mapped.append([r.get_bone_name(joint),hit[1],hit[2],hit[3]])
	Impact.upload(r.coat,mapped,r)

func capture(r):
	if not r.has_meta("ragdoll"):return r.get_meta("pose",{})
	var bones=[]
	for i in r.get_bone_count():bones.append(r.get_bone_pose(i))
	return {bones=bones}

func restore(r,pose):
	if pose.has("bones"):
		for i in pose.bones.size():r.set_bone_pose(i,pose.bones[i])
		r.set_meta("ragdoll",true)
		r.hide_mesh.extra_cull_margin=16.
		r.body_frame=pose.bones[0]
		r.head.transform=pose.bones[3].translated_local(r.HEAD)
	else:
		r.set_meta("pose",pose)
		apply_pose(r,pose)
	if r.has_meta("hits"):upload(r,r.get_meta("hits"))

func update_body(body,_dt):
	if body.rag.is_physics_processing() and body.marks:upload(body.model,body.marks)
