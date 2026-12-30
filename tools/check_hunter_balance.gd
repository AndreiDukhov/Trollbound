extends SceneTree

# godot --headless --path . --script res://tools/check_hunter_balance.gd
const MatchState := preload("res://simulation/match_state.gd")
var state: MatchState
var gate: Vector2i
var errors := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _near(actual: float, expected: float, label: String) -> void:
	_check(is_equal_approx(actual, expected), "%s: %f != %f" % [label, actual, expected])


func _equip(items: Array) -> void:
	state.hunter_inventory.fill("")
	for i in items.size():
		state.hunter_inventory[i] = items[i]


func _swing(cell: Vector2i, ticks: int = 20) -> float:
	state.tick += ticks
	var target: Dictionary = state.buildings[cell]
	var before := float(target.health)
	state.hunter_attack = {"cell": cell}
	state._resolve_hunter_hit()
	return before - target.health


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	state = MatchState.new(data, 0, 817)
	state.tick = state.preparation_ticks + 1
	# Keep the entire fixture on the same elevation, outside the healing circle.
	gate = Vector2i.ONE * (state.size >> 1) + Vector2i(-3, 0)
	state._add_building(gate, "gate", 1)
	var hunter = state.units[2]
	hunter.anchor = gate - Vector2i(2, 1)
	hunter.position = hunter.center(hunter.anchor)
	state._update_hunter_memory()
	_progress()
	_gold()
	_siege()
	_leech()
	_towers()
	print("Hunter balance: %d checks, %d errors" % [checks, errors])
	quit(1 if errors else 0)


func _progress() -> void:
	state.hero.earn(41)
	_check(state.hero.level == 1, "Early level")
	state.hero.earn(1)
	_check(state.hero.level == 2 and state.hero.stat_points == 2 and state.hero.ability_points == 2, "Level rewards")
	_check(state.apply_command(2, {"type": "spend_stat", "stat": "attack_speed"}), "Spend a stat point")
	_near(state.hunter_attack_speed(), 1.12, "Attack speed stat")
	state.gold[2] = 1000
	_check(state.apply_command(2, {"type": "buy_stat", "stat": "mana_regeneration"}), "Buy stat")
	_check(state.gold[2] == 0 and state.hero.stat_points == 1, "Separate gold and point costs")
	state.hero.stats.clear()
	state.hero.earn(84)
	for rank in range(1, 4):
		_check(state.apply_command(2, {"type": "learn", "ability": "plunder"}), "Learn plunder")
		_near(state.hero.passive("plunder"), rank * 0.05, "Plunder rank")
		_near(state.hunter_gold_per_damage() * 100.0, 80 + 4 * rank, "Personal gold per 100")
	_near(state.hunter_gold_per_damage(false), 0.8, "Troop gold not boosted")
	state.hero.ability_points = 1
	_check(not state.apply_command(2, {"type": "learn", "ability": "lifesteal"}), "Retired passive")
	_check(not state.apply_command(2, {"type": "learn", "ability": "plunder"}), "Maximum plunder rank")


func _gold() -> void:
	var building: Dictionary = state.buildings[gate]
	for i in 10:
		building.health = 300.0
		state._hit_structure(gate, 115)
	_check(state.gold[2] == 920, "Repaired gate still earns personal gold")
	# From level 3, 280 XP spends 126 on level 4 and leaves 154.
	_check(state.hero.level == 4, "No bonus levels from plunder")
	_near(state.hero.xp, 154, "No bonus XP")
	state.resolve_unit_attack(2, {"cell": gate}, 230.0, "wolf")
	_check(state.gold[2] == 1000, "Wolf can earn base gold only")
	state.units[1].health = 400
	state.resolve_unit_attack(2, {"target_player": 1}, 100, "wolf")
	state._hit_elf(1, 100)
	_check(state.gold[2] == 1172, "Wolf and troll against builder")
	var soldier = state.spawn_crew_unit(gate, 4.0, 400)
	state.warband._register_fighter(soldier, 1, "infantry", 1)
	var id: int = state.warband.fighters.keys()[0]
	state.resolve_unit_attack(2, {"target_worker": id}, 100, "goblin_wave")
	state._hit_crew_member(id, 100)
	_check(state.gold[2] == 1344, "Goblin and troll against soldier")
	_equip(["blood_contract"])
	state.units[2].health = 100
	_check(state.apply_command(2, {"type": "cast", "ability": "strike", "cell": gate}), "Strike gate")
	_check(state.gold[2] == 1344 + floori(42.0 / 1.15 * 0.92), "Plunder on direct ability")
	_near(state.units[2].health, 100.0, "Ability must not heal")
	state.hero.passives.clear()


func _siege() -> void:
	var b: Dictionary = state.buildings[gate]
	b.level = 15
	b.health = state.building_max_health(b)
	_equip(["caldera_maul", "citadel_maul", "sunder_spear"])
	_near(state.building_armor_reduction(b), 86.0 / 186.0, "Highest penetration only")
	var impacts := 0
	while state.buildings.has(gate) and impacts < 20:
		var damage := _swing(gate)
		impacts += 1
		_near(damage, (479.0 * 0.4 + (220 if impacts % 3 == 0 else 0)) / 1.86, "T15 impact")
	_check(impacts == 12, "T15 gate with all three items")
	state._add_building(gate, "gate", 1)
	b = state.buildings[gate]
	b.health = 10000.0
	_equip(["crimson_reaper", "duelist_fang", "hammer"])
	_near(state.hunter_critical_chance(), 1.0, "Critical chance capped at 100%")
	state.hero.passives.siege = 3
	_near(state.building_armor_reduction(b), 9.0 / 109.0, "40% penetration cap")
	var base := state.hunter_attack_power() * 0.4 * 1.12
	for i in 3:
		_near(_swing(gate), (base * 1.65 + (12 if i == 2 else 0)) / 1.09, "Gate crit, independent maul")
	for i in 3:
		_near(_swing(gate, 2), base * 1.65 / 1.09, "Maul cooldown")
	var wall := gate - Vector2i(0, 3)
	state._add_building(wall, "wall", 1)
	state.buildings[wall].health = 10000.0
	_swing(gate)
	_swing(gate)
	_near(_swing(wall), base, "Wall cannot crit or inherit a chain")
	_near(_swing(gate), base * 1.65 / 1.09, "Resume on a different target")
	_swing(gate)
	_near(_swing(gate, 61), base * 1.65 / 1.09, "Reset after three seconds")
	state._remove_building(wall)
	state.hero.passives.clear()
	state._add_building(wall, "tower", 1)
	state.buildings[wall].health = 10000.0
	_near(_swing(wall), state.hunter_attack_power(), "Tower cannot crit")
	state._remove_building(wall)
	state.units[1].health = 2000
	state.units[1].position = state.units[2].position + Vector2.UP
	state.hunter_attack = {"target_player": 1}
	state._resolve_hunter_hit()
	_near(2000.0 - state.units[1].health, state.hunter_attack_power() * 1.65, "Builder crit")


func _leech() -> void:
	var hunter = state.units[2]
	var b: Dictionary = state.buildings[gate]
	_equip(["blood_contract", "heart", "blood_crest", "vampire_fang"])
	hunter.health = 50
	state._hit_elf(1, 100)
	state.resolve_unit_attack(2, {"cell": gate}, 120, "wolf")
	state._hit_structure(gate, 150, true)
	_near(hunter.health, 50, "No leech on heroes, troops or spells")
	b.shield_power = 0.5
	b.shield_until = state.tick + 100
	var impact := _swing(gate)
	_near(impact, 49.0 * 0.4 * 0.5 / 1.15, "Mitigation before healing")
	_near(hunter.health, 50 + impact * 0.22, "Strongest leech only")
	b.shield_until = 0
	_equip(["blood_contract", "caldera_maul", "mountain_bane", "crimson_reaper", "duelist_fang"])
	_swing(gate, 2)
	_swing(gate, 2)
	_near(hunter.health, 95, "Rolling healing budget")
	_swing(gate, 15)
	_near(hunter.health, 95, "No extra healing at tick 19")
	state.hero.passives.plunder = 3
	state.gold[2] = 0
	state._damage_gold = 0.0
	b.health = 10.0
	_swing(gate)
	_near(hunter.health, 97.2, "No overkill leech")
	_check(state.gold[2] == 13, "No overkill gold or plunder on destruction award")
	state._add_building(gate, "wall", 1)
	_equip(["heart"])
	hunter.health = state.hunter_max_health() - 0.1
	_swing(gate)
	_near(hunter.health, state.hunter_max_health(), "Wall leech capped at full health")


func _towers() -> void:
	_equip(["mana_shard", "mana_stone", "mana_star", "thunder_grips", "seven_winds"])
	_near(state.hunter_mana_regeneration(), 15.2, "Stacked mana regeneration")
	_near(state.hunter_attack_speed(), 6.0, "Stacked T5 speed")
	var frost := gate + Vector2i(0, 3)
	state._add_building(frost, "frost", 1)
	state.buildings[frost].level = 6
	state._step_buildings()
	_near(state.hunter_attack_speed(), 6.0 * (1.0 - 0.56 * 0.22), "Frost under T5 gear")
	state.hero.skills.berserk = 1
	_check(state.apply_command(2, {"type": "cast", "ability": "berserk"}), "Berserk")
	var mana_before: float = state.units[2].mana
	state._add_building(gate - Vector2i(0, 3), "arcane", 1)
	state._step_buildings()
	_near(state.units[2].mana, mana_before - 9, "Arcane tower mana burn")
	_near(state.hunter_attack_speed(), 6.0 * (1.35 - 0.56 * 0.22), "Arcane fire does not dispel berserk")
