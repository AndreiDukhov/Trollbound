extends Node3D

const Details := preload("res://view/scene_details.gd")
const Damage := preload("res://view/building_damage.gd")
const LIFETIME := 5.0
const GRAVITY := 14.0
const STONE := 0
const WOOD := 1
const SLATE := 2

var footprint: Rect2i
var friendly_camp := false
var _pieces: Array = []
var _age := 0.0
var _settled := false


func setup(body: StaticBody3D, area: Rect2i, terrain, quality: int) -> void:
	footprint = area
	friendly_camp = body.get_meta("kind") == "hunter_camp"
	position = body.position
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([area, body.get_meta("kind"), body.get_meta("level")])
	var roof: float = body.get_meta("roof_height")
	var span := Vector2(area.size)
	var count := mini(46, 14 + 4 * area.get_area())
	if quality == 0:
		count = ceili(count * 0.65)
	var wood_first: bool = body.get_meta("kind") in ["gate", "tower", "mill", "wall"] and body.get_meta("level") <= 2
	_foundation(terrain, rng, span, wood_first)
	var pieces := [[], [], []]
	for i in count:
		var material := (WOOD if wood_first else STONE) if i % 2 == 0 else i % 3
		var point := span * Vector2(rng.randf_range(-0.43, 0.43), rng.randf_range(-0.43, 0.43))
		var direction := (point.normalized() + Vector2.from_angle(rng.randf() * TAU) * 0.66).normalized()
		var flying := i % 3 == 0
		var distance := rng.randf_range(0.54, 1.33) if flying else rng.randf_range(0.0, 0.18)
		var landing := point + direction * distance
		var ground: float = terrain.elevation(Vector2(position.x, position.z) + landing) - position.y
		var dims := Vector3(0.35, 0.21, 0.26)
		if material == WOOD:
			dims = Vector3(0.78, 0.105, 0.14)
		elif material == SLATE:
			dims = Vector3(0.32, 0.06, 0.24)
		dims *= rng.randf_range(0.56, 1.28)
		var y := ground + dims.y * 0.46 + (0.0 if flying else rng.randf() * 0.12)
		var start := Vector3(point.x, maxf(0.05, y) + roof * rng.randf_range(0.18, 0.84), point.y)
		var end := Vector3(landing.x, y, landing.y)
		var upward := rng.randf_range(1.6, 3.75) if flying else rng.randf_range(-1.25, 0.35)
		var duration := (upward + sqrt(upward * upward + 2.0 * GRAVITY * (start.y - y))) / GRAVITY
		var rotation := Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.28, 0.28))
		var spin := Vector3(rng.randf_range(-4, 4), rng.randf_range(-3, 3), rng.randf_range(-6, 6))
		var chunk := {"slot":pieces[material].size(), "material":material, "start":start, "end":end,
			"duration":duration, "rotation":rotation, "spin":spin, "size":dims, "bounce":0.1 if flying else 0.035}
		pieces[material].append(_pose(chunk, 0.0))
		_pieces.append(chunk)
	var batches := []
	var colors := [Color("#8d8174"), Color("#593621"), Color("#434047")]
	for i in 3:
		batches.append(Details.batch_blocks(self, pieces[i], i, colors[i]))
	for chunk: Dictionary in _pieces:
		chunk.batch = batches[chunk.material]
	var dust := Damage.plume(Color("#bd9a79"))
	dust.one_shot = true
	dust.lifetime = 1.05
	dust.preprocess = 0.0
	dust.explosiveness = 0.91
	dust.scale = Vector3.ONE * clampf(span.length(), 1.5, 3.0)
	var puff := dust.process_material.duplicate() as ParticleProcessMaterial
	puff.spread = 78.0
	puff.initial_velocity_max = 0.7
	puff.emission_sphere_radius = 0.22
	dust.process_material = puff
	add_child(dust)


func _foundation(terrain, rng: RandomNumberGenerator, span: Vector2, wood_first: bool) -> void:
	# Broken courses follow the original footprint, including long, rotated gates.
	var stone := []
	var timber := []
	var along := Vector2.RIGHT if span.x >= span.y else Vector2.DOWN
	var across := along.orthogonal()
	var width := maxf(span.x, span.y)
	var depth := minf(span.x, span.y)
	var segments := ceili(width / 0.45)
	var yaw := -along.angle()
	for side: int in [-1, 1]:
		for i in segments:
			var offset := along * ((i + 0.5) / segments - 0.5) * width + across * (side * depth * 0.38)
			var floor_y: float = terrain.elevation(Vector2(position.x, position.z) + offset) - position.y
			var base := Vector3(offset.x, floor_y, offset.y)
			var corner := i == 0 or i == segments - 1
			if not corner and rng.randf() < 0.38:
				continue
			var courses := 2 if not wood_first and corner and rng.randf() < 0.7 else 1
			for j in courses:
				var skew := Vector3(rng.randf_range(-0.15, 0.15), yaw + rng.randf_range(-0.12, 0.12), 0.06)
				var size := Vector3(width / segments * 0.95, 0.17, 0.2)
				stone.append(Transform3D(Basis.from_euler(skew).scaled_local(size), base + Vector3.UP * (0.06 + j * 0.16)))
			if corner and (wood_first or side < 0):
				var height := rng.randf_range(0.31, 0.68)
				var lean := Basis.from_euler(Vector3(0.26 * side, yaw, rng.randf_range(-0.34, 0.34)))
				timber.append(Transform3D(lean.scaled_local(Vector3(0.13, height, 0.14)), base + Vector3.UP * (height * 0.5 + 0.09)))
	Details.batch_blocks(self, stone, STONE, Color("#6a5a51"))
	Details.batch_blocks(self, timber, WOOD, Color("#36211c"))


# A parabolic arc ends on the sampled terrain. No physics bodies or path blockers.
func _pose(piece: Dictionary, age: float) -> Transform3D:
	var time: float = piece.duration
	var t := minf(1.0, age / time)
	var center: Vector3 = piece.start.lerp(piece.end, t)
	center.y += 0.5 * GRAVITY * time * time * t * (1.0 - t)
	var bounce := clampf((age - time) / 0.21, 0.0, 1.0)
	center.y += 4.0 * bounce * (1.0 - bounce) * piece.bounce
	var angle: Vector3 = piece.rotation + piece.spin * (1.0 - t) * time
	return Transform3D(Basis.from_euler(angle).scaled_local(piece.size), center)


func advance(delta: float) -> bool:
	_age += delta
	if _age >= LIFETIME:
		return false
	if not _settled:
		_settled = true
		for piece: Dictionary in _pieces:
			piece.batch.set_instance_transform(piece.slot, _pose(piece, _age))
			if _age < piece.duration + 0.21:
				_settled = false
		if _settled:
			_pieces.clear()
	if _age > LIFETIME - 0.7:
		var fade := smoothstep(LIFETIME - 0.7, LIFETIME, _age)
		for child in get_children():
			if child is MultiMeshInstance3D:
				child.transparency = fade
	return true
