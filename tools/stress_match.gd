extends SceneTree

# godot --headless --path . --script res://tools/stress_match.gd
# Fixed starting positions for comparable measurements. No drawing or network I/O.
const MatchState := preload("res://simulation/match_state.gd")
const SAMPLES := 300
const LAYOUT := {
	Vector2i.ZERO: "camp", Vector2i(5, 0): "mill", Vector2i(0, 5): "barracks",
	Vector2i(-5, 0): "repair", Vector2i(0, -5): "tower", Vector2i(5, 5): "tower",
	Vector2i(-5, 5): "tower", Vector2i(-5, -5): "tower", Vector2i(5, -5): "tower"
}


func _initialize() -> void:
	_measure.call_deferred()


func _place_base(state: MatchState, player: int, center: Vector2i) -> void:
	for offset: Vector2i in LAYOUT:
		var cell := center + offset
		state._add_building(cell, LAYOUT[offset], player)
		if LAYOUT[offset] in ["camp", "tower"]:
			state.structures[cell].level = 4
	state._rebuild_routes()
	for i in 5:
		state.warband.spawn(state, center + Vector2i(0, 5), player, "infantry", "4")
	for i in 3:
		state.engineers.spawn(state, center + Vector2i(-5, 0), "3")
	for i in 3:
		state.forestry.spawn(state, center + Vector2i(5, 0), "3")


func _measure() -> void:
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	var state := MatchState.new(rules, 0, 817, "highlands", 5, true)
	state.tick = state.preparation_ticks + state._ticks(rules.simulation.endgame_seconds) + 45
	var site := 0
	for player: int in [1, 3, 4, 5, 6, 7]:
		_place_base(state, player, state.terrain.sites[site].camp)
		site += 7
	for i in 2:
		state.warband.spawn(state, state.hunter_camp, 2, "wolf")
	var count := state.units.size() + state.warband.fighters.size() + state.engineers.crew.size() + state.forestry.workers.size()
	print(state.match_phase(), " | map ", state.size, " | units ", count, " | buildings ", state.structures.size(), " | trees ", state.buildings.size() - state.structures.size())
	var samples := PackedInt64Array()
	var total := 0
	var budget := 1000.0 / state.ticks_per_second
	var over_budget := 0
	for i in SAMPLES:
		var start := Time.get_ticks_usec()
		state.step()
		var elapsed := Time.get_ticks_usec() - start
		total += elapsed
		samples.append(elapsed)
		if elapsed > budget * 1000:
			over_budget += 1
	samples.sort()
	print("ms per tick | mean %.2f | p95 %.2f | max %.2f | budget %.2f | over %d/%d" % [
		total / (SAMPLES * 1000.0), samples[ceili(SAMPLES * 0.95) - 1] / 1000.0,
		samples[-1] / 1000.0, budget, over_budget, SAMPLES])
	quit(0 if count == 75 and state.winner.is_empty() else 1)
