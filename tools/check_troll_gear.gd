# godot --headless --path . --script res://tools/check_troll_gear.gd
extends SceneTree

const Actor := preload("res://view/characters/supplied_actor.gd")
var errors := 0


func _initialize() -> void:
	_check_loadouts.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func _check_loadouts() -> void:
	var rig := Actor.new()
	root.add_child(rig)
	rig.configure(true)
	var gear := rig.gear
	var initial_count := rig.skeleton.find_children("*", "", true, false).size()
	for attack in [20, 24.9, 25, 50, 75, 100, 125, 150, 500, 149.9, 20]:
		for armor in [0, 24.9, 25, 50, 75, 205, 74.9, 49.9, 0]:
			gear.equip(attack, armor, [])
			_check(gear.weapon_tier == mini(6, floori(attack / 25.0)), "Unexpected damage tier")
			_check(gear.weapon.visible == (attack >= 25), "Incorrect unarmed state")
			_check(gear.glow.visible == (attack >= 150), "Rune light mismatch")
			_check(gear.chest.visible == (armor >= 25), "Chest mismatch")
			_check(gear.pads[0].visible == (armor >= 25) and gear.pads[1].visible == (armor >= 50), "Pauldron mismatch")
			_check(gear.bracers[0].visible == (armor >= 75) and gear.bracers[1].visible == (armor >= 75), "Vambrace mismatch")
	var relics: Array[String] = ["last_citadel", "seven_winds", "thunder_grips", "crimson_reaper", "caldera_maul"]
	for expected in [7, 8, 9]:
		gear.equip(210, 205, relics)
		relics.reverse()
		gear.equip(210, 205, relics)
		relics.reverse()
		_check(gear.weapon_tier == expected, "Relic priority changed")
		_check(gear.glove.visible == (expected == 9) and not gear.glow.visible, "Offhand or light mismatch")
		_check(gear.shield.visible and gear.greaves[0].visible and gear.greaves[1].visible, "Relic disappeared")
		for clip in [&"idle", &"slow_run", &"sprint", &"strike", &"roar", &"die"]:
			rig.player.play(clip, 0.0)
			rig.player.seek(rig.player.current_animation_length * .5, true)
			await process_frame
			for node: MeshInstance3D in [gear.chest, gear.weapon, gear.pads[1], gear.shield, gear.greaves[0]]:
				_check(node.global_transform.is_finite() and node.mesh.get_surface_count() == 1, "Invalid gear in " + clip)
		relics.pop_back()
	# Sample the supplied clips with each rigid weapon, including the bottom of the strike.
	for tier in range(1, 9):
		var bag: Array[String] = []
		if tier == 7:
			bag.append("caldera_maul")
		elif tier == 8:
			bag.append("crimson_reaper")
		gear.equip(tier * 25.0, 75.0, bag)
		var hull: PackedVector3Array = gear.weapon.mesh.get_meta("contact_hull")
		_check(not hull.is_empty(), "Missing contact points")
		for clip in [&"slow_run", &"sprint", &"strike", &"die"]:
			rig.player.play(clip, 0.0, 0.0)
			for fraction in [.25, .46, .5, .82, .96]:
				var time: float = .84 + .2 * fraction if clip == &"strike" else rig.player.current_animation_length * fraction
				rig.player.seek(time, true)
				await process_frame
				var low := INF
				for point in gear.weapon.global_transform * hull:
					low = minf(low, point.y)
				_check(low >= -.001, "Ground contact failed for tier %d in %s" % [tier, clip])
	gear.equip(20, 0, [])
	_check(not gear.shield.visible and not gear.glove.visible and not gear.greaves[0].visible, "Relic stuck after removal")
	_check(rig.skeleton.find_children("*", "", true, false).size() == initial_count, "Upgrade changed socket count")
	rig.queue_free()
	await process_frame
	print("Troll equipment errors: ", errors)
	quit(1 if errors else 0)
