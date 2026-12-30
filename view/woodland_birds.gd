extends Node3D

const State := preload("res://simulation/match_state.gd")
const Unit := preload("res://simulation/unit_state.gd")
const FLOCK := 4
const FLIGHT := 2.45
const SPREAD := [-0.38, 0.54, 0.07, -0.76]
var _launch := -100.0
var _next_scan := 0.0
var _perch: Vector3
var _away: Vector2
var _birds: Array[MeshInstance3D] = []


func _ready() -> void:
	var mesh := _rook()
	for i in FLOCK:
		var bird := MeshInstance3D.new()
		bird.mesh = mesh
		bird.extra_cull_margin = 0.6
		bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bird)
		_birds.append(bird)
	hide()


func sample(state: State, hunter_side: bool, hunter_visible: bool, camera: Camera3D, trees: Dictionary, alpha: float) -> void:
	var now := (state.tick + alpha) / state.ticks_per_second
	if not hunter_visible or not state.hunt_started():
		hide()
		return
	if visible:
		if now - _launch > FLIGHT + 0.46:
			hide()
		else:
			_fly(now - _launch, state, hunter_side)
		return
	if now < _next_scan:
		return
	_next_scan = now + 0.16
	var hunter: Unit = state.units[2]
	var step := hunter.position - hunter.previous_position
	if step.is_zero_approx() or step.length_squared() > 1.56:
		return
	var heading := step.normalized()
	var origin := Vector2i(hunter.position.floor())
	var nearest := 4.8
	for z in range(-5, 6):
		for x in range(-5, 6):
			var cell := origin + Vector2i(x, z)
			var body: StaticBody3D = trees.get(cell)
			if not body or not body.visible or not body.has_meta("tree_mesh"):
				continue
			var point := Vector2(body.position.x, body.position.z)
			var delta := point - hunter.position
			if delta.length() >= nearest or delta.normalized().dot(heading) < 0.3:
				continue
			var tree: MeshInstance3D = body.get_meta("tree_mesh")
			var perch := tree.global_position + Vector3.UP * tree.get_aabb().end.y * tree.scale.y * 0.84
			if not camera.is_position_in_frustum(perch) or not _seen(state, hunter_side, point):
				continue
			nearest = delta.length()
			_perch = perch
			_away = delta.normalized()
			show()
	if visible:
		_launch = now
		_next_scan = now + 8.0 + fposmod(_perch.x + _perch.z, 3.0)
		_fly(0.0, state, hunter_side)


func _seen(state: State, hunter_side: bool, p: Vector2) -> bool:
	return state.hunter_can_see(p) if hunter_side else state.elf_can_see(p)


func _fly(age: float, state: State, hunter_side: bool) -> void:
	for i in FLOCK:
		var bird := _birds[i]
		var t := age - i * 0.135
		bird.hide()
		if t < 0.0 or t >= FLIGHT:
			continue
		var bank := sin(i * 2.3 + t * 1.7)
		var heading := _away.rotated(SPREAD[i] + bank * 0.13)
		var travel := heading * (t * (3.15 + 0.33 * i) + 0.16 * i)
		var point := Vector2(_perch.x, _perch.z) + travel
		if not _seen(state, hunter_side, point):
			continue
		var beat := sin(t * (29.0 - i * 1.4) + i * 2.1)
		bird.position = _perch + Vector3(travel.x, 2.25 * (1.0 - exp(-1.72 * t)) + beat * 0.044, travel.y)
		bird.rotation = Vector3(0.63 * exp(-2.6 * t), atan2(-heading.x, -heading.y), bank * 0.42)
		bird.scale = Vector3.ONE * (0.97 - i * 0.048) * (1.0 - smoothstep(1.57, FLIGHT, t))
		bird.set_instance_shader_parameter("beat", beat * (1.0 - smoothstep(0.9, 1.6, t)))
		bird.show()


# Swept wings with split primaries, a wedge tail and a short bill.
func _rook() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := ShaderMaterial.new()
	material.shader = preload("res://view/rook.gdshader")
	st.set_material(material)
	_plumage(st, Vector3.ZERO, Vector3(0.074, 0.077, 0.195))
	_plumage(st, Vector3(0.0, 0.037, -0.162), Vector3(0.057, 0.057, 0.065))
	for s: float in [-1.0, 1.0]:
		var beak := Vector3(0, 0.026, -0.279)
		_face(st, Vector3(0, 0.064, -0.20), beak, Vector3(0.035 * s, 0.026, -0.182), Color("#65544a"))
		_face(st, Vector3(0, 0.003, -0.20), beak, Vector3(0.035 * s, 0.026, -0.182))
		var tail := Vector3(0.095 * s, 0.035, 0.275)
		_face(st, Vector3(0, 0, 0.08), Vector3(0.039 * s, 0, 0.10), tail)
		_face(st, Vector3(0, 0, 0.08), tail, Vector3(0, 0.04, 0.30), Color("#1c1c25"))
		var shoulder := Vector3(0.035 * s, 0.015, -0.118)
		var wrist := Vector3(0.29 * s, 0.063, -0.139)
		var elbow := Vector3(0.24 * s, 0.04, 0.105)
		var hip := Vector3(0.035 * s, 0, 0.103)
		var ridge := Vector3(0.203 * s, 0.075, -0.052)
		_face(st, shoulder, wrist, ridge, Color("#383b48"))
		_face(st, hip, shoulder, ridge, Color("#282932"))
		_face(st, hip, ridge, elbow, Color("#1c1d26"))
		_face(st, wrist, ridge, elbow, Color("#252632"))
		# Overlap the vanes at their roots, exposing only the last few centimetres.
		var last := wrist
		for j in 7:
			var start := wrist.lerp(elbow, j / 7.0)
			var end := wrist.lerp(elbow, (j + 1) / 7.0)
			var span := 0.563 - 0.023 * j - 0.0034 * j * j
			var tip := Vector3(s * span, 0.012, -0.065 + 0.039 * j)
			var notch := tip.lerp(end, 0.24) + Vector3(0, 0, 0.019)
			var ink := Color("#16151e").lerp(Color("#262732"), (j % 3) * 0.28)
			_face(st, start, last, tip, ink)
			_face(st, start, tip, notch, ink)
			_face(st, start, notch, end, ink)
			last = notch
	st.index()
	return st.commit()


func _plumage(st: SurfaceTool, center: Vector3, radii: Vector3) -> void:
	var previous := PackedVector3Array()
	for j in 7:
		var angle := PI * j / 6.0
		var ring := PackedVector3Array()
		for i in 10:
			var radial := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 10.0)
			ring.append(center + (radial * sin(angle) + Vector3.BACK * cos(angle)) * radii)
		if not previous.is_empty():
			for i in 10:
				var k := (i + 1) % 10
				var shade := Color("#14131a").lerp(Color("#383844"), maxf(0, sin(TAU * i / 10.0)))
				_face(st, previous[i], previous[k], ring[k], shade)
				_face(st, ring[k], ring[i], previous[i], shade)
		previous = ring


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color := Color("#16151e")) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
