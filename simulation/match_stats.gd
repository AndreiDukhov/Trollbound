extends RefCounted

# Accumulate at the point of resolution, independently of camera, fog and
# short-lived HUD events. No wall clock, display names or client IDs here.
const PERIOD := 30
const FIELDS := ["damage", "received", "kills", "deaths", "troops", "losses", "tower",
	"siege", "gates", "destroyed", "breaches", "lost", "repairs", "gold", "wood", "crystals",
	"bounty", "camp_gold", "built", "upgrades", "research", "trained", "summons", "casts"]
var rows := {}
var effect_owner := {}
var _samples: Array = []


func register(player: int) -> void:
	var row := {"id": player, "gate_tier": 0, "camp_tier": 1 if player == 2 else -1}
	for key in FIELDS:
		row[key] = 0
	rows[player] = row


func add(player: int, key: String, amount: float = 1.0) -> void:
	if amount > 0.0 and rows.has(player):
		rows[player][key] += amount


func track_tier(building: Dictionary) -> void:
	if building.kind not in ["gate", "camp", "hunter_camp"]:
		return
	var row: Dictionary = rows[building.owner]
	var key := "gate_tier" if building.kind == "gate" else "camp_tier"
	row[key] = maxi(row[key], building.level)


func hit(source: int, victim: int, amount: float, kind: String, fatal: bool, tower := false) -> void:
	if amount <= 0.0:
		return
	add(source, "damage", amount)
	add(victim, "received", amount)
	if tower:
		add(source, "tower", amount)
	if kind == "player":
		if fatal:
			add(source, "kills")
			add(victim, "deaths")
	elif kind == "crew":
		if fatal:
			add(source, "troops")
			add(victim, "losses")
	else:
		add(source, "siege", amount)
		if kind == "gate":
			add(source, "gates", amount)
			if fatal:
				add(source, "breaches")
		if fatal:
			add(source, "destroyed")
			add(victim, "lost")


func hunter_damage(hunter, amount: float, owner: int, periodic: bool, tick: int, tower: bool) -> void:
	if not periodic:
		hit(owner, 2, amount, "player", hunter.health <= 0.0, tower)
		return
	# Fire and poison are resolved together by the combat simulation. Split the
	# actual HP loss proportionally, awarding the last hit only once.
	var fire: float = hunter.effect("burn", tick)
	var poison: float = hunter.effect("poison", tick)
	if fire + poison <= 0.0:
		return
	var burning := amount * fire / (fire + poison)
	hit(effect_owner.get("burn", 0), 2, burning, "player", hunter.health <= 0.0 and fire >= poison, true)
	hit(effect_owner.get("poison", 0), 2, amount - burning, "player", hunter.health <= 0.0 and fire < poison, true)


func completed(owner: int, job: String) -> void:
	match job:
		"research": add(owner, "research")
		"upgrade", "specialize": add(owner, "upgrades")
		"hire_champion", "hire_leader": add(owner, "summons")
		"hire_woodcutter", "hire_engineer", "hire_infantry", "hire_wolf": add(owner, "trained")


func _sample(seconds: int) -> Array:
	var sample := [seconds]
	for row: Dictionary in rows.values():
		sample.append(roundi(row.damage))
		sample.append(roundi(row.gold))
	return sample


func sample(seconds: int) -> void:
	if seconds % PERIOD == 0:
		_samples.append(_sample(seconds))


func snapshot(seconds: int, only_player := 0) -> Dictionary:
	var players := []
	for id: int in rows:
		if only_player != 0 and id != only_player:
			continue
		var copy: Dictionary = rows[id].duplicate()
		for key in FIELDS:
			copy[key] = roundi(copy[key])
		players.append(copy)
	var samples := []
	if only_player == 0:
		samples = _samples.duplicate(true)
		if not samples.is_empty() and samples.back()[0] == seconds:
			samples.pop_back()
		samples.append(_sample(seconds))
	return {"seconds": seconds, "players": players, "samples": samples}

