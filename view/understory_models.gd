extends RefCounted

# Each clump is a single indexed mesh shared by every patch on the map.
enum Plant { GRASS, BRACKEN, SHRUB, BLOOM }
const GOLDEN_ANGLE := 2.39996323
var _surface := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func build(kind: Plant, biome: String, material: ShaderMaterial) -> ArrayMesh:
	_rng.seed = 6323 + kind
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(material)
	match kind:
		Plant.GRASS:
			_grass(biome)
		Plant.BRACKEN:
			_bracken()
		Plant.SHRUB:
			_shrub(biome)
		Plant.BLOOM:
			_flowers(biome)
	_surface.index()
	return _surface.commit()


func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


func _vertex(point: Vector3, normal: Vector3, pigment: Color) -> void:
	_surface.set_normal(normal)
	_surface.set_color(pigment)
	_surface.add_vertex(point)


# A central vein folds each leaf. The darker root and the turn on each
# side keep the leaf readable from above without a cutout or billboard.
func _leaf(base: Vector3, tip: Vector3, width: float, arch: float, pigment: Color) -> void:
	var side := (tip - base).cross(Vector3.UP).normalized()
	var mid := base.lerp(tip, 0.46) + Vector3.UP * arch
	var light := (Vector3.UP + (tip - base).normalized() * 0.48).normalized()
	for sign_x: float in [-1.0, 1.0]:
		var edge := mid + side * sign_x * width - Vector3.UP * width * 0.36
		var normal := (light + side * sign_x * 0.53).normalized()
		var tint := pigment.darkened(0.13 if sign_x < 0.0 else 0.0)
		_vertex(base, light, tint.darkened(0.48))
		_vertex(mid, light, tint)
		_vertex(edge, normal, tint.darkened(0.17))
		_vertex(mid, light, tint)
		_vertex(tip, normal, tint.lightened(0.06))
		_vertex(edge, normal, tint.darkened(0.17))


func _stem(base: Vector3, top: Vector3, width: float, col: Color) -> void:
	var side := (top - base).cross(Vector3.UP).normalized() * width
	_vertex(base - side, Vector3.UP, col.darkened(0.45))
	_vertex(base + side, Vector3.UP, col.darkened(0.45))
	_vertex(top + side * 0.5, Vector3.UP, col)
	_vertex(top + side * 0.5, Vector3.UP, col)
	_vertex(top - side * 0.5, Vector3.UP, col)
	_vertex(base - side, Vector3.UP, col.darkened(0.45))


func _grass(biome: String) -> void:
	var green := Color("#9bad50") if biome == "woodland" else Color("#bc9a56")
	for i in 26:
		var dir := _ray(i * GOLDEN_ANGLE)
		var base := dir * _rng.randf_range(0.02, 0.27)
		var bent := _rng.randf_range(0.05, 0.22)
		var tip := base + dir * bent + Vector3.UP * (_rng.randf_range(0.18, 0.37) - bent * 0.48)
		var side := dir.cross(Vector3.UP) * _rng.randf_range(0.014, 0.032)
		var mid := base.lerp(tip, 0.48) + Vector3.UP * 0.048
		var normal := (Vector3.UP + dir * 0.65).normalized()
		var color := green.lerp(Color("#e1c16d"), _rng.randf() * 0.6)
		_vertex(base, normal, color.darkened(0.70))
		_vertex(mid + side, normal, color.darkened(0.20))
		_vertex(mid - side, normal, color.darkened(0.36))
		_vertex(mid - side, normal, color.darkened(0.36))
		_vertex(mid + side, normal, color.darkened(0.20))
		_vertex(tip, normal, color)


func _bracken() -> void:
	for i in 8:
		var dir := _ray(i * GOLDEN_ANGLE)
		var length := _rng.randf_range(0.37, 0.67)
		var rise := 0.61 - length * 0.68
		var tint := Color("#598839").lerp(Color("#9fb848"), _rng.randf())
		var prev := Vector3.ZERO
		for j in range(1, 7):
			var t := float(j) / 6.0
			var point := dir * length * t + Vector3.UP * (rise * t + sin(t * PI) * length * 0.43)
			_stem(prev, point, 0.012, tint)
			if j > 1:
				for side: float in [-1.0, 1.0]:
					var axis := dir.rotated(Vector3.UP, side * (1.3 - t * 0.73))
					var tip := point + axis * (0.18 - 0.10 * t) + Vector3.UP * (0.08 - t * 0.11)
					_leaf(point, tip, 0.049 - 0.022 * t, 0.026, tint)
			prev = point


func _shrub(biome: String) -> void:
	var leaf := Color("#67963e") if biome == "woodland" else Color("#718c59")
	for i in 10:
		var dir := _ray(i * GOLDEN_ANGLE)
		var height := _rng.randf_range(0.27, 0.58)
		var top := dir * (0.62 - height * 0.9) + Vector3.UP * height
		_stem(dir * 0.04, top, 0.023, Color("#695133"))
		for j in 10:
			var t := 0.24 + j * 0.084
			var side := _ray(j * GOLDEN_ANGLE + i)
			var start := top * t
			var tip := start + side * _rng.randf_range(0.14, 0.27) + Vector3.UP * _rng.randf_range(0.02, 0.13)
			var color := leaf.lerp(Color("#b1bf56"), _rng.randf() * 0.52).darkened(0.47 * (1.0 - t))
			_leaf(start, tip, 0.078, 0.058, color)


func _flowers(biome: String) -> void:
	var petal := Color("#ffde75")
	if biome == "moor":
		petal = Color("#d790d1")
	elif biome == "alpine":
		petal = Color("#c7cdef")
	for i in 6:
		var axis := _ray(i * GOLDEN_ANGLE)
		var root := axis * _rng.randf_range(0.05, 0.30)
		var head := root + axis * 0.065 + Vector3.UP * _rng.randf_range(0.19, 0.41)
		_stem(root, head, 0.012, Color("#8d9e45"))
		for j in 3:
			_leaf(root, root + _ray(i + j * 2.1) * 0.15 + Vector3.UP * 0.13, 0.047, 0.08, Color("#829841"))
		var tint := petal.lightened(_rng.randf() * 0.55)
		for j in 5:
			var dir := _ray(i + j * TAU / 5.0)
			var edge := dir.cross(Vector3.UP) * 0.025
			var tip := head + dir * 0.064 + Vector3.UP * _rng.randf_range(0.014, 0.043)
			var mid := head.lerp(tip, 0.72)
			_vertex(head, Vector3.UP, Color("#ca7124"))
			_vertex(mid - edge, Vector3.UP, tint)
			_vertex(mid + edge, Vector3.UP, tint)
			_vertex(mid + edge, Vector3.UP, tint)
			_vertex(mid - edge, Vector3.UP, tint)
			_vertex(tip, Vector3.UP, tint.lightened(0.12))
