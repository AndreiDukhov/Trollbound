extends RefCounted

const SMOKE := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const FLAMES := preload("res://view/element_tower/flames.gdshader")
const NOISE := preload("res://view/town_hall/fire/Textures/T_VFX_Noise_03.tga")
static var _flame: BoxMesh
static var _smoke_materials := {}


static func refresh(body: StaticBody3D, health: float, maximum: float) -> void:
	var stage := 0
	if body.visible and health > 0 and health <= maximum * 0.5:
		stage = 2 if health <= maximum * 0.25 else 1
	if stage == body.get_meta("damage_stage", 0):
		return
	body.set_meta("damage_stage", stage)
	var effects := body.get_node_or_null("DamageFX")
	if stage == 0:
		if effects:
			body.remove_child(effects)
			effects.queue_free()
		return
	if effects == null:
		effects = Node3D.new()
		effects.name = "DamageFX"
		body.add_child(effects)
		_attach(effects, body)
	effects.get_node("Flames").visible = stage == 2


static func _attach(effects: Node3D, body: StaticBody3D) -> void:
	var flames := Node3D.new()
	flames.name = "Flames"
	effects.add_child(flames)
	var roof: float = body.get_meta("roof_height")
	var width := float(body.get_meta("definition").size)
	var points: Array[Vector3] = []
	if body.get_meta("kind") == "gate":
		# Use the fixed gate posts so the passage stays clear when the leaves open.
		for socket: String in ["LeftPost", "RightPost"]:
			var post: Node3D = body.get_node(socket)
			points.append(post.position + Vector3.UP * roof * 0.87)
	else:
		points.append(Vector3(-0.12 * width, 0.87 * roof, 0.07 * width))
		if width > 1:
			points.append(Vector3(0.31 * width, roof * 0.46, 0.19 * width))
		if width > 2:
			points.append(Vector3(-0.28 * width, roof * 0.36, -0.29 * width))
	var scale_factor := clampf(0.70 + width * 0.29, 0.95, 1.65)
	for i in points.size():
		var origin := points[i]
		var strength := scale_factor * (1.0 if i == 0 else 0.82)
		var smoke := plume(Color("#39332f"))
		smoke.scale = Vector3.ONE * strength * 2.1
		smoke.position = origin + Vector3.UP * 0.15
		smoke.preprocess = 1.2
		smoke.speed_scale = 1.35
		effects.add_child(smoke)
		_fire(flames, origin, strength)
		_fire(flames, origin + Vector3(0.17, -0.19, 0.13) * strength, strength * 0.72)


static func plume(tint: Color) -> GPUParticles3D:
	var particles := SMOKE.instantiate() as GPUParticles3D
	if not _smoke_materials.has(tint):
		var material := particles.draw_pass_1.material.duplicate() as ShaderMaterial
		material.set_shader_parameter("smoke_tint", tint)
		_smoke_materials[tint] = material
	particles.material_override = _smoke_materials[tint]
	return particles


static func _fire(parent: Node3D, origin: Vector3, strength: float) -> void:
	if not _flame:
		var material := ShaderMaterial.new()
		material.shader = FLAMES
		material.set_shader_parameter("noise_map", NOISE)
		_flame = BoxMesh.new()
		_flame.material = material
	var fire := MeshInstance3D.new()
	fire.mesh = _flame
	fire.position = origin + Vector3.UP * 0.32 * strength
	fire.scale = Vector3(0.82, 1.7, 0.82) * strength
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fire)
