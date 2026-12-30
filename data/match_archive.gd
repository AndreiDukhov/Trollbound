extends RefCounted

const Colors := preload("res://data/player_colors.gd")
const PATH := "user://match_history_v1.dat"
const LIMIT := 20


static func capture(game, personal := false) -> Dictionary:
	var state = game.simulation
	var local_id: int = game.active_player
	var report: Dictionary = state.match_stats.snapshot(floori(float(state.tick) / state.ticks_per_second),
		local_id if personal else 0)
	report["local"] = local_id
	report["date"] = Time.get_datetime_string_from_system(false, true).left(16)
	report["map"] = state.content.map.presets.get(game.map_id, state.content.map.presets.small).name
	report["mode"] = "lan" if game.online_match else ("test" if game.solo_test_mode else "solo")
	report["winner"] = state.winner
	for row: Dictionary in report.players:
		var id: int = row.id
		row["gpm"] = roundi(60.0 * row.gold * state.ticks_per_second / state.tick) if state.tick > 0 else 0
		row["items"] = []
		if id == 2:
			row["level"] = state.hero.level
		var bag: Array = state.hunter_inventory if id == 2 else state.elf_inventories.get(id, [])
		var catalog: Dictionary = state.content.items if id == 2 else state.content.elf_supplies
		for key: String in bag:
			if catalog.has(key):
				row.items.append({"key":key, "title":catalog[key].name, "tier":int(catalog[key].get("tier", 1))})
		row["name"] = ""
		if game.online_match:
			var peer: Variant = game.lan.seats.find_key(id)
			if peer != null:
				row.name = game.lan.display_name(peer)
		row["role"] = "Тролль" if id == 2 else "Человек"
		if state.warband.champions.has(id):
			row.role = "Герой"
		elif row.get("was_leader", false):
			row.role = "Вожак"
		row["color"] = Color("#ff805b") if id == 2 else Colors.color(game.elf_colors.get(id, "jade"))
	return report


static func read_all(path := PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var value: Variant = file.get_var(false)
	if not value is Array:
		return []
	return value.filter(_valid_entry)


static func _valid_entry(entry: Variant) -> bool:
	if not entry is Dictionary or not entry.has_all(["players", "samples", "seconds", "winner", "map", "date", "mode", "local"]):
		return false
	if not entry.players is Array or entry.players.is_empty() or not entry.samples is Array or entry.samples.is_empty():
		return false
	if entry.mode not in ["lan", "test", "solo"] or entry.winner not in ["hunter", "builders"]:
		return false
	for row in entry.players:
		if not row is Dictionary or not row.has_all(["id", "name", "role", "color", "gpm", "items", "camp_tier", "gate_tier"]):
			return false
		if not row.has_all(preload("res://simulation/match_stats.gd").FIELDS) or (row.id == 2 and not row.has("level")):
			return false
	for sample in entry.samples:
		if not sample is Array or sample.size() != 1 + 2 * entry.players.size():
			return false
	return true


static func remember(report: Dictionary, path := PATH) -> bool:
	if report.winner.is_empty():
		return false
	var history := read_all(path)
	history.push_front(report)
	if history.size() > LIMIT:
		history.resize(LIMIT)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(history, false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"),
		ProjectSettings.globalize_path(path)) == OK

