# Shared offline mesh builder. Coordinates are in thousandths of character height.
extends SceneTree

var surface: SurfaceTool
var mirror := Vector3.ONE
var center := Vector3.ZERO
var tints: Array
var finishes: Array


# Use right-handed modelling order, reversing Godot winding on reflected faces.
func _tri(a: Vector3, b: Vector3, c: Vector3, finish: int) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < .000001:
		return
	surface.set_normal(normal.normalized() * mirror)
	surface.set_color(tints[finish].srgb_to_linear())
	surface.set_uv(finishes[finish])
	for p: Vector3 in ([a, c, b] if mirror.x * mirror.z > 0 else [a, b, c]):
		surface.add_vertex((center + p * mirror) * .001)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, finish: int) -> void:
	_tri(a, b, c, finish)
	_tri(a, c, d, finish)


# A turned part. Each row gives the next axial position, radius and finish.
func _turn(rows: Array, steps: int = 32, origin: Vector3 = Vector3.ZERO, axis: Basis = Basis.IDENTITY) -> void:
	for step in steps:
		var angle := TAU * step / steps
		var r := Vector3(cos(angle), 0, sin(angle))
		var s := r.rotated(Vector3.DOWN, TAU / steps)
		for i in range(1, rows.size()):
			var a: Array = rows[i-1]
			var b: Array = rows[i]
			var low := origin + axis.y * float(a[0])
			var high := origin + axis.y * float(b[0])
			_quad(low + axis * r * float(a[1]), high + axis * r * float(b[1]),
				high + axis * s * float(b[1]), low + axis * s * float(a[1]), b[2])


func _boss(x: float, y: float, rows: Array, steps: int = 24) -> void:
	_turn(rows, steps, Vector3(x,y,0), Basis(Vector3.RIGHT, PI * .5))


# Extrude an outline with a mitred bevel. The back is buried in the layer below it.
func _plate(outline: Array, base: float, depth: float, bevel: float, face: int, rim: int) -> void:
	var points := PackedVector2Array()
	for i in range(0, outline.size(), 2):
		points.append(Vector2(outline[i], outline[i+1]))
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	var inset := PackedVector2Array()
	for i in points.size():
		var p := points[i]
		var a := (p - points[i-1]).normalized().rotated(PI*.5)
		var b := (points[(i+1) % points.size()] - p).normalized().rotated(PI*.5)
		inset.append(p + (a + b) * bevel / maxf(.28, 1.0 + a.dot(b)))
	var triangles := Geometry2D.triangulate_polygon(inset)
	assert(not triangles.is_empty(), "Invalid plate " + str(outline))
	for i in points.size():
		var j := (i+1) % points.size()
		var a := Vector3(points[i].x, points[i].y, depth-bevel)
		var b := Vector3(points[j].x, points[j].y, depth-bevel)
		var c := Vector3(inset[j].x, inset[j].y, depth)
		var d := Vector3(inset[i].x, inset[i].y, depth)
		_quad(Vector3(a.x,a.y,base), Vector3(b.x,b.y,base), b, a, face)
		_quad(a, b, c, d, rim)
	for i in range(0, triangles.size(), 3):
		var a := inset[triangles[i]]
		var b := inset[triangles[i+1]]
		var c := inset[triangles[i+2]]
		_tri(Vector3(a.x,a.y,depth), Vector3(b.x,b.y,depth), Vector3(c.x,c.y,depth), face)
