extends Node3D

const Details := preload("res://view/scene_details.gd")
const STONE := 0
const WOOD := 1
const IRON := 4

var area: Rect2i
var _label := Label3D.new()
var _stages: Array = []
var _height: float


func setup(footprint: Rect2i) -> void:
	area = footprint
	var width := float(maxi(area.size.x, area.size.y))
	var depth := float(mini(area.size.x, area.size.y))
	if area.size.y > area.size.x:
		rotation.y = PI / 2.0
	_height = 1.05 + minf(width, 3.0) * 0.26
	var span := width * 0.44
	var edge := depth * 0.43
	var bays := maxi(1, ceili(width / 1.65))
	var step_x := span * 2.0 / bays
	var feet := []
	var uprights := []
	var collars := []
	var braces := []
	var joists := []
	var deck := []
	var rails := []
	var stones := []
	var ladder := []
	for side: int in [-1, 1]:
		var z := edge * side
		for i in bays + 1:
			var foot := Vector3(-span + step_x * i, 0, z)
			feet.append(_box(foot + Vector3.UP * 0.09, Vector3(0.18, 0.18, 0.18)))
			uprights.append(_box(foot + Vector3.UP * _height * 0.5, Vector3(0.09, _height, 0.09)))
			for y: float in [0.17, _height * 0.68, _height - 0.09]:
				collars.append(_box(foot + Vector3.UP * y, Vector3(0.117, 0.072, 0.117)))
			if i < bays:
				var a := foot + Vector3(0, 0.15, side * 0.065)
				var b := a + Vector3(step_x, 0, 0)
				var rise := Vector3.UP * (_height * 0.68 - 0.15)
				braces.append(_beam(a, b + rise, 0.065))
				braces.append(_beam(b, a + rise, 0.065))
		joists.append(_box(Vector3(0, _height * 0.68, z), Vector3(width, 0.105, 0.11)))
		rails.append(_box(Vector3(0, _height - 0.09, z), Vector3(width, 0.075, 0.075)))
		for i in 2:
			deck.append(_box(Vector3(0, _height * 0.68 + 0.08, z - side * (0.03 + 0.147 * i)), Vector3(width, 0.065, 0.14)))
	for i in bays + 1:
		joists.append(_box(Vector3(-span + step_x * i, _height * 0.63, 0), Vector3(0.085, 0.10, depth)))
	var blocks := ceili(width / 0.44)
	for row in 3:
		for side: int in [-1, 1]:
			for i in blocks:
				var x := span * 1.65 * ((i + 0.5) / blocks - 0.5)
				stones.append(_box(Vector3(x, 0.08 + 0.16 * row, side * edge * 0.65),
					Vector3(1.6 * span / blocks, 0.157, 0.18)))
	var start := Vector3(-span * 0.47, 0.02, edge + 0.34)
	var top := start + Vector3(0, _height * 0.84, -0.29)
	for side: int in [-1, 1]:
		var offset := Vector3.RIGHT * side * 0.15
		ladder.append(_beam(start + offset, top + offset, 0.045))
	for i in 6:
		ladder.append(_box(start.lerp(top, (i + 0.5) / 6.0), Vector3(0.33, 0.046, 0.048)))
	Details.batch_blocks(self, feet, STONE, Color("#b49877"))
	_stage(stones, STONE, Color("#98897b"), 0.01, 0.69)
	_stage(uprights, WOOD, Color("#a67443"), 0.03, 0.28)
	_stage(braces, WOOD, Color("#e0a961"), 0.20, 0.47)
	_stage(joists, WOOD, Color("#81472a"), 0.37, 0.56)
	_stage(collars, IRON, Color("#4b4240"), 0.43, 0.68)
	_stage(deck, WOOD, Color("#d69556"), 0.53, 0.71)
	_stage(rails, WOOD, Color("#bd8044"), 0.67, 0.77)
	_stage(ladder, WOOD, Color("#efbb75"), 0.72, 0.94)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = _height + 0.48
	_label.font_size = 34
	_label.outline_size = 9
	_label.modulate = Color("#ffe0a3")
	add_child(_label)
	sample(0.0)


func _box(center: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), center)


func _beam(a: Vector3, b: Vector3, width: float) -> Transform3D:
	var along := Basis(Quaternion(Vector3.RIGHT, (b - a).normalized()))
	return Transform3D(along.scaled_local(Vector3(a.distance_to(b), width, width)), (a + b) * 0.5)


func _stage(parts: Array, surface: int, tint: Color, start: float, end: float) -> void:
	var batch := Details.batch_blocks(self, parts, surface, tint)
	_stages.append([batch, start, end])


func sample(progress: float) -> void:
	_label.text = "%d%%" % roundi(progress * 100) if progress > 0 else tr("В пути")
	for stage: Array in _stages:
		var batch: MultiMesh = stage[0]
		var phase := clampf(inverse_lerp(stage[1], stage[2], progress), 0.0, 1.0)
		batch.visible_instance_count = ceili(batch.instance_count * phase)
