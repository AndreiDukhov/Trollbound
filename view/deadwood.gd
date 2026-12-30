extends RefCounted

# Small weathered wood fragments. The axes also describe the grain direction.
const SIDES := 13
var _tool := SurfaceTool.new()


func build(stump: bool, material: ShaderMaterial) -> ArrayMesh:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(material)
	if stump:
		_trunk(Vector3(0, -0.07, 0), Vector3(0.026, 0.30, 0), 0.245, 0.175)
		for i in 5:
			var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
			_trunk(ray * 0.11 + Vector3.UP * 0.14, ray * 0.42 - Vector3.UP * 0.035, 0.107, 0.054)
	else:
		_trunk(Vector3(-0.74, 0.14, 0), Vector3(0.74, 0.10, 0.06), 0.177, 0.116)
		_trunk(Vector3(-0.27, 0.17, 0), Vector3(-0.14, 0.34, 0.23), 0.078, 0.041)
		_trunk(Vector3(0.28, 0.14, 0), Vector3(0.55, 0.22, -0.18), 0.067, 0.024)
	_tool.index()
	return _tool.commit()


func _trunk(start: Vector3, end: Vector3, r0: float, r1: float) -> void:
	var axis := (end - start).normalized()
	var across := axis.cross(Vector3.BACK).normalized()
	var vertical := axis.cross(across)
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for i in SIDES:
		var angle := TAU * i / SIDES
		var rim := (across * cos(angle) + vertical * sin(angle)) * (1.0 + 0.082 * sin(i * 5.3))
		lower.append(start + rim * r0)
		upper.append(end + rim * r1 + axis * (r1 * sin(1.7 * i) * 0.14))
	for i in SIDES:
		var j := (i + 1) % SIDES
		var normal := ((lower[i] + lower[j]) * 0.5 - start).normalized()
		var tint := Color("#67432d").lerp(Color("#9a6940"), 0.5 + 0.5 * sin(i * 3.8))
		if normal.y > 0.56 or (axis.y > 0.9 and i % 4 == 0):
			tint = tint.lerp(Color("#797834"), 0.70)
		var length := start.distance_to(end)
		_quad(lower[i], lower[j], upper[j], upper[i], normal, tint, length)
		_end_grain(start, lower[i], lower[j], -axis)
		_end_grain(end, upper[i], upper[j], axis)


func _end_grain(center: Vector3, a: Vector3, b: Vector3, normal: Vector3) -> void:
	var previous_a := a
	var previous_b := b
	for section in 4:
		var fraction: float = [0.82, 0.61, 0.53, 0.0][section]
		var tint: Color = [Color("#563827"), Color("#ce9b58"), Color("#956337"), Color("#b8874e")][section]
		var next_a := center.lerp(a, fraction)
		var next_b := center.lerp(b, fraction)
		_quad(previous_a, previous_b, next_b, next_a, normal, tint, 0.07)
		previous_a = next_a
		previous_b = next_b


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color, length: float) -> void:
	_tool.set_normal(normal)
	_tool.set_color(tint)
	_tool.set_uv2(Vector2.RIGHT)
	var corners := [0, 1, 2, 0, 2, 3] if (c - a).cross(b - a).dot(normal) > 0.0 else [0, 2, 1, 0, 3, 2]
	for corner: int in corners:
		_tool.set_uv(Vector2(0.18 if corner in [1, 2] else 0.0, length if corner >= 2 else 0.0))
		_tool.add_vertex([a, b, c, d][corner])
