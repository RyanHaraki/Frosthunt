extends RefCounted
# Keep the most recent volley plus earlier hits. Match the shader array size.
const LIMIT=12
const OVERLAY=preload("res://scripts/impact.gdshader")

static func bullet_radius(profile):
	return .053 if profile.projectiles>1 else clampf(.076+profile.projectile_grams*.001,.076,.116)

static func capture(path,w,profile):
	var label=path.spans[0][2]
	var inv=path.pose[label].affine_inverse()
	var point=inv*w.entry
	var axis=(inv.basis*path.ray).normalized()
	if path.has("organs"):
		# Convert the hunter hit volumes to offsets from the rig's joints.
		var side=-1. if label.ends_with("L") else 1.
		if label=="Core":label="Spine"
		elif label=="Skull":
			label="Head"
			point+=Vector3(0,.086,-.038)
		elif label.begins_with("Arm"):
			point-=Vector3(side*.215,.355,0)
			if point.y<-.30:
				label="Fore"+label.right(1)
				point.y+=.30
		else:
			var low=path.pose.Core.origin.y<.8
			var thigh=label.begins_with("Thigh")
			if low:
				var center=Vector3(side*.12,.41,-.064) if thigh else Vector3(side*.12,.206,-.127)
				var rot=Basis(Vector3.RIGHT,1.35 if thigh else -.52)
				point=rot.inverse()*(point-center)+Vector3.DOWN*.21
				axis=rot.inverse()*axis
			else:point-=Vector3(side*.103,.905 if thigh else .485,0)
	var radius=bullet_radius(profile)
	if w.has("burn_radius"):radius=-w.burn_radius
	return [label,point,axis,radius]

static func recent(wounds):
	var hits=[]
	for i in range(maxi(0,wounds.size()-LIMIT),wounds.size()):
		if wounds[i].has("mark"):hits.append(wounds[i].mark)
	return hits

static func overlay(mesh,hits,rig=null):
	if hits.is_empty():
		if mesh.material_overlay is ShaderMaterial and mesh.material_overlay.shader==OVERLAY:
			mesh.material_overlay=null
		return
	if not mesh.material_overlay:
		var mat=ShaderMaterial.new()
		mat.shader=OVERLAY
		mesh.material_overlay=mat
	upload(mesh.material_overlay,hits,rig)

static func upload(mat,hits,rig=null):
	mat.set_shader_parameter("mark_count",hits.size())
	if hits.is_empty():return
	var points=PackedVector4Array()
	var axes=PackedVector3Array()
	var tangents=PackedVector3Array()
	points.resize(LIMIT)
	axes.resize(LIMIT)
	tangents.resize(LIMIT)
	for i in hits.size():
		var hit=hits[i]
		var t=Transform3D.IDENTITY
		if rig:t=rig.get_bone_global_pose(rig.find_bone(hit[0]))
		var p=t*hit[1]
		points[i]=Vector4(p.x,p.y,p.z,hit[3])
		axes[i]=(t.basis*hit[2]).normalized()
		var ref=Vector3.RIGHT if absf(hit[2].y)>.94 else Vector3.UP
		tangents[i]=(t.basis*hit[2].cross(ref)).normalized()
	mat.set_shader_parameter("marks",points)
	mat.set_shader_parameter("axes",axes)
	mat.set_shader_parameter("tangents",tangents)
