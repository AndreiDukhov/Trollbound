extends RefCounted

const Look := preload("res://data/elf_appearance.gd")
const DYES := preload("res://view/characters/builder_dyes.gdshader")
const MANTLE := preload("res://view/characters/builder_mantle.gdshader")
const LINEN := preload("res://view/art/linen.jpg")
const ATLAS := preload("res://view/characters/supplied/human.jpg")
const HEIGHTS := [.355, .565, .225]
const WIDTHS := [.167, .195, .205]
static var _bodies := {}
static var _cloaks := {}
const PARTS := preload("res://view/characters/supplied/wardrobe.res")
var _rig: Node3D
var _model: MeshInstance3D
var _base: ArrayMesh
var _body := ShaderMaterial.new()
var _mantle := ShaderMaterial.new()
var _cape: MeshInstance3D
var _tail: Node3D
var _locks := StandardMaterial3D.new()
var _edge := StandardMaterial3D.new()
var _shoulders := MeshInstance3D.new()
var _running := 0.0


func _init(actor) -> void:
	_rig = actor
	_model = actor.skeleton.find_children("*","MeshInstance3D",false,false).front()
	_base = _model.mesh
	_body.shader = DYES
	_body.set_shader_parameter("atlas", ATLAS)
	_model.material_override = _body
	_mantle.shader = MANTLE
	_mantle.set_shader_parameter("linen", LINEN)
	_cape = MeshInstance3D.new()
	_cape.material_override = _mantle
	_socket(actor,"Spine2").add_child(_cape)
	_tail = _socket(actor,"Head")
	_add_tail()
	actor.skeleton.add_child(_shoulders)
	_shoulders.skeleton = _model.skeleton
	_shoulders.skin = _model.skin
	_shoulders.material_override = _body
	_edge.metallic = .62
	_edge.roughness = .33
	_edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	_locks.roughness = .72


# Build in the mesh's upright bind coordinates so the sockets follow the new
# skeleton's actual bone axes, including its non-vertical arms.
func _socket(actor, bone: String) -> Node3D:
	var mount: Node3D = actor.socket(bone)
	var id: int = actor.skeleton.find_bone("mixamorig_" + bone)
	mount.transform = actor.skeleton.get_bone_global_rest(id).affine_inverse()
	return mount


func apply(look: Dictionary, team: Color) -> void:
	_rig.set_meta("appearance", look.duplicate())
	_model.mesh = _body_mesh(look.hair)
	for key: String in ["cloth", "shirt", "leather", "metal", "hair_color", "skin", "eyes"]:
		_body.set_shader_parameter(key, Look.color(key,look[key]))
	_body.set_shader_parameter("outfit", look.outfit)
	_body.set_shader_parameter("team", team)
	_tail.visible = look.hair == 1
	_locks.albedo_color = Look.color("hair_color",look.hair_color).darkened(.14)
	_edge.albedo_color = Look.color("metal",look.metal)
	_shoulders.visible = look.outfit != 0
	if _shoulders.visible:
		_shoulders.mesh = PARTS.get_meta("set%d"%look.outfit)
	var style: int = look.cape
	_cape.visible = style != 3
	if _cape.visible:
		_cape.mesh = _cape_mesh(style)
		_mantle.set_shader_parameter("height", HEIGHTS[style])
		_mantle.set_shader_parameter("breadth", WIDTHS[style]*2.)
		_mantle.set_shader_parameter("fabric", Look.cape_dye(look,team))
		_mantle.set_shader_parameter("trim", _edge.albedo_color)
		_mantle.set_shader_parameter("team", team)
		_mantle.set_shader_parameter("outfit", look.outfit)
		_mantle.set_shader_parameter("phase", team.r*5.0)


func motion(running: bool, elapsed: float) -> void:
	var target := 1.0 if running else 0.0
	if _running == target:
		return
	_running = move_toward(_running, target, elapsed * 5.0)
	_mantle.set_shader_parameter("running", _running)


# Share one mesh per haircut, with the original UVs, normals and all eight bone
# weights. CUSTOM0 keeps pre-skinning coordinates for the dye shader.
func _body_mesh(hair: int) -> ArrayMesh:
	if _bodies.has(hair):
		return _bodies[hair]
	var arrays := _base.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	arrays[Mesh.ARRAY_CUSTOM0] = points.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_TEX_UV2] = PARTS.get_meta("regions")
	if hair != 0:
		for i: int in PARTS.get_meta("head"):
			var p := points[i]
			var locks := smoothstep(.841,.88,p.z) * smoothstep(-.02,.024,p.y)
			var tips := smoothstep(.045,.072,absf(p.x-.016))
			var trim := .34 if hair == 2 else .21
			p.x = .016 + (p.x-.016) * (1.-trim*tips*locks)
			if hair == 2:
				p.y -= smoothstep(.081,.135,p.y)*.035*locks
				p.z += (1.0-smoothstep(.86,.95,p.z))*.032*locks
				p.z -= smoothstep(.94,1.,p.z)*.014
			points[i] = p
		arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	_bodies[hair] = mesh
	return mesh


static func _grid(cols: int, rows: int, point: Callable, flip := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows+1:
		for i in cols+1:
			var u := float(i)/cols
			var v := float(j)/rows
			st.set_uv(Vector2(u,v))
			st.add_vertex(point.call(u,v))
	for j in rows:
		for i in cols:
			var a := j*(cols+1)+i
			var b := a+cols+1
			for idx: int in ([a,b,a+1,b,b+1,a+1] if flip else [a,a+1,b,b,a+1,b+1]):
				st.add_index(idx)
	st.generate_normals()
	return st.commit()


static func _cape_mesh(style: int) -> ArrayMesh:
	if not _cloaks.has(style):
		_cloaks[style] = _grid(52, 22, _drape.bind(style), true)
	return _cloaks[style]


static func _drape(u: float, v: float, style: int) -> Vector3:
	var across := 2.0*u-1.0
	var edge := absf(across)
	var radius := lerpf(.131, WIDTHS[style], pow(v,.78))
	var pleats := (.007 + .006*v)*cos(across*17.+v) + .005*sin(across*9.-v*2.)
	var drop: float = HEIGHTS[style]*v
	var cut := [.028*edge, .074*edge*edge, -.028*edge][style] as float
	var y := .807 - drop - .028*edge + cut*v + pleats*v*.36
	var z := -.168 + .067*across*across - .127*drop - pleats
	return Vector3(.016+across*radius, y, z)


func _piece(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	parent.add_child(part)
	return part


func _add_tail() -> void:
	_piece(_tail, _grid(56,28,_strand), _locks)
	_piece(_tail, _grid(32,5,func(u: float,v: float): return _strand(u,.277+v*.094,.003)), _edge)


static func _strand(u: float, v: float, extra := .0) -> Vector3:
	var theta := u*TAU + .45*sin(v*5.0)
	var wave := sin(7.*u*TAU+v) + .42*cos(11.*u*TAU)
	var pinch := .014*exp(-pow((v-.324)*13.,2))
	var taper := smoothstep(.49,1.,v)
	var radius := (.031 - pinch - .027*taper + .004*sin(v*PI)) * (1.-pow(v,13.))
	radius = (radius + extra)*(1.+(.135 if extra==0. else .03)*wave)
	return Vector3(.016 + radius*cos(theta) + .016*sin(v*7.)*v,
		.948 - .171*pow(v,1.68) + radius*sin(theta)*(1.-v) + taper*.009*wave,
		-.091-.12*sin(v*1.78)-radius*sin(theta)*v)
