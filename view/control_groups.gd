extends RefCounted

const LIMIT := 64
var slots := {}
var cells: Array[Vector2i] = []
var last := -1
var last_ms := 0
var _rings: Array[MeshInstance3D] = []


func click(game, additive: bool, matching: bool) -> void:
	var cell: Vector2i = game.selected_building.get_meta("anchor")
	var b: Dictionary = game.simulation.buildings[cell]
	if not additive or matching:
		cells.clear()
	if b.owner != game.active_player:
		cells.clear()
		return
	if matching:
		for other: Vector2i in game.simulation.structures:
			var candidate: Dictionary = game.simulation.structures[other]
			if candidate.owner == b.owner and candidate.kind == b.kind and game._inside_selection(game.get_viewport().get_visible_rect(), game.building_bodies[other]):
				cells.append(other)
				if cells.size() == LIMIT:
					break
	elif cells.has(cell):
		cells.erase(cell)
	elif cells.size() < LIMIT:
		cells.append(cell)
	game.selected_building = null if cells.is_empty() else game.building_bodies[cells[0]]


func box(game, bounds: Rect2, additive: bool) -> void:
	if not additive:
		cells.clear()
	for cell: Vector2i in game.simulation.structures:
		if cells.size() == LIMIT:
			break
		if game.simulation.structures[cell].owner == game.active_player and not cells.has(cell) and game._inside_selection(bounds, game.building_bodies[cell]):
			cells.append(cell)
	if not cells.is_empty():
		game.selected_building = game.building_bodies[cells[0]]


func shortcut(game, event: InputEventKey) -> bool:
	var number := event.keycode - KEY_0
	if number < 1 or number > 9 or event.alt_pressed or event.shift_pressed:
		return false
	var slot: int = 10 * game.active_player + number
	var notice: Label = game.get_node("HUD/Status")
	if event.ctrl_pressed:
		last = -1
		var main: bool = game.selected_player == game.active_player
		if not main and game.selected_squad.is_empty() and cells.is_empty():
			slots.erase(slot)
			notice.text = tr("Группа %d очищена") % number
		else:
			slots[slot] = {"main":main, "members":game.selected_squad.duplicate(), "cells":cells.duplicate()}
			notice.text = tr("Группа %d сохранена") % number
		return true
	if not slots.has(slot):
		return false
	var group: Dictionary = slots[slot]
	var living := PackedInt32Array()
	var center := Vector2.ZERO
	var count := 0
	for id: int in group.members:
		if game._can_select_crew(id):
			living.append(id)
			center += game.simulation.crew_member(id).unit.position
			count += 1
	var buildings: Array[Vector2i] = []
	for cell: Vector2i in group.cells:
		var b: Dictionary = game.simulation.buildings.get(cell, {})
		if b.get("owner") == game.active_player and game.building_bodies.has(cell):
			buildings.append(cell)
			center += game.simulation.hunter_building_point(cell, b.kind)
			count += 1
	if group.main:
		center += game.simulation.units[game.active_player].position
		count += 1
	if count == 0:
		slots.erase(slot)
		notice.text = tr("Группа %d пуста") % number
		return true
	game._cancel_build()
	game.tactics.close_panel()
	game.aimed_order = ""
	game.aimed_ability = ""
	game.selected_engineer = 0
	game.selected_player = game.active_player if group.main else 0
	game.selected_squad = living
	cells = buildings
	game.selected_building = game.building_bodies[cells[0]] if not cells.is_empty() else null
	var now := Time.get_ticks_msec()
	if last == slot and now - last_ms <= 420:
		game.camera.set_focus(center / count)
	last = slot
	last_ms = now
	notice.text = tr("Группа %d  ·  %d") % [number, count]
	return true


func refresh(game) -> void:
	if game.selected_building == null:
		cells.clear()
	for i in range(cells.size() - 1, -1, -1):
		if game.simulation.buildings.get(cells[i], {}).get("owner") != game.active_player:
			cells.remove_at(i)
	for i in maxi(0, cells.size() - 1):
		var cell := cells[i + 1]
		if i >= _rings.size():
			_rings.append(game._add_mesh(game, game.ring.mesh, game.ring.material_override))
		var area: Rect2i = game.simulation._building_area(cell, game.simulation.buildings[cell].kind)
		var marker := _rings[i]
		marker.position = game._world(Rect2(area).get_center()) + Vector3.UP * 0.06
		marker.scale = Vector3(area.size.x, 1, area.size.y)
		marker.show()
	for i in range(maxi(0, cells.size() - 1), _rings.size()):
		_rings[i].hide()
