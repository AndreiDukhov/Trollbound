extends SceneTree

# godot --headless --path . --script res://tools/check_match_stats.gd
const MatchState := preload("res://simulation/match_state.gd")
const Archive := preload("res://data/match_archive.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var state := MatchState.new(data, 0, 817, "small", 1, true)
	var stats := state.match_stats
	var human: Dictionary = stats.rows[1]
	var troll: Dictionary = stats.rows[2]
	var ally: Dictionary = stats.rows[3]
	_check(stats.rows.size() == 3 and human.gold == 0 and troll.gold == 0, "Test resources aren't income")
	_check(state._team_order(1, {"type":"transfer", "recipient":3, "resource":"gold", "amount":50}), "Transfer")
	_check(ally.gold == 0, "Received funds aren't income")
	var gate := Vector2i.ONE * (state.size >> 1) + Vector2i(-3, 0)
	state.record_income(gate, 1, "wood", 26)
	state.record_income(gate, 1, "gold", 12)
	state.record_income(gate, 1, "crystals", 7)
	_check(human.wood == 26 and human.gold == 12 and human.crystals == 7, "Resource income")
	state.tick = state.preparation_ticks + 1
	state._add_building(gate, "gate", 1)
	var building: Dictionary = state.buildings[gate]
	building.shield_until = state.tick + 10
	building.shield_power = 0.75
	var hp := float(building.health)
	var wallet := int(state.gold[2])
	state._hit_structure(gate, 40)
	var dealt := hp - float(building.health)
	_check(dealt > 0 and dealt <= 10 and is_equal_approx(troll.gates, dealt), "Gate mitigation")
	_check(state._repair_once(gate, 1, 2000, false) and is_equal_approx(human.repairs, dealt), "Actual HP repaired")
	_check(not state._repair_once(gate, 1) and is_equal_approx(human.repairs, dealt), "No credit at full HP")
	state._hit_structure(gate, 1e6)
	_check(is_equal_approx(troll.damage, hp + dealt) and is_equal_approx(troll.damage, human.received), "Repeated hits and overkill")
	_check(troll.damage == troll.siege and troll.gates == troll.siege, "Damage breakdown")
	_check(troll.breaches == 1 and troll.destroyed == 1 and human.lost == 1, "Gate destruction")
	_check(troll.gold == state.gold[2] - wallet and troll.bounty > 0 and troll.bounty < troll.gold, "Damage gold vs. other rewards")
	state._add_building(gate, "gate", 1)
	state.upgrades[gate] = {"job":"upgrade", "key":"", "remaining":2}
	state._step_development()
	_check(human.upgrades == 0, "Unfinished upgrade")
	state._step_development()
	_check(human.upgrades == 1, "Completed upgrade")
	state._remove_building(gate)
	_check(human.gate_tier == 2, "Best gate tier persists after destruction")
	_check(human.lost == 1 and troll.destroyed == 1, "Dismantling isn't a combat loss")
	state.upgrades[state.hunter_camp] = {"job":"upgrade", "key":"", "remaining":1}
	state._step_development()
	var camp: Dictionary = state.buildings[state.hunter_camp]
	var previous_gold := float(troll.gold)
	state._collect_building_income(state.hunter_camp, camp, 2, "gold")
	_check(troll.camp_tier == 2 and troll.camp_gold > 0 and troll.gold == previous_gold + troll.camp_gold, "Camp income included once")
	state.order_completed.emit(1, "research")
	state.order_completed.emit(1, "hire_infantry")
	state.order_completed.emit(1, "hire_champion")
	_check(human.research == 1 and human.trained == 1 and human.summons == 1, "Orders")
	_check(state.warband.spawn(state, state.hunter_camp, 2, "wolf"), "Spawn a wolf")
	var wolf: int = state.warband.fighters.keys().front()
	state._hit_crew_member(wolf, 1e6, 1, true, 1, true)
	_check(human.troops == 1 and troll.losses == 1 and human.kills == 0, "Troops separated from players")
	state._hit_elf(3, 1e6)
	state._hit_elf(3, 1e6)
	_check(ally.deaths == 1 and troll.kills == 1, "Only one kill per life")
	_check(state.warband.spawn_leader(state, state.hunter_camp, 3), "Summon a wolf leader")
	state.resolve_unit_attack(2, {"target_player":1}, 6, "wolf", 3)
	_check(ally.damage == 6, "Credit the wolf leader's controller")
	state._hit_crew_member(state.warband.leaders[3], 1e6, 1, true, 1, true)
	_check(ally.deaths == 2 and human.kills == 1 and troll.losses == 1, "Leader counts as player")
	var hunter = state.units[2]
	var before := float(hunter.health)
	state._damage_hunter(10, false, false, "tower", 3)
	_check(is_equal_approx(ally.tower, before - hunter.health), "Tower credit")
	hunter.apply_effect("burn", 3, state.tick + 10)
	hunter.apply_effect("poison", 1, state.tick + 10)
	stats.effect_owner = {"burn":1, "poison":3}
	hunter.health = 12.0
	var fire_before := float(human.tower)
	var poison_before := float(ally.tower)
	state._damage_hunter(100, true, true)
	_check(human.tower - fire_before == 9 and ally.tower - poison_before == 3, "Split periodic damage")
	_check(troll.deaths == 1 and human.kills == 2 and ally.kills == 0, "One kill for concurrent effects")
	state._check_victory()
	stats.sample(29)
	stats.sample(30)
	var snapshot := stats.snapshot(30)
	_check(snapshot.samples.size() == 2 and snapshot.samples[1][3] == roundi(troll.damage), "Stable chart columns and last point")
	var view := {"simulation":state, "active_player":3, "map_id":"small", "online_match":false,
		"solo_test_mode":true, "elf_colors":{3:"blue"}}
	var personal := Archive.capture(view, true)
	_check(personal.players.size() == 1 and personal.players[0].id == 3 and personal.samples.is_empty(), "No other player's stats in live view")
	state.hunter_inventory[0] = "hammer"
	var result := Archive.capture(view)
	state.hunter_inventory[0] = ""
	_check(result.players[1].items[0].key == "hammer" and result.players[1].level == state.hero.level, "Snapshot equipped artifacts")
	_check(result.players[2].role == "Вожак", "Last role persists after death")
	_check(result.players[0].gpm == roundi(12.0 * 60 * state.ticks_per_second / state.tick), "Income per minute")
	_check(result.mode == "test" and result.winner == "builders" and result.players.size() == 3, "Final report")
	_check(Archive._valid_entry(result) and not Archive._valid_entry(personal), "Only complete results can be opened from history")
	snapshot.samples[0][1] = -1
	snapshot.players[0].gold = -1
	_check(human.gold == 12 and stats.snapshot(31).samples[0][1] == 0, "Report is independent of the simulation")
	print("Match statistics: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
