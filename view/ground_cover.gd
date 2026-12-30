extends RefCounted

const Terrain := preload("res://simulation/terrain.gd")
const FOLIAGE_SHADER := preload("res://view/ground_cover.gdshader")
const Understory := preload("res://view/understory_models.gd")
const Deadwood := preload("res://view/deadwood.gd")
const MeadowLife := preload("res://view/meadow_life.gd")
const Plant := Understory.Plant
const SECTION := 24
const MASK_RESOLUTION := 3


static func populate(parent: Node3D, terrain: Terrain, size: int, outpost: Vector2, biome: String, trails: Image, rock_material: ShaderMaterial, fog: ImageTexture) -> Array[ShaderMaterial]:
	var foliage := ShaderMaterial.new()
	foliage.shader = FOLIAGE_SHADER
	foliage.set_shader_parameter("alpine", biome == "alpine")
	foliage.set_shader_parameter("wood", preload("res://view/art/timber.jpg"))
	var life := ShaderMaterial.new()
	life.shader = preload("res://view/meadow_life.gdshader")
	for material: ShaderMaterial in [foliage, life]:
		material.set_shader_parameter("hunter_fog", fog)
		material.set_shader_parameter("board_size", float(size))
	var details := [Deadwood.new().build(false, foliage), Deadwood.new().build(true, foliage),
		MeadowLife.butterfly(life), MeadowLife.fireflies(life)]
	var decor_rng := RandomNumberGenerator.new()
	decor_rng.seed = terrain.map_seed ^ 0xd4e7
	var meshes: Array[Mesh] = []
	for kind: int in Plant.values():
		meshes.append(Understory.new().build(kind, biome, foliage))
	var shade := Image.create_empty(size * MASK_RESOLUTION, size * MASK_RESOLUTION, false, Image.FORMAT_R8)
	var woodland := {}
	for tree: Vector2i in terrain.tree_cells:
		for y in range(-1, 2):
			for x in range(-1, 2):
				woodland[tree + Vector2i(x, y)] = true
	for tree: Vector2i in terrain.tree_cells:
		woodland[tree] = false
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.map_seed ^ 0x651acd
	var rock_meshes: Array[Mesh] = []
	for i in range(3):
		rock_meshes.append(_outcrop(rock_material, rng))
	var patch := FastNoiseLite.new()
	patch.seed = int(rng.randi())
	patch.frequency = 0.13
	var access := {}
	for site: Dictionary in terrain.sites:
		var approach: Rect2i = site["ramp"].grow(2)
		for y in range(approach.position.y, approach.end.y):
			for x in range(approach.position.x, approach.end.x):
				access[Vector2i(x, y)] = true
	for z in range(0, size, SECTION):
		for x in range(0, size, SECTION):
			var plants := [[], [], [], []]
			var decor := [[], [], [], []]
			var stones: Array = [[], [], []]
			for y in range(z, mini(z + SECTION, size)):
				for col in range(x, mini(x + SECTION, size)):
					var cell := Vector2i(col, y)
					if access.has(cell):
						continue
					var p := Vector2(cell) + Vector2(rng.randf_range(0.12, 0.88), rng.randf_range(0.12, 0.88))
					if p.distance_squared_to(outpost) < 33.0:
						continue
					if terrain.cliffs.has(cell):
						if rng.randf() < 0.29:
							_place_rocks(terrain, p, stones, rng)
						continue
					var trail := trails.get_pixelv(cell).r
					if trail > 0.58:
						continue
					var sheltered := woodland.has(cell)
					var growth := smoothstep(-0.45, 0.55, patch.get_noise_2dv(p))
					if sheltered:
						growth = maxf(growth, 0.82)
					var density := (0.045 + growth * 0.78) * (1.0 - trail)
					if biome == "alpine":
						density *= 0.58
					if rng.randf() > density:
						continue
					var h := terrain.elevation(p)
					if h > 0.35 and h < terrain.height - 0.28:
						continue
					var kind := Plant.GRASS
					if trail < 0.24 and growth > 0.42:
						var roll := rng.randf()
						if roll < (0.26 if sheltered else 0.10):
							kind = Plant.SHRUB
						elif roll < (0.49 if sheltered else 0.24) and biome == "woodland":
							kind = Plant.BRACKEN
						elif roll > (0.71 if biome == "moor" else 0.87):
							kind = Plant.BLOOM
					if trail < 0.18 and growth > 0.43 and woodland.get(cell, true) and decor_rng.randf() < (0.12 if sheltered else 0.012):
						_place_wood(decor, terrain, trails, access, woodland, p, h, decor_rng)
						_shade_roots(shade, p, 0.85)
					elif biome != "alpine":
						if kind == Plant.BLOOM and decor_rng.randf() < 0.29:
							decor[2].append(Transform3D(Basis.IDENTITY, Vector3(p.x, h, p.y)))
						elif kind in [Plant.SHRUB, Plant.BRACKEN] and decor_rng.randf() < (0.17 if sheltered else 0.038):
							decor[3].append(Transform3D(Basis.IDENTITY, Vector3(p.x, h, p.y)))
					var width := rng.randf_range(0.57, 1.24)
					_scatter(plants[kind], p, h, width, rng)
					_shade_roots(shade, p, 0.42 if kind == Plant.GRASS else 0.92)
					# Short satellite tufts break the grid and soften the edges of bushes.
					if growth > 0.53 and trail < 0.24:
						for i in rng.randi_range(1, 3):
							var offset := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.24, 0.51)
							var q := p + offset
							var other := Vector2i(q.floor())
							if not Rect2i(Vector2i.ZERO, trails.get_size()).has_point(other) or access.has(other):
								continue
							if terrain.cliffs.has(other) or trails.get_pixelv(other).r > 0.42:
								continue
							var ground := terrain.elevation(q)
							if absf(ground - h) < 0.12:
								_scatter(plants[Plant.GRASS], q, ground, rng.randf_range(0.44, 0.78), rng)
			for kind in meshes.size():
				_batch(parent, meshes[kind], plants[kind], kind == Plant.SHRUB)
			for i in range(rock_meshes.size()):
				_batch(parent, rock_meshes[i], stones[i], true)
			for i in details.size():
				_batch(parent, details[i], decor[i], i < 2, 1.2 if i >= 2 else 0.0)
	rock_material.set_shader_parameter("ground_cover", ImageTexture.create_from_image(shade))
	return [foliage, life]


static func _place_wood(decor: Array, terrain: Terrain, trails: Image, access: Dictionary, woodland: Dictionary, p: Vector2, h: float, rng: RandomNumberGenerator) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * rng.randf_range(0.69, 1.05))
	var stump := rng.randf() < 0.54
	if not stump:
		for end: float in [-0.78, 0.78]:
			var q := p + Vector2(basis.x.x, basis.x.z) * end
			var cell := Vector2i(q.floor())
			if not Rect2i(Vector2i.ZERO, trails.get_size()).has_point(cell) or access.has(cell) or not woodland.get(cell, true) or trails.get_pixelv(cell).r > 0.35 or absf(terrain.elevation(q) - h) > 0.09:
				stump = true
				break
	decor[int(stump)].append(Transform3D(basis, Vector3(p.x, h - 0.01, p.y)))


static func _scatter(batch: Array, p: Vector2, h: float, width: float, rng: RandomNumberGenerator) -> void:
	var scale := Vector3(width, width * rng.randf_range(0.73, 1.09), width * rng.randf_range(0.74, 1.18))
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(scale)
	batch.append(Transform3D(basis, Vector3(p.x, h - 0.024, p.y)))


static func _shade_roots(mask: Image, point: Vector2, density: float) -> void:
	var center := point * MASK_RESOLUTION - Vector2.ONE * 0.5
	var corner := Vector2i(center.floor())
	for y in range(corner.y - 1, corner.y + 3):
		for x in range(corner.x - 1, corner.x + 3):
			if x < 0 or y < 0 or x >= mask.get_width() or y >= mask.get_height():
				continue
			var weight := 1.0 - smoothstep(0.0, 3.8, center.distance_squared_to(Vector2(x, y)))
			if weight * density > mask.get_pixel(x, y).r:
				mask.set_pixel(x, y, Color(weight * density, 0.0, 0.0))


static func _place_rocks(terrain: Terrain, point: Vector2, stones: Array, rng: RandomNumberGenerator) -> void:
	var dx := terrain.elevation(point - Vector2.RIGHT * 0.4) - terrain.elevation(point + Vector2.RIGHT * 0.4)
	var dz := terrain.elevation(point - Vector2.DOWN * 0.4) - terrain.elevation(point + Vector2.DOWN * 0.4)
	var down := Vector2(dx, dz)
	if down.length_squared() < 0.10:
		return
	down = down.normalized()
	var along := Vector2(down.y, -down.x)
	var yaw := atan2(down.x, down.y)
	# Follow the bedding into the slope. The backs of both slabs stay buried.
	var shelf := point - down * 0.06
	var level := terrain.elevation(shelf)
	var width := rng.randf_range(0.73, 1.36)
	var depth := rng.randf_range(0.39, 0.64)
	var cut := Basis(Vector3.UP, yaw + rng.randf_range(-0.15, 0.15)) * Basis(Vector3.BACK, rng.randf_range(-0.23, 0.17))
	var scale := Vector3(width, rng.randf_range(0.48, 0.85), depth)
	stones[rng.randi_range(0, 2)].append(Transform3D(cut.scaled_local(scale), Vector3(shelf.x, level - 0.12, shelf.y)))
	var split := shelf + along * width * rng.randf_range(-0.64, 0.64) + down * 0.18
	var split_y := minf(terrain.elevation(split), level - 0.30)
	var shard := cut.scaled_local(scale * Vector3(0.78, 0.67, 0.92))
	stones[rng.randi_range(0, 2)].append(Transform3D(shard, Vector3(split.x, split_y, split.y)))
	var foot := shelf
	for i in 6:
		foot += down * 0.26
		if terrain.elevation(foot) < 0.34:
			break
	for i in range(rng.randi_range(1, 3)):
		var toe := foot + down * rng.randf_range(0.03, 0.42) + along * rng.randf_range(-0.64, 0.64)
		var floor_y := terrain.elevation(toe)
		if floor_y > 0.41:
			continue
		var radius := rng.randf_range(0.11, 0.39)
		var tilt := Basis(Vector3.UP, yaw + rng.randf_range(-1.0, 1.0)) * Basis(Vector3.RIGHT, rng.randf_range(-0.24, 0.24))
		tilt = tilt.scaled_local(Vector3(radius, radius * 0.62, radius * 0.77))
		stones[rng.randi_range(0, 2)].append(Transform3D(tilt, Vector3(toe.x, floor_y - 0.03, toe.y)))


static func _batch(parent: Node3D, mesh: Mesh, transforms: Array, cast_shadow: bool, margin := 0.0) -> void:
	if transforms.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for i in range(transforms.size()):
		instances.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	node.extra_cull_margin = margin
	if not cast_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _outcrop(material: ShaderMaterial, rng: RandomNumberGenerator) -> ArrayMesh:
	const SIDES := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rings: Array[PackedVector3Array] = []
	var outline := PackedVector2Array()
	for i in range(SIDES):
		var angle := (i + rng.randf_range(-0.22, 0.22)) * TAU / SIDES
		outline.append(Vector2(cos(angle), sin(angle)) * rng.randf_range(0.82, 1.12))
	# Tilted, chipped bedding planes stay aligned across adjacent faces.
	for level in range(4):
		var ring := PackedVector3Array()
		for q in outline:
			var width: float = [0.76, 1.0, 0.87, 0.61][level] * rng.randf_range(0.89, 1.06)
			var h: float = [-0.75, -0.13, 0.50, 0.91][level] + q.x * 0.29 + rng.randf_range(-0.11, 0.11)
			ring.append(Vector3(q.x * width + level * 0.045, h, q.y * width))
		rings.append(ring)
	for i in range(SIDES):
		var next := (i + 1) % SIDES
		for j in range(3):
			_facet(st, rings[j][i], rings[j][next], rings[j + 1][i])
			_facet(st, rings[j][next], rings[j + 1][next], rings[j + 1][i])
		_facet(st, rings[3][i], rings[3][next], Vector3(0.12, 0.98, 0.04))
		_facet(st, rings[0][next], rings[0][i], Vector3(0.0, -0.78, 0.0))
	st.index()
	return st.commit()


static func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	st.set_color(Color(0.84, 0.74, 0.0))
	for vertex: Vector3 in [a, b, c]:
		var rounded := (vertex - Vector3(0.08, 0.1, 0)).normalized()
		st.set_normal(n.lerp(rounded, 0.62).normalized())
		st.add_vertex(vertex)
