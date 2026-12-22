extends "res://view/characters/supplied_actor.gd"

const Unit := preload("res://simulation/unit_state.gd")
const CHIMNEY_SMOKE := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const MODELS := {
	1: preload("res://view/characters/foresters/t1.scn"),
	2: preload("res://view/characters/foresters/t2.scn"),
	3: preload("res://view/characters/foresters/t3.scn"),
}

var unit: Unit
var _blade: Node3D
var _flywheel: Node3D
var _spin := 0.0
var _exhaust: Array[GPUParticles3D] = []


func setup(tier: int) -> void:
	name = "ForesterT%d" % tier
	_bind_actor(MODELS[tier])
	var saw := skeleton.get_node_or_null("../SteamSaw")
	if saw != null:
		_blade = saw.get_node("Blade")
		_flywheel = saw.get_node("Flywheel")
		_add_exhaust()
	set_meta("model_height", 1.05)
	_rest()


func has_saw() -> bool:
	return _blade != null


func _add_exhaust() -> void:
	# Both pipe mouths are rigidly skinned to the boiler's chest bone.
	var boiler := mount("Spine2", Vector3.ZERO)
	var steam: ParticleProcessMaterial
	for side: float in [-1.0, 1.0]:
		var plume := CHIMNEY_SMOKE.instantiate() as GPUParticles3D
		if steam == null:
			steam = plume.process_material.duplicate() as ParticleProcessMaterial
			steam.emission_sphere_radius = 0.008
			steam.direction = Vector3(0, 1, -0.22)
			steam.inherit_velocity_ratio = 0.76
			steam.initial_velocity_min = 0.34
			steam.initial_velocity_max = 0.48
			steam.gravity = Vector3(0.06, 0.28, 0.02)
			steam.scale_min = 0.25
			steam.scale_max = 0.39
		plume.process_material = steam
		plume.position = Vector3(side * 0.157, 0.307, -0.15)
		plume.rotation.z = -side * 0.44
		# Let emitted smoke drift independently of the moving backpack.
		plume.local_coords = false
		plume.preprocess = 0.0
		plume.lifetime = 0.7
		plume.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 2.5, 4))
		boiler.add_child(plume, true)
		_exhaust.append(plume)


func fall() -> void:
	for plume in _exhaust:
		plume.emitting = false
	super.fall()


func mount(bone: String, offset: Vector3) -> Node3D:
	# Cancel the FBX scale so accessories and offsets use world units.
	var scale_factor := skeleton.get_parent_node_3d().scale.x
	var point := socket(bone, offset / scale_factor)
	point.scale = Vector3.ONE / scale_factor
	return point


func harvest(tree_direction: Vector2, seconds: float) -> void:
	var elapsed := clampf(seconds - last_time, 0.0, 0.1) if last_time >= 0.0 else 0.0
	var motion := unit.position - unit.previous_position
	var moving := not motion.is_zero_approx()
	var facing := motion if moving else tree_direction
	if not facing.is_zero_approx():
		var yaw := atan2(facing.x, facing.y)
		rotation.y = yaw if last_time < 0.0 else lerp_angle(rotation.y, yaw, 1.0 - exp(-elapsed * 17.0))
	last_time = seconds
	if moving:
		_run(&"run", elapsed, clampf(unit.speed / 3.4, 0.6, 1.65))
	elif not tree_direction.is_zero_approx():
		_play(&"chop", elapsed, 1.0)
	elif gait != &"rest":
		_rest()
	if has_saw():
		# Keep the motor coasting briefly between the cut and the return trip.
		_spin = move_toward(_spin, 24.0 if gait == &"chop" else 0.0, elapsed * 50.0)
		_blade.rotate_y(_spin * elapsed)
		_flywheel.rotate_y(-_spin * elapsed * 0.43)
		for plume in _exhaust:
			plume.amount_ratio = lerpf(0.76, 1.0, _spin / 24.0)


func _rest() -> void:
	# All work cycles start and finish in a ready stance.
	gait = &"rest"
	player.play(&"chop", 0.0)
	player.seek(0.0, true)
