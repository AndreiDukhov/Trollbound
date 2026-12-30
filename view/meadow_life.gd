extends RefCounted

# A butterfly and a small cluster of lights each use one shared mesh.
static func butterfly(material: ShaderMaterial) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for side: int in [-1, 1]:
		var root := Vector3.ZERO
		for wing in 2:
			var shape := PackedVector2Array([Vector2(0.018, -0.035), Vector2(0.142, -0.117),
				Vector2(0.172, -0.091), Vector2(0.149, -0.019), Vector2(0.106, 0.023)])
			if wing == 1:
				shape = PackedVector2Array([Vector2(0.114, 0.002), Vector2(0.115, 0.054),
					Vector2(0.078, 0.091), Vector2(0.046, 0.080), Vector2(0.014, 0.041)])
			for i in shape.size() - 1:
				var p := Vector3(shape[i].x * side, 0, shape[i].y)
				var q := Vector3(shape[i + 1].x * side, 0, shape[i + 1].y)
				var pigment := Color("#ffa12c") if wing == 0 else Color("#ffcf59")
				_triangle(st, root, p * 0.80, q * 0.80, pigment)
				_triangle(st, p * 0.80, p, q, Color("#292038"))
				_triangle(st, q, q * 0.80, p * 0.80, Color("#292038"))
		_triangle(st, Vector3(0, 0, -0.056), Vector3(0.019 * side, 0, -0.012), Vector3(0, 0, 0.069), Color("#30212b"))
	st.index()
	return st.commit()


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func fireflies(material: ShaderMaterial) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for i in 3:
		st.set_uv2(Vector2(1.0, float(i)))
		for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(uv)
			st.add_vertex(Vector3(uv.x - 0.5, 0, uv.y - 0.5) * 0.26)
	st.index()
	return st.commit()
