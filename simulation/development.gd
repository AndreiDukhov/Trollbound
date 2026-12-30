extends RefCounted


static func upgrade_requirements(kind: String, definition: Dictionary, target: int) -> Dictionary:
	if kind == "wall" and target >= 3:
		return {"camp": ceili(float(target) / 2.0)}
	return definition.get("upgrade_requirements", {}).get(str(target), {})


static func upgrade_price(definition: Dictionary, target: int) -> Dictionary:
	var step := target - int(definition.get("starting_level", 1))
	return {
		"gold": int(definition["upgrade_cost_per_level"]) * step if definition.has("upgrade_cost_per_level") else int(definition["upgrade_cost"]),
		"wood": int(definition.get("upgrade_wood_cost_per_level", 0)) * step,
		"crystals": int(definition.get("upgrade_crystals_per_level", 0)) * step,
	}


static func plan(state, owner: int, cell: Vector2i, action: String, key: String, projected: bool = false) -> Dictionary:
	var building: Dictionary = state.buildings.get(cell, {})
	if building.get("owner") != owner:
		return {"error": state.tr("Выбери своё сооружение")}
	var kind: String = building["kind"]
	if owner == 2:
		if kind != "hunter_camp" or action not in ["hire_wolf", "hire_leader", "upgrade_building"]:
			return {"error": state.tr("Выбери крепость тролля")}
		if not state.hunt_started():
			return {"error": state.tr("Доступно после начала охоты")}
	var level := int(building["level"])
	var pending: Array = state.building_orders.get(cell, []) if projected else []
	var running: Dictionary = state.upgrades.get(cell, {}) if projected else {}
	if projected:
		level += int(running.get("job") == "upgrade")
		if action == "upgrade_building" and running.get("job") == "specialize":
			kind = running["key"]
		for order: Dictionary in pending:
			level += int(order["job"] == "upgrade")
			if action == "upgrade_building" and order["job"] == "specialize":
				kind = order["key"]
	var definition: Dictionary = state.content["buildings"][kind]
	var duration: int = state.upgrade_duration()
	var price: Dictionary
	var job := action
	var requirement := ""
	match action:
		"upgrade_building", "upgrade_camp":
			if action == "upgrade_camp" and kind != "camp":
				return {"error": state.tr("Выбери ратушу")}
			if level >= int(definition.get("max_level", 6)):
				return {"error": state.tr("Максимальный уровень уже достигнут или заказан")}
			if not definition.has("upgrade_cost") and not definition.has("upgrade_cost_per_level"):
				return {"error": state.tr("Здание не улучшается")}
			requirement = _requirement_error(state, owner, upgrade_requirements(kind, definition, level + 1))
			price = upgrade_price(definition, level + 1)
			job = "upgrade"
		"research":
			var study: Dictionary = state.content["research"].get(key, {})
			if kind != "research" or study.is_empty():
				return {"error": state.tr("Выбери исследовательский центр")}
			var rank: int = state.projected_research_rank(owner, key) if projected else state.research_rank(owner, key)
			if study.get("once", false) and rank > 0:
				return {"error": state.tr("Исследование уже изучено или заказано")}
			var required: int = state.research_lab_level(key, rank)
			if level < required:
				requirement = state.tr("Исследовательский центр · нужен уровень %d") % required
			price = state.research_price(owner, key, rank)
			if price.is_empty():
				return {"error": state.tr("Нет доступного ранга")}
		"specialize":
			var variant: Dictionary = state.content["buildings"].get(key, {})
			if kind != "tower" or not variant.get("specialization", false):
				return {"error": state.tr("Выбери обычную стрелковую башню")}
			if running.get("job") == "specialize" or pending.any(func(order: Dictionary) -> bool: return order["type"] == "specialize"):
				return {"error": state.tr("Специализация уже заказана")}
			if level != 1:
				return {"error": state.tr("Специализация доступна только башне I уровня")}
			var tech := int(variant.get("tech", 0))
			var unlock: String = variant.get("research_key", "")
			if state.tech_level(owner) < tech:
				requirement = state.tr("Ратуша · нужен уровень %d") % tech
			elif not unlock.is_empty() and state.research_rank(owner, unlock) == 0:
				requirement = state.tr("Требуется исследование «%s»") % state.tr(state.content["research"][unlock]["name"])
			price = state._price(variant)
		"hire_infantry", "hire_wolf":
			var wolf := action == "hire_wolf"
			var rules: Dictionary = state.content["military"]["wolves" if wolf else "infantry"]
			duration = state._ticks(float(rules["seconds"]))
			if wolf:
				if kind != "hunter_camp" or not state.hunt_started():
					return {"error": state.tr("Наём волков доступен в крепости после начала охоты")}
				price = state._price(rules)
			else:
				var tier: Dictionary = rules["tiers"].get(key, {})
				if kind != "barracks" or tier.is_empty():
					return {"error": state.tr("Выбери казарму")}
				if level < int(key):
					return {"error": state.tr("Казарма · нужен уровень %d") % int(key)}
				price = state._price(tier)
				duration = state._ticks(float(tier.get("seconds", rules["seconds"])))
			if state.army_count(owner, action, projected) >= int(rules["limit"]):
				return {"error": state.tr("Лимит отряда: %d") % rules["limit"]}
		"hire_champion", "hire_leader":
			var leader := action == "hire_leader"
			if leader and (owner != 2 or kind != "hunter_camp"):
				return {"error": state.tr("Выбери крепость тролля")}
			if not leader and (kind != "barracks" or level < 3):
				return {"error": state.tr("Казарма · нужен уровень 3")}
			if not key.is_valid_int() or str(int(key)) != key or int(key) == owner or not state.can_recruit_champion(int(key)):
				return {"error": state.tr("Игрок недоступен для призыва")}
			if projected and state.champion_reserved(int(key)):
				return {"error": state.tr("Игрок уже ожидает призыва")}
			var rules: Dictionary = state.content["military"]["wolf_leader" if leader else "champion"]
			price = state._price(rules)
			duration = state._ticks(float(rules["seconds"]))
		"hire_woodcutter":
			if kind != "mill":
				return {"error": state.tr("Выбери лесопилку")}
			key = "1" if key.is_empty() else key
			var rules: Dictionary = state.content["forestry"]
			var tier: Dictionary = rules["tiers"].get(key, {})
			if tier.is_empty():
				return {"error": state.tr("Неизвестный класс лесоруба")}
			var reason := _requirement_error(state, owner, tier.get("requires", {}))
			if not reason.is_empty():
				return {"error": reason}
			var count: int = state.forestry.staff(cell)
			if projected:
				count += _count_jobs(pending, action) + int(running.get("job") == action)
			if count >= state.forestry.capacity(state):
				return {"error": state.tr("Все места лесорубов заняты или заказаны")}
			duration = state._ticks(float(rules["hire_seconds"]))
			price = state._price(tier)
		"hire_engineer":
			var rules: Dictionary = state.content["engineers"]
			var tier_data: Dictionary = rules["tiers"].get(key, {})
			if kind != "repair" or tier_data.is_empty():
				return {"error": state.tr("Выбери казарму инженеров")}
			if level < int(key):
				return {"error": state.tr("Казарма инженеров · нужен уровень %d") % int(key)}
			if state.engineer_count(owner, projected) >= int(rules["limit"]):
				return {"error": state.tr("Лимит инженеров · 3 на игрока")}
			duration = state._ticks(float(rules["seconds"]))
			price = state._price(tier_data)
		"elf_purchase":
			var item: Dictionary = state.content["elf_supplies"].get(key, {})
			if kind != "elf_shop" or item.is_empty():
				return {"error": state.tr("Выбери волшебную лавку")}
			if not state.elf_bag_has_space(owner, projected):
				return {"error": state.tr("Инвентарь заполнен")}
			duration = 0
			price = state._price(item)
		_:
			return {"error": state.tr("Неизвестный заказ")}
	return {"error": requirement, "type": action, "job": job, "key": key, "remaining": duration, "duration": duration,
		"price": price, "owner": owner, "building": kind, "level": level + int(job == "upgrade")}


static func _requirement_error(state, owner: int, requirements: Dictionary) -> String:
	for kind: String in requirements:
		var level := int(requirements[kind])
		if state.best_building_level(owner, kind) < level:
			var name: String = state.tr(state.content["buildings"][kind]["name"])
			return state.tr("Построй здание «%s»") % name if level == 1 else state.tr("%s · нужен уровень %d") % [name, level]
	return ""


static func _count_jobs(orders: Array, action: String) -> int:
	var count := 0
	for order: Dictionary in orders:
		count += int(order["type"] == action)
	return count
