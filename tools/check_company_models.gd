extends SceneTree

# godot --headless --path . --script res://tools/check_company_models.gd
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1


func _run() -> void:
	root.get_node("PlayerSettings").update("music", 0.0)
	load("res://view/building_warmup.gd")._ready_for_play = true
	var scene = load("res://view/match.tscn").instantiate()
	scene.map_seed = 817
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.camera.set_process(false)
	var state = scene.simulation
	var cell: Vector2i = state.terrain.sites[0].camp
	state._add_building(cell, "camp", 1)
	for i in range(1, 4):
		_check(state.engineers.spawn(state, cell, str(i)), "Spawn engineer %d" % i)
	for i in range(1, 5):
		var barracks: Vector2i = state.terrain.sites[i].camp
		state._add_building(barracks, "barracks", 1)
		_check(state.warband.spawn(state, barracks, 1, "infantry", str(i)), "Spawn fighter %d" % i)
	scene._refresh_view(.1)
	_check(scene.worker_bodies.size() == 7, "Missing crew models")
	var actors := []
	for id in scene.worker_bodies:
		var body = scene.worker_bodies[id]
		var rig = body.get_meta("rig")
		actors.append(rig)
		var data = state.crew_member(id)
		var model: MeshInstance3D = rig.skeleton.get_node("Model")
		var mat: ShaderMaterial = model.mesh.surface_get_material(0)
		var tex: Texture2D = mat.get_shader_parameter("cloth")
		_check(tex != null and tex.get_width() >= 2048, "Missing texture on " + rig.name)
		_check(model.skin.get_bind_count() == rig.skeleton.get_bone_count(), "Invalid skin")
		_check(rig.unit == data.unit and rig.tier == data.tier and rig.engineer == (id < 0), "Actor mismatch")
		_check(body.visible, "Hidden from owner")
		_check((rig.shield != null) == (id > 0) and (rig.weapon != null) != rig.machine, "Equipment")
		if not rig.engineer and rig.tier in [2, 3, 4]:
			var hilt: Node3D = rig.weapon.get_node("Hilt")
			_check(hilt.basis.x.is_equal_approx(Vector3.BACK), "Cutting edge should lead the swing")
			if rig.tier >= 3:
				var blade := hilt as MeshInstance3D
				_check(blade != null and blade.mesh.get_surface_count() == 1, "Missing baked weapon")
				var bounds := blade.get_aabb()
				if rig.tier == 3:
					_check(bounds.end.y > .65, "Longsword blade too short")
				else:
					_check(bounds.size.x > .4 and rig.weapon.name == "PowerAxe", "Missing axe blades")
		var start: Transform3D = rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("GripR"))
		_check(start.origin.y < .661, "Arms stuck in T-pose")
		scene.selected_squad = PackedInt32Array([id])
		scene.selected_player = 0
		scene._refresh_view(.5)
		scene.selected_squad.clear()
		_check_animation(rig, start.origin)
	for rig in actors:
		if rig.engineer and rig.tier >= 2:
			_check_mechanism(rig)
		elif not rig.engineer:
			_check_fighter(rig)
		rig.unit.health = 0
	state.warband.fighters.clear()
	state.engineers.crew.clear()
	scene._refresh_crew(.75)
	_check(scene.worker_bodies.is_empty(), "Removed units are still selectable")
	for rig in actors:
		_check(rig.get_parent() == scene and rig._falling, "Death did not start")
		if rig.engineer and rig.tier >= 2:
			_check(not rig._sparks.visible, "Dead engineer still repairing")
	await create_timer(1.75).timeout
	for rig in actors:
		_check(not is_instance_valid(rig), "Dead actor leaked")
	scene.queue_free()
	for k in 4:
		await process_frame
	print("Company models test, errors ", errors)
	quit(1 if errors else 0)


func _check_animation(rig, idle: Vector3) -> void:
	rig.advance(Vector2.DOWN * .21, Vector2.ZERO, Vector2.ZERO, .12, -1.0)
	var leg: Quaternion = rig.skeleton.get_bone_pose_rotation(rig.skeleton.find_bone("HipR"))
	_check(leg.angle_to(Quaternion.IDENTITY) > .05, "Legs do not move")
	var contacts := 0
	var reach := 0.0
	for k in 29:
		var age := k * .05
		if rig.advance(Vector2.ZERO, Vector2.DOWN if rig.engineer else Vector2.ZERO, Vector2.DOWN, .24 + age, age):
			contacts += 1
		var grip: Transform3D = rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("GripR"))
		reach = maxf(reach, grip.origin.distance_to(idle))
	_check(reach > .08, "No tool swing on " + rig.name)
	_check(contacts == (2 if rig.engineer else 0), "Incorrect number of hammer contacts")


func _check_fighter(rig) -> void:
	var sk: Skeleton3D = rig.skeleton
	var tag := "Infantry T%d " % rig.tier
	var highest := 0.0
	var lowest := INF
	for tick in 48:
		rig.advance(Vector2.DOWN*.2,Vector2.ZERO,Vector2.ZERO,2.0+tick/60.0,-1)
		var foot := sk.get_bone_global_pose(sk.find_bone("FootR"))
		highest = maxf(highest,foot.origin.y)
		lowest = minf(lowest,(foot*Vector3(0,-.077,.127)).y)
	_check(highest > .16 and lowest > -.01,tag+"bad foot clearance")
	rig.advance(Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,3.0,-1)
	var guard: float = rig.shield.position.y
	rig.unit.health -= 1
	rig.advance(Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,3.01,-1)
	rig.advance(Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,3.065,-1)
	_check(rig.shield.position.y > guard+.05,tag+"missing shield reaction")
	var interval: float = rig.unit.definition["interval"]
	var angles: Array[Vector3] = []
	var saw_wake := false
	for n in 2:
		var reach := 0.0
		var normal := Vector3.ZERO
		for i in range(-18,26):
			var age := float(i)/60
			var until := -age if n == 1 and i < 0 else INF
			var hit_age := interval+age if n == 1 and i < 0 else age
			rig.advance(Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,3.6+n*interval+age,hit_age,false,until)
			var hand := sk.get_bone_global_pose(sk.find_bone("GripR"))
			_check(hand.origin.distance_to(rig.weapon.position) < .035,tag+"lost its weapon")
			var blade: Transform3D = rig.weapon.transform
			var tip := blade*Vector3(0,.45,0)
			if i < 0:
				_check(tip.z < .8,tag+"struck before its hit stamp")
			if tip.z > reach:
				reach = tip.z
				normal = blade.basis.x
			if rig.tier == 4 and rig._combat._wake.visible:
				saw_wake = true
		_check(reach > .8,tag+"did not extend toward the target")
		angles.append(normal)
	if rig.tier > 1:
		_check(angles[0].angle_to(angles[1]) > .23,tag+"identical cutting planes")
	if rig.tier == 4:
		_check(saw_wake and not rig._combat._wake.visible,tag+"incorrect axe trail lifetime")


func _check_mechanism(rig) -> void:
	var sk: Skeleton3D = rig.skeleton
	rig.advance(Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,2.0,-1)
	var rest := Vector3.ZERO
	var ram := sk.find_bone("Ram")
	var spindle := sk.find_bone("GripL")
	var jaw := sk.find_bone("JawTop")
	if rig.machine:
		rest = sk.get_bone_rest(ram).origin
	else:
		_check(rig._pack.jaws.size()==4, "Expected two articulated clamps")
		rest = rig._pack.jaws[0].position
	rig.advance(Vector2.ZERO,Vector2.DOWN,Vector2.DOWN,2.1,-1)
	rig.advance(Vector2.ZERO,Vector2.DOWN,Vector2.DOWN,2.23,-1)
	var start := sk.get_bone_pose_rotation(spindle)
	rig.advance(Vector2.ZERO,Vector2.DOWN,Vector2.DOWN,2.35,-1)
	var loaded := Vector3.ZERO
	if rig.machine:
		loaded = sk.get_bone_pose_position(ram)
		_check(sk.get_bone_pose_rotation(spindle).angle_to(start) > .3, "Stationary spindle")
		_check(sk.get_bone_pose_rotation(jaw).angle_to(Quaternion.IDENTITY) > .10, "Grip did not close")
	else:
		_check_clamps(rig,.49)
	_check(rig.advance(Vector2.ZERO,Vector2.DOWN,Vector2.DOWN,2.48,-1), "Missed hammer beat")
	if rig.machine:
		_check(loaded.x-sk.get_bone_pose_position(ram).x > .12, "Insufficient piston travel")
		var pose := sk.get_bone_global_pose(ram)
		_check(pose.origin.z > .50 and pose.basis.x.z < -.94, "Ram striking away from target")
	else:
		_check_clamps(rig,.49)
		_check((rig.weapon.transform*Vector3(0,.189,.074)).z > .46, "Hammer misses wall")
	_check(rig._sparks.visible, "Missing sparks")
	for i in 6:
		var hit: bool = rig.advance(Vector2.RIGHT,Vector2.DOWN,Vector2.DOWN,2.62+.05*i,-1)
		_check(not hit and not rig._sparks.visible, "Repair while moving")
	if rig.machine:
		_check(sk.get_bone_pose_position(ram).is_equal_approx(rest), "Tool left extended")
		_check(sk.get_bone_pose_rotation(jaw).is_equal_approx(Quaternion.IDENTITY), "Jaw did not release")
	else:
		_check(rig._pack.jaws[0].position.distance_to(rest)<.13 and rig._deploy==0, "Clamps left extended")
	# Resume mid-test so the death path interrupts a live effect.
	for i in 6:
		rig.advance(Vector2.ZERO,Vector2.DOWN,Vector2.DOWN,3.0+.092*i,-1,true)
	_check(rig._sparks.visible, "Repair did not restart")
	if not rig.machine:
		_check_clamps(rig,.598)


func _check_clamps(rig, depth: float) -> void:
	var pack = rig._pack
	for i in 2:
		var base: Vector3 = pack.uppers[i].position
		var elbow: Vector3 = pack.lowers[i].position
		var wrist: Vector3 = pack.jaws[i*2].position
		_check(is_equal_approx(base.distance_to(elbow),pack.ARM), "Upper arm stretched")
		_check(is_equal_approx(elbow.distance_to(wrist),pack.FOREARM), "Forearm stretched")
		for j in 2:
			var tip: Vector3 = pack.jaws[i*2+j].transform*Vector3(.118,.012,0)
			_check(absf(tip.z-depth)<.01, "Clamp misses panel")

