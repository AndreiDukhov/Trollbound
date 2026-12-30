extends SceneTree

# godot --headless --path . --script res://tools/check_match_rules.gd
const Rules := preload("res://network/room_rules.gd")
const MatchState := preload("res://simulation/match_state.gd")
const Tech := preload("res://view/technology_data.gd")
var errors := 0
var events := []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		errors += 1


func _run() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var options := Rules.DEFAULTS.duplicate()
	_check(Rules.valid(options), "Invalid defaults")
	options.capacity = 8
	_check(not Rules.valid(options), "Room has more than seven slots")
	options.merge({"capacity": 4, "preparation": 90, "gold": 500, "wood": 25, "crystals": 10, "troll_gold": 1000}, true)
	_check(Rules.valid(options), "Cannot select custom rules")
	var normal := MatchState.new(content, 0, 817, "small")
	_check(normal.preparation_ticks == normal.ticks_per_second * content.map.presets.small.preparation_seconds, "Map countdown")
	var state := MatchState.new(content, 0, 817, "small", 2, false, options)
	_check(state.preparation_ticks == 90 * state.ticks_per_second, "Custom countdown")
	for id in [1,3,4]:
		_check(state.gold[id] == 500 and state.wood[id] == 25 and state.crystals[id] == 10, "Builder funds")
	_check(state.gold[2] == 1000 and state.wood[2] == 0 and state.crystals[2] == 0, "Troll funds")
	_check(normal.gold[1] == content.simulation.starting_builder_gold and normal.wood[1] == 0, "Rules leaked into solo")
	var tree := Tech.new()
	var site: Vector2i = state.terrain.sites[0].camp
	var gate := site + Vector2i(4, 0)
	state._add_building(site, "camp", 1)
	state._add_building(gate, "gate", 1)
	tree.refresh(state, 1)
	_check(tree.card_for("camp:1").available and not tree.card_for("camp:2").available, "Gate requirements")
	_check(tree.card_for("camp:1").price == state.building_order_info(1, site, "upgrade_building").price, "Upgrade price")
	state.structures[site].level = 3
	var tower := site + Vector2i(-4, 0)
	state._add_building(tower, "tower", 1)
	tree.refresh(state, 1)
	_check(not tree.card_for("arcane").available, "Magic tower without research")
	state.research[1]["arcane_unlock"] = 1
	_check(tree.card_for("arcane").available, "Magic tower locked after research")
	_check(tree.card_for("tower:1").owned, "Missing T1 tower on the specialization page")
	state.structures[tower].level = 2
	tree.refresh(state, 1)
	_check(not tree.card_for("arcane").available, "Cannot specialise a T2 tower")
	_check(not tree.card_for("tower:1").owned, "T2 tower incorrectly shown as eligible for specialization")
	state.battle_notice.connect(func(kind: String, player: int, point: Vector2, detail: String) -> void:
		events.append([kind, player, point, detail]))
	state._remove_building(gate)
	_check(events.is_empty(), "Manual demolition sent a combat warning")
	state._add_building(gate, "gate", 1)
	state._hit_structure(gate, 99999.0)
	state._hit_elf(3, 99999.0, false)
	state._hit_elf(3, 99999.0)
	var lab := site + Vector2i(0, -4)
	state._add_building(lab, "research", 1)
	state.upgrades[lab] = {"job":"research", "remaining":1, "key":"damage", "owner":1}
	state._step_development()
	_check(events.size() == 3 and events[0][0] == "gate" and events[1][0] == "ally" and events[2][3] == "damage", "Event sequence")
	for owner in [1,2]:
		tree.refresh(state, owner)
		for page in (["outpost"] if owner == 2 else ["settlement","towers","army","studies"]):
			for branch in tree.branches(page):
				for key in [branch[0]] + branch[1]:
					var item := tree.card_for(key)
					_check(not item.title.is_empty(), "Missing technology: " + key)
					for need in item.needs:
						_check(not tree.card_for(need.id).title.is_empty(), "Missing prerequisite: " + need.id)
	print("Room rules, notices, technology: %d errors" % errors)
	quit(1 if errors else 0)
