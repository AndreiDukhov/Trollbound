extends Node3D

const ICE_SHARDS := 7

var _embers: Node3D
var _venom: Node3D
var _ice: Node3D
var _sphere: MeshInstance3D
var _aura: ShaderMaterial
var _orbits: Array[MeshInstance3D] = []


func _ready() -> void:
	var spark := CylinderMesh.new()
	spark.top_radius = 0.0
	spark.bottom_radius = 0.5
	spark.height = 1.0
	spark.radial_segments = 5
	_embers = _make_layer(spark, Color("#ff6429"), Color("#ffd28a"), 12)
	var bubble := SphereMesh.new()
	bubble.radius = 0.5
	bubble.height = 1.0
	bubble.radial_segments = 8
	bubble.rings = 4
	_venom = _make_layer(bubble, Color("#68af37"), Color("#bbeb70"), 9)
	_ice = _make_layer(spark, Color("#71bded"), Color("#d9f5ff"), ICE_SHARDS)
	var ring := TorusMesh.new()
	ring.outer_radius = 0.86
	ring.inner_radius = 0.80
	ring.rings = 5
	ring.ring_segments = 28
	_add_mark(_ice, ring, _material(Color("#8ed7fa"))).position.y = 0.17
	var shell := SphereMesh.new()
	shell.radius = 1.83
	shell.height = 3.66
	_aura = ShaderMaterial.new()
	_aura.shader = preload("res://view/recall.gdshader")
	_sphere = _add_mark(self, shell, _aura)
	_sphere.position.y = 1.15
	_sphere.hide()
	var orbit := TorusMesh.new()
	orbit.outer_radius = 1.88
	orbit.inner_radius = 1.842
	orbit.rings = 64
	orbit.ring_segments = 8
	for color: Color in [Color("#8cf7ff"), Color("#cea7ff")]:
		_orbits.append(_add_mark(_sphere, orbit, _material(color)))


func show_recall(progress: float) -> void:
	_sphere.visible = progress >= 0.0
	if not _sphere.visible:
		return
	_aura.set_shader_parameter("progress", progress)
	_sphere.scale = Vector3.ONE * (0.8 + 0.2 * smoothstep(0.0, 0.1, progress) + 0.035 * sin(progress * TAU * 3))
	_orbits[0].rotation = Vector3(0.66, TAU * progress, 0)
	_orbits[1].rotation = Vector3(-0.88, -TAU * progress, 0)


func refresh(burning: bool, poisoned: bool, slowed: bool, seconds: float) -> void:
	_embers.visible = burning
	_venom.visible = poisoned
	_ice.visible = slowed
	if burning:
		for i: int in range(_embers.get_child_count()):
			var ember: MeshInstance3D = _embers.get_child(i)
			var age := fposmod(seconds * 1.3 + i * 0.618, 1.0)
			var angle := i * 2.4 + age * 0.5
			var radius := (0.29 + float(i % 3) * 0.13) * (1.0 - age * 0.38)
			ember.position = Vector3(cos(angle) * radius, 0.42 + age * 1.85, sin(angle) * radius)
			var fade := sin(age * PI)
			ember.scale = Vector3(0.15, 0.48, 0.16) * maxf(0.02, fade)
			ember.rotation.z = sin(angle + seconds) * 0.20
	if poisoned:
		for i: int in range(_venom.get_child_count()):
			var bubble: MeshInstance3D = _venom.get_child(i)
			var age := fposmod(seconds * 0.64 + i * 0.61, 1.0)
			var angle := i * 2.4 - seconds * 1.55
			var radius := 0.69 + age * 0.26
			bubble.position = Vector3(cos(angle) * radius, 0.48 + age * 1.05, sin(angle) * radius)
			bubble.scale = Vector3.ONE * (0.25 * sin(age * PI) + 0.02)
	if slowed:
		for i: int in range(ICE_SHARDS):
			var shard: MeshInstance3D = _ice.get_child(i)
			var angle := i * TAU / ICE_SHARDS + seconds * 0.72
			shard.position = Vector3(cos(angle) * 0.77, 0.29 + sin(angle * 2.0) * 0.09, sin(angle) * 0.77)
			shard.rotation = Vector3(0.27, -angle, 0.32)
			shard.scale = Vector3(0.17, 0.39, 0.17)


func _make_layer(mesh: Mesh, color: Color, accent: Color, count: int) -> Node3D:
	var layer := Node3D.new()
	add_child(layer)
	layer.hide()
	var first := _material(color)
	var second := _material(accent)
	for index: int in range(count):
		_add_mark(layer, mesh, first if index % 3 != 0 else second)
	return layer


func _add_mark(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	mark.mesh = mesh
	mark.material_override = material
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	return mark


func _material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return result
