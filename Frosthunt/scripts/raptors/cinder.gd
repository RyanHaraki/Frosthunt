extends Skeleton3D

# The original parts remain available for gait, ragdoll and hit detection.
# Bone order matches the indices in body.res and the columns in joints.res.
const PARTS = ["Core", "ThighL", "ThighR", "ShinL", "ShinR", "Tail", "Skull", "Jaw"]
const POSES = [&"pose0", &"pose1", &"pose2", &"pose3", &"pose4", &"pose5"]
const COATS = {
	0: preload("res://models/raptor/cinder/0.png"),
	4: preload("res://models/raptor/cinder/4.png"),
	6: preload("res://models/raptor/cinder/6.png"),
}

static var body_skin: Skin
static var foot_skin: Skin
static var mouth_mesh: ArrayMesh
static var feet := {}
static var joint_texture: ImageTexture
static var hides := {}

var parts: Array[MeshInstance3D] = []
var mouth := MeshInstance3D.new()
var face: MeshInstance3D
var coat := ShaderMaterial.new()
var eyes := ShaderMaterial.new()
var blink_rng := RandomNumberGenerator.new()
var blink_time: float

func attach(r: Node3D, reserve: int) -> void:
	name = "Cinder"
	r.add_child(self)
	var first := body_skin == null
	if first:
		body_skin = Skin.new()
		joint_texture = ImageTexture.create_from_image(preload("res://models/raptor/cinder/joints.res"))
		foot_skin = Skin.new()
		for i in 2:
			foot_skin.add_bind(i, Transform3D.IDENTITY)
	for i in PARTS.size():
		var part: MeshInstance3D = r.get_node(PARTS[i])
		parts.append(part)
		part.hide()
		add_bone(PARTS[i])
		var rest := part.transform
		# The continuous cheek was sculpted with the jaw partly open.
		if PARTS[i] == "Jaw":
			rest.basis *= Basis(Vector3.RIGHT, -0.36)
		set_bone_rest(i, rest)
		if first:
			body_skin.add_bind(i, rest.affine_inverse())

	coat.shader = preload("res://scripts/raptors/cinder.gdshader")
	coat.set_shader_parameter(&"scales", preload("res://models/raptor/cinder/scales.res"))
	coat.set_shader_parameter(&"joint_delta", joint_texture)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = preload("res://models/raptor/cinder/body.res")
	body.material_override = coat
	body.skin = body_skin
	body.skeleton = ^".."
	add_child(body)
	for side in ["FootL", "FootR"]:
		articulate(r.get_node(side))
	# Keep the rigid jaw for hit tests. Only the teeth and tongue move
	# rigidly with it. The lower lip and cheek are part of the body mesh.
	if first:
		mouth_mesh = ArrayMesh.new()
		var source := parts[7].mesh
		for j in source.get_surface_count():
			var material := source.surface_get_material(j)
			if material.resource_name == "hide":
				continue
			var arrays := source.surface_get_arrays(j)
			if material.resource_name == "tongue":
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var colors := PackedColorArray()
				for k in points.size():
					points[k].x *= 0.78
					points[k].z += 0.035 * smoothstep(0.48, 0.62, -points[k].z)
					points[k].y -= 0.012
					var ridge := smoothstep(0.0, 0.042, absf(points[k].x))
					colors.append(Color("873d40").lerp(Color("c27a73"), ridge))
				arrays[Mesh.ARRAY_VERTEX] = points
				arrays[Mesh.ARRAY_COLOR] = colors
				material = StandardMaterial3D.new()
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = true
				material.albedo_color = Color("a18b88")
				material.roughness = 0.68
			mouth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mouth_mesh.surface_set_material(mouth_mesh.get_surface_count()-1, material)
	mouth.mesh = mouth_mesh
	add_child(mouth)
	apply_coat(reserve)

	face = r.get_node("Face")
	eyes.shader = preload("res://scripts/raptors/cinder_eyes.gdshader")
	eyes.set_shader_parameter(&"lid", Color("523329"))
	eyes.set_shader_parameter(&"gold", Color("f57b19"))
	var pair := MeshInstance3D.new()
	pair.name = "Eyes"
	pair.mesh = preload("res://models/raptor/cinder/eyes.res")
	pair.material_override = eyes
	pair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(pair)
	blink_time = -blink_rng.randf_range(1.4, 4.0)
	sync()

func apply_coat(reserve: int) -> void:
	var hide: StandardMaterial3D = parts[0].mesh.surface_get_material(0)
	var atlas: Texture2D = COATS.get(reserve, hide.albedo_texture)
	coat.set_shader_parameter(&"atlas", atlas)
	if not hides.has(atlas):
		var variant_hide := hide.duplicate() as StandardMaterial3D
		variant_hide.albedo_texture = atlas
		hides[atlas] = variant_hide
	for piece in get_parent().get_children():
		if not piece is MeshInstance3D:
			continue
		for index in piece.mesh.get_surface_count():
			var material: Material = piece.mesh.surface_get_material(index)
			if material == hide or (material and material.resource_name == "hide"):
				piece.set_surface_override_material(index, hides[atlas])

func sync() -> void:
	for i in parts.size():
		var pose := parts[i].transform
		set_bone_pose(i, pose)
		if i < POSES.size():
			coat.set_shader_parameter(POSES[i], pose * body_skin.get_bind_pose(i))
	face.transform = parts[6].transform
	mouth.transform = parts[7].transform
	if not skin_hits.is_empty():IMPACT.upload(coat,skin_hits,self)

func set_dead() -> void:
	set_process(false)
	eyes.set_shader_parameter(&"closed", 0.0)

func _process(dt: float) -> void:
	blink_time += dt
	if blink_time < 0.0:
		return
	var amount := smoothstep(0.0, 0.068, blink_time) * (1.0 - smoothstep(0.096, 0.205, blink_time))
	eyes.set_shader_parameter(&"closed", amount)
	if blink_time >= 0.205:
		blink_time = -blink_rng.randf_range(2.7, 6.4)

func articulate(foot: MeshInstance3D) -> void:
	var flex := Skeleton3D.new()
	flex.name = "Flex"
	flex.add_bone("Metatarsus")
	flex.add_bone("Digits")
	foot.add_child(flex)
	if not feet.has(foot.name):
		feet[foot.name] = weight_digits(foot.mesh)
	foot.mesh = feet[foot.name]
	foot.skin = foot_skin
	foot.skeleton = ^"Flex"

static func weight_digits(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for j in source.get_surface_count():
		var arrays := source.surface_get_arrays(j)
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for vertex in arrays[Mesh.ARRAY_VERTEX]:
			var t := smoothstep(0.14, 0.34, -vertex.z)
			bones.append_array([0, 1, 0, 0])
			weights.append_array([1.0 - t, t, 0.0, 0.0])
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(j, source.surface_get_material(j))
	return result

const IMPACT=preload("res://scripts/impact.gd")
var skin_hits=[]
func set_hits(hits):
	skin_hits.clear()
	var rigid={"ArmL":[],"ArmR":[],"FootL":[],"FootR":[]}
	for hit in hits:
		if rigid.has(hit[0]):rigid[hit[0]].append(hit)
		else:skin_hits.append(hit)
	for label in rigid:
		IMPACT.overlay(get_parent().get_node(label),rigid[label])
	IMPACT.upload(coat,skin_hits,self)
