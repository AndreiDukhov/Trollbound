extends SceneTree

const Looks := preload("res://data/elf_appearance.gd")
const Colors := preload("res://data/player_colors.gd")
var failures := 0


# Exercise the real validation and rollback without writing the player's file.
class TestProfile extends "res://view/player_settings.gd":
	var result := OK
	func save() -> Error:
		return result


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var profile := TestProfile.new()
	var old := Looks.normalize({"outfit":2, "cloth":4, "cape_color":3, "hair":1})
	_check(old.shirt == 0 and old.metal == 0 and old.leather == 0 and old.hair == 1, "Migrate old appearance")
	_check(Looks.normalize({"skin":-3, "hair":"bad", "outfit":90}).outfit == 3, "Clamp invalid choices")
	profile.elf_appearance = old
	var menu = load("res://view/menu.tscn").instantiate()
	root.add_child(menu)
	menu._open_elf_customizer()
	var editor = menu.customizer
	editor.preferences = profile
	editor.open()
	await process_frame
	var rig = editor._preview.rig
	var wardrobe = rig.wardrobe
	_check(rig.get_meta("appearance") == old, "Restore saved appearance")
	for i in Looks.WARDROBES.size():
		editor._options.outfit[i].pressed.emit()
		var look: Dictionary = rig.get_meta("appearance")
		_check(look == old.merged(Looks.WARDROBES[i], true), "Apply preset %d" % i)
		_check(wardrobe._body.get_shader_parameter("outfit") == i, "Match dye scheme")
		_check(wardrobe._shoulders.visible == (i > 0), "Match armour")
		if i > 0:
			var plates: Array = wardrobe._shoulders.mesh.surface_get_arrays(0)
			_check(plates[Mesh.ARRAY_VERTEX].size() == 875*i, "Overlapping shoulder plates")
			_check(plates[Mesh.ARRAY_WEIGHTS].size() == 875*i*8, "Preserve arm weights")
	editor._keep.button_pressed = true
	editor._options.cloth[8].pressed.emit()
	editor._options.outfit[0].pressed.emit()
	_check(editor._draft.cloth == 8 and editor._draft.metal == 1, "Keep custom colours")
	editor._tabs[1].pressed.emit()
	editor._options.cape[3].pressed.emit()
	_check(not wardrobe._cape.visible and not editor._cape_row.visible, "No cloak")
	editor._options.cape[1].pressed.emit()
	editor._options.cape_color[8].pressed.emit()
	_check(wardrobe._mantle.get_shader_parameter("fabric") == Looks.color("cloth",8), "Match cloak to fabric")
	editor._tabs[2].pressed.emit()
	for i in Looks.OPTIONS.hair.size():
		editor._options.hair[i].pressed.emit()
		_check(wardrobe._tail.visible == (i == 1), "Hairstyle %d" % i)
	for i in 3:
		editor._poses[i].pressed.emit()
		editor._preview._process(.05)
		_check(rig.gait == [&"idle",&"run",&"strike"][i], "Pose %d" % i)
	editor._close()
	_check(profile.elf_appearance == old, "Cancel preview")
	menu._open_elf_customizer()
	editor._options.outfit[3].pressed.emit()
	editor._options.shirt[5].pressed.emit()
	editor._options.leather[2].pressed.emit()
	editor._options.metal[4].pressed.emit()
	editor._options.cape_color[0].pressed.emit()
	var chosen: Dictionary = editor._draft.duplicate()
	profile.result = ERR_CANT_CREATE
	editor._save()
	_check(editor.visible and profile.elf_appearance == old, "Save failure rollback")
	profile.result = OK
	editor._save()
	menu._open_elf_customizer()
	_check(editor._draft == chosen and rig.get_meta("appearance") == chosen, "Reopen saved outfit")
	menu.queue_free()
	await process_frame
	profile.free()
	await _check_match(chosen)
	print("Builder wardrobe failures: ", failures)
	quit(1 if failures else 0)


func _check_match(chosen: Dictionary) -> void:
	load("res://view/building_warmup.gd")._ready_for_play = true
	var scene = load("res://view/match.tscn").instantiate()
	scene.map_seed = 817
	scene.extra_humans = 1
	scene.elf_colors = {1:"blue", 3:"gold"}
	scene.elf_looks = {1:chosen, 3:Looks.WARDROBES[1].merged({"hair":chosen.hair})}
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var first = scene.bodies[1].get_meta("rig")
	var second = scene.bodies[3].get_meta("rig")
	var a = first.wardrobe
	var b = second.wardrobe
	_check(first.get_meta("appearance") == chosen, "Match receives saved appearance")
	_check(a._model.mesh == b._model.mesh and a._body != b._body, "Share geometry only")
	_check(a._body.get_shader_parameter("shirt") == Looks.color("shirt",5), "Sleeve colour in match")
	_check(a._mantle.get_shader_parameter("fabric") == Colors.color("blue"), "Use lobby colour for cloak")
	_check(b._body.get_shader_parameter("team") == Colors.color("gold"), "Second player has own team colour")
	_check(scene.bodies[2].get_meta("rig").wardrobe == null, "Troll keeps own equipment")
	scene.queue_free()
	await process_frame

