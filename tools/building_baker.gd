# Shared offline mesh builder for the human buildings. Not loaded in a match.
extends SceneTree

const Geometry := preload("res://view/model_geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const OAK := Color("#a45d29")
const OAK_EDGE := Color("#c38041")
const IRON := Color("#494049")
const EDGE := Color("#96857a")
const ROCK := Color("#92827c")
const DARK := Color("#302530")
const BRASS := Color("#d88932")
const GOLD := Color("#ffc35b")
const BLUE := Color("#234990")
const LIGHT := Color("#ffbe43")
const ICE := Color("#28c9ff")
enum { STONE, WOOD, METAL, TILE, CLOTH, AMBER, MAGIC, FLAG, RUNE }

var tier: int
var rng := RandomNumberGenerator.new()
var mirror := 1.0
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var codes := PackedVector2Array()
var indices := PackedInt32Array()

func baked_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_TEX_UV] = codes
	a[Mesh.ARRAY_INDEX] = indices
	var model := ImporterMesh.new()
	model.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	model.generate_lods(25.0, 60.0, [])
	var mesh := model.get_mesh()
	vertices.clear()
	normals.clear()
	colors.clear()
	codes.clear()
	indices.clear()
	return mesh


func vertex(p: Vector3, normal: Vector3, color: Color, kind: int) -> void:
	vertices.append(p)
	normals.append(normal)
	colors.append(color.srgb_to_linear())
	codes.append(Vector2(kind, 0.0))


func triangle(a: int, b: int, c: int) -> void:
	indices.append(a)
	indices.append(b if mirror > 0 else c)
	indices.append(c if mirror > 0 else b)


# Specify the outward direction so mirrored parts and both sides share the same tooling.
func face(points: Array, out: Vector3, color: Color, kind: int) -> void:
	var n: Vector3 = (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	if n.dot(out) > 0:
		points.reverse()
	else:
		n = -n
	var base := vertices.size()
	for p: Vector3 in points:
		vertex(p, n, color, kind)
	for k in range(2, points.size()):
		triangle(base, base+k-1, base+k)


func block(o: Vector3, size: Vector3, color: Color, kind := METAL, rot := Basis.IDENTITY) -> void:
	var src := Geometry.bevel_box(size).surface_get_arrays(0)
	var base := vertices.size()
	var v: PackedVector3Array = src[0]
	var n: PackedVector3Array = src[1]
	var ids: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	for i in v.size():
		var bevel := n[i].abs().max_axis_index()
		var shade := 1.0 if absf(n[i][bevel]) > 0.98 else 1.16
		vertex(o+rot*v[i], rot*n[i], color*shade, kind)
	for i in range(0,ids.size(),3):
		triangle(base+ids[i],base+ids[i+1],base+ids[i+2])


func bar(a: Vector3, b: Vector3, width: float, depth: float, color: Color, kind := METAL) -> void:
	var axis := (b-a).normalized()
	var back := Z if absf(axis.z) < 0.98 else X
	var up := back.cross(axis).normalized()
	block((a+b)*0.5, Vector3(a.distance_to(b),width,depth),color,kind,Basis(axis,up,axis.cross(up)))


func disc(o: Vector3, axis: Vector3, r: float, length: float, col: Color, sides := 12, kind := METAL, cap := -1.0) -> void:
	var d := axis.normalized()
	var u := d.cross(Z if absf(d.z)<0.95 else Y).normalized()
	var v := d.cross(u)
	var a := o - d*length*0.5
	var b := o + d*length*0.5
	var lo := []
	var hi := []
	for i in sides:
		var t := TAU*(i+0.5)/sides
		var ray := u*cos(t)+v*sin(t)
		lo.append(a+r*ray)
		hi.append(b+(r if cap<0 else cap)*ray)
	for i in sides:
		face([lo[i-1],lo[i],hi[i],hi[i-1]],lo[i]-a,col,kind)
	face(lo,-d,col,kind)
	face(hi,d,col.lightened(0.06),kind)


func pin(o: Vector3, f: float, r := 0.034, col := EDGE) -> void:
	disc(o,Z*f,r,r*0.82,col,6,METAL,r*0.72)
