extends MultiMeshInstance3D

# One small batch per active mechanic. The pose clock drives both the
# stroke and the sparks, so pausing or hiding a unit can't leave a trail.
const COUNT := 11
static var _ember: Mesh
var _point := Vector3.ZERO
var _impact := -1

func _init() -> void:
	name = "RepairSparks"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	if _ember == null:
		var bead := SphereMesh.new()
		bead.radial_segments = 6
		bead.rings = 3
		bead.height = 1.0
		bead.radius = .5
		var hot := StandardMaterial3D.new()
		hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hot.vertex_color_use_as_albedo = true
		bead.material = hot
		_ember = bead
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = COUNT
	multimesh.mesh = _ember


func stop() -> void:
	_impact = -1
	hide()


func hammer(cycle: float, point: Vector3) -> void:
	var age := (fposmod(cycle,1.0)-.55)/.32
	if age < 0 or age >= 1:
		stop()
		return
	if _impact != floori(cycle):
		_impact = floori(cycle)
		_point = point
	_spray(_point,age,false,1.0)


func tools(cycle: float, torch: Vector3, bit: Vector3) -> void:
	var t := fposmod(cycle,1.0)
	if t < .52:
		_spray(torch,fposmod(t*4,1.0),true,.71)
	elif t > .64 and t < .98:
		_spray(bit,(t-.64)/.34,false,.57)
	else:
		hide()


func _spray(point: Vector3, age: float, weld: bool, size: float) -> void:
	show()
	var arc := Color(1.7,1.2,.46).lerp(Color(1.0,.22,.022),age)
	var flash := .041*(1.0-age) if not weld else .028+.009*sin(age*TAU)
	var core := Color(.32,1.8,3.8) if weld else Color(2.4,1.9,.75)
	multimesh.set_instance_transform(0,Transform3D(Basis.from_scale(Vector3.ONE*flash),point))
	multimesh.set_instance_color(0,core)
	for i in range(1,COUNT):
		var angle := i*2.4+_impact
		var t := fposmod(age+i*.37,1) if weld else age
		var v := Vector3(cos(angle),sin(angle),-.35-.5*absf(sin(i*3.1)))
		v *= .14+.086*sin(i*1.6)
		var offset := v*t+Vector3.DOWN*.195*t*t
		var tangent := v+Vector3.DOWN*.39*t
		var radius := .008*(1.0-t)*size
		var streak := Basis.looking_at(tangent,Vector3.UP).scaled_local(Vector3(radius,radius,radius*6))
		multimesh.set_instance_transform(i,Transform3D(streak,point+offset*size))
		multimesh.set_instance_color(i,arc)

