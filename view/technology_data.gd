extends RefCounted

const Development := preload("res://simulation/development.gd")
const STAFF := {"woodcutter":"mill", "infantry":"barracks", "engineer":"repair"}
var state
var player: int
var levels := {}
var _base_tower := false


func refresh(simulation, owner: int) -> void:
	state = simulation
	player = owner
	levels.clear()
	_base_tower = false
	for building: Dictionary in state.structures.values():
		if building.owner != player:
			continue
		var kind: String = building.kind
		levels[kind] = maxi(levels.get(kind, -1), building.level)
		if kind == "tower" and building.level == 1:
			_base_tower = true


func branches(page: String) -> Array:
	var result := []
	match page:
		"settlement":
			result = [["builder", ["camp","gate","wall","tower","mill","barracks"]], ["camp:2", ["mine","crystal","research","elf_shop","watch","repair"]]]
		"army":
			for crew: String in STAFF:
				var members := []
				for tier: String in _tiers(crew):
					members.append(crew + ":" + tier)
				if crew == "infantry":
					members.append("champion")
				result.append([STAFF[crew], members])
		"towers":
			result = [["tower:1", ["cannon","frost","fire"]], ["study:arcane_unlock", ["arcane"]], ["study:poison_unlock", ["poison"]]]
		"studies":
			for level in range(1, 4):
				var studies := []
				for key: String in state.content.research:
					if state.research_lab_level(key, 0) == level:
						studies.append("study:" + key)
				result.append(["research:%d" % level, studies])
		"outpost":
			for level in range(1, int(state.content.buildings.hunter_camp.max_level) + 1):
				var rewards := []
				if level <= state.hunter_outpost.max_shop_tier:
					rewards.append("artefacts:%d" % level)
				if level == 1:
					rewards.append_array(["wolves", "wolf_leader"])
				if str(level) in state.content.military.goblins.tiers:
					rewards.append("goblin_wave:%d" % level)
				result.append(["hunter_camp:%d" % level, rewards])
	return result


func _tiers(crew: String) -> Dictionary:
	match crew:
		"woodcutter": return state.content.forestry.tiers
		"engineer": return state.content.engineers.tiers
	return state.content.military.infantry.tiers


func _require(card: Dictionary, key: String, level: int, exact := false) -> void:
	var title := tr(state.content.buildings[key].name) + " T%d" % level
	var met := int(levels.get(key, -1)) >= level
	if exact:
		met = _base_tower
	card.needs.append({"id": key + ":" + str(level), "title": title, "met": met})


func _building(card: Dictionary, kind: String, tier: String) -> void:
	var definition: Dictionary = state.content.buildings[kind]
	var first := int(definition.get("starting_level", 1))
	var current := int(levels.get(kind, -1))
	var last := int(definition.get("max_level", 6)) if definition.has("upgrade_cost") or definition.has("upgrade_cost_per_level") else first
	var level := clampi(int(tier) if tier != "" else current + 1, first, last)
	card.title = tr(definition.name)
	card.description = tr(definition.get("description", ""))
	card.first = first
	card.last = last
	card.level = level
	card.owned = current >= level
	card.badge = "T%d" % current if current >= 0 else ""
	if kind == "tower" and level == 1:
		card.owned = _base_tower
		card.description += "\n" + tr("Специализация доступна только башне I уровня")
	if level > first:
		card.price = Development.upgrade_price(definition, level)
		_require(card, kind, level - 1)
		var needs := Development.upgrade_requirements(kind, definition, level)
		for parent: String in needs:
			_require(card, parent, needs[parent])
	else:
		card.price = state._price(definition)
		if definition.has("tech"):
			_require(card, "camp", definition.tech)
		if definition.get("specialization", false):
			_require(card, "tower", 1, true)
			var key: String = definition.get("research_key", "")
			if not key.is_empty():
				card.needs.append({"id": "study:" + key, "title": tr(state.content.research[key].name), "met": state.research_rank(player, key) > 0})


func card_for(id: String) -> Dictionary:
	var kind := id.get_slice(":", 0)
	var tier := id.get_slice(":", 1)
	var card := {"id": id, "title": "", "description": "", "icon": kind, "needs": [],
		"price": {}, "level": -1, "owned": false, "badge": "", "queued": false}
	if kind in state.content.buildings:
		_building(card, kind, tier)
	elif kind == "study":
		var study: Dictionary = state.content.research[tier]
		var rank: int = state.research_rank(player, tier)
		var next: int = state.projected_research_rank(player, tier)
		card.icon = id
		card.title = tr(study.name)
		card.owned = study.get("once", false) and rank > 0
		card.queued = next > rank
		card.badge = "×%d" % rank if rank else ""
		card.description = tr(study.description)
		if not study.get("once", false):
			card.description += "\n" + tr("Изучено рангов: %d. Каждый следующий стоит вдвое дороже.") % rank
		var target := 0 if study.get("once", false) else next
		_require(card, "research", state.research_lab_level(tier, target))
		card.price = state.research_price(player, tier, target)
	elif kind in STAFF:
		var unit: Dictionary = _tiers(kind)[tier]
		card.title = tr(unit.name)
		card.icon = kind + "_" + tier
		_require(card, STAFF[kind], 1 if kind == "woodcutter" else int(tier))
		for parent: String in unit.get("requires", {}):
			_require(card, parent, unit.requires[parent])
		card.price = state._price(unit)
		if kind == "woodcutter":
			card.description = tr("Приносит %d дерева за рейс.") % unit.load
		elif kind == "engineer":
			card.description = tr("Ремонтирует союзные сооружения. Сила ремонта: %d.") % unit.repair
		else:
			card.description = tr("%d ХП · %d урона · %d брони") % [unit.health, unit.damage, unit.get("armor", 0)]
	elif kind == "builder":
		card.title = tr("Строитель")
		card.description = tr("Начните с ратуши и ворот. Улучшайте ворота, чтобы развивать поселение.")
		card.icon = "elf"
		card.owned = true
	elif kind == "artefacts":
		card.title = tr("Артефакты Т%d") % int(tier)
		card.icon = "stat:power"
		card.description = tr("Открывает Т%d во всех лавках тролля.") % int(tier)
		_require(card, "hunter_camp", int(tier))
	elif kind == "goblin_wave":
		var squad: Dictionary = state.content.military.goblins.tiers[tier]
		card.title = tr(squad.name)
		card.description = tr("Отряд идёт к флажку крепости. Перезарядка: %d с.") % state.content.military.goblins.cooldown
		_require(card, "hunter_camp", int(tier))
	else:
		var unit: Dictionary = state.content.military[kind]
		card.title = tr("Герой") if kind == "champion" else tr(unit.name)
		card.price = state._price(unit)
		card.icon = "champion" if kind == "champion" else "wolf"
		card.description = tr("Требуется согласие погибшего игрока.") if kind != "wolves" else tr("Лимит отряда: %d") % unit.limit
		if kind == "champion":
			_require(card, "barracks", 3)
		else:
			_require(card, "hunter_camp", 1)
	card.available = card.needs.all(func(req: Dictionary) -> bool: return req.met)
	return card
