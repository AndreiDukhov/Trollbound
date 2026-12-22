extends RefCounted

# The frame and both faces of one leaf are baked offline. All gates share the same resources.
const FRAMES := [
	preload("res://view/gates/frame_01.res"),
	preload("res://view/gates/frame_02.res"),
	preload("res://view/gates/frame_03.res"),
	preload("res://view/gates/frame_04.res"),
	preload("res://view/gates/frame_05.res"),
	preload("res://view/gates/frame_06.res"),
	preload("res://view/gates/frame_07.res"),
	preload("res://view/gates/frame_08.res"),
	preload("res://view/gates/frame_09.res"),
	preload("res://view/gates/frame_10.res"),
	preload("res://view/gates/frame_11.res"),
	preload("res://view/gates/frame_12.res"),
	preload("res://view/gates/frame_13.res"),
	preload("res://view/gates/frame_14.res"),
	preload("res://view/gates/frame_15.res"),
]
const LEAVES := [
	preload("res://view/gates/leaf_01.res"),
	preload("res://view/gates/leaf_02.res"),
	preload("res://view/gates/leaf_03.res"),
	preload("res://view/gates/leaf_04.res"),
	preload("res://view/gates/leaf_05.res"),
	preload("res://view/gates/leaf_06.res"),
	preload("res://view/gates/leaf_07.res"),
	preload("res://view/gates/leaf_08.res"),
	preload("res://view/gates/leaf_09.res"),
	preload("res://view/gates/leaf_10.res"),
	preload("res://view/gates/leaf_11.res"),
	preload("res://view/gates/leaf_12.res"),
	preload("res://view/gates/leaf_13.res"),
	preload("res://view/gates/leaf_14.res"),
	preload("res://view/gates/leaf_15.res"),
]
const FINISH := preload("res://view/gates/finish.gdshader")
const FLAMES := preload("res://view/element_tower/flames.gdshader")
const AURA := preload("res://view/gates/aura.gdshader")
const NOISE := preload("res://view/town_hall/fire/Textures/T_VFX_Noise_03.tga")
static var _finish: ShaderMaterial
static var _fire: BoxMesh
static var _aura: QuadMesh


static func assemble(body: StaticBody3D, width: float, tint: Color, level: int) -> void:
	var frame: ArrayMesh = FRAMES[level-1]
	var leaf: ArrayMesh = LEAVES[level-1]
	var scale := width / 6.0
	var hinge_z := float(frame.get_meta("hinge")) * scale
	var post_z := float(frame.get_meta("post")) * scale
	var eave := float(frame.get_meta("eave")) * scale
	var height := float(frame.get_meta("peak")) * scale
	body.set_meta("gate_top", frame.get_aabb().end.y * scale)
	_mount(body, frame, scale, tint, PI/2.0)
	if level in [5, 6] or level >= 8:
		# The arch remains selectable above the open passage.
		for section in range(-1, 2):
			var top := height + (0.25 if section == 0 else 0.0) * scale
			_pick(body, Vector3(0, top, section*hinge_z*2.0/3.0),
				Vector3(0.54*scale, 0.47*scale, hinge_z*2.0/3.0))
	var leaves: Array[Node3D] = []
	var shapes: Array[CollisionShape3D] = []
	for side: int in [-1, 1]:
		var post := Node3D.new()
		post.name = "LeftPost" if side < 0 else "RightPost"
		post.position.z = side * post_z
		body.add_child(post)
		var breadth := (0.53 if level<3 else 1.10) * scale
		_pick(body, post.position + Vector3.UP*eave*0.5, Vector3(breadth, eave, breadth))
		if level>=9:
			var center := Vector3.UP * (eave - 0.48 * scale)
			if level<=11:
				_flame(post, center, scale)
			_halo(post, center, scale, level>=12)
		var hinge := Node3D.new()
		hinge.name = "LeftHinge" if side < 0 else "RightHinge"
		hinge.position.z = side * hinge_z
		body.add_child(hinge)
		_mount(hinge, leaf, scale, tint, -side*PI/2.0)
		var offset := Vector3(0, height*0.5, -side*hinge_z*0.5)
		var shape := _pick(body, hinge.position+offset, Vector3(0.39*scale, height, hinge_z))
		shape.set_meta("hinge_offset", offset)
		leaves.append(hinge)
		shapes.append(shape)
	if level>=13:
		for f: int in [-1,1]:
			_halo(body, Vector3(f*0.65*scale, height+0.253*scale, 0), scale*0.7, true)
	body.set_meta("gate_leaves", leaves)
	body.set_meta("gate_pick_shapes", shapes)


static func _mount(parent: Node3D, mesh: ArrayMesh, scale: float, tint: Color, yaw: float) -> void:
	if not _finish:
		_finish = ShaderMaterial.new()
		_finish.shader = FINISH
		_finish.set_shader_parameter("timber", preload("res://view/art/timber.jpg"))
		_finish.set_shader_parameter("rock", preload("res://view/art/ashlar.jpg"))
		_finish.set_shader_parameter("iron", preload("res://view/art/iron.jpg"))
		_finish.set_shader_parameter("noise_map", NOISE)
	var model := MeshInstance3D.new()
	model.name = "Ironwork"
	model.mesh = mesh
	model.rotation.y = yaw
	model.scale = Vector3.ONE * scale
	model.material_override = _finish
	model.set_instance_shader_parameter("team", tint)
	parent.add_child(model)


static func _pick(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = center
	body.add_child(collider)
	return collider


static func _flame(parent: Node3D, center: Vector3, scale: float) -> void:
	if not _fire:
		var mat := ShaderMaterial.new()
		mat.shader = FLAMES
		mat.set_shader_parameter("noise_map", NOISE)
		_fire = BoxMesh.new()
		_fire.material = mat
	var fire := MeshInstance3D.new()
	fire.name = "ForgeFire"
	fire.set_meta("gate_effect", true)
	fire.mesh = _fire
	fire.scale = Vector3(0.94,1.06,0.94) * scale
	fire.position = center + Vector3.UP*0.151*scale
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.set_instance_shader_parameter("pulse", 0.20)
	parent.add_child(fire)


static func _halo(parent: Node3D, center: Vector3, scale: float, magic: bool) -> void:
	if not _aura:
		var mat := ShaderMaterial.new()
		mat.shader = AURA
		_aura = QuadMesh.new()
		_aura.material = mat
	var aura := MeshInstance3D.new()
	aura.name = "Aether" if magic else "Embers"
	aura.set_meta("gate_effect", true)
	aura.mesh = _aura
	aura.position = center
	aura.scale = Vector3.ONE*scale*1.93
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.set_instance_shader_parameter("magic", float(magic))
	parent.add_child(aura)

