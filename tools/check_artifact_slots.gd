extends SceneTree

const State := preload("res://simulation/match_state.gd")
const Trade := preload("res://view/hunter_trade.gd")
var state: State
var trade: Trade
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func _expect_marks(indices: Array) -> void:
	trade.refresh(true)
	for i in trade.bag_slots.size():
		var slot := trade.bag_slots[i]
		_check(slot.icon_view.has_inactive_effect == indices.has(i), "Mark for slot %d, expected %s" % [i, indices])
		_check(not slot.disabled, "Slot %d must still allow selling and dragging" % i)


func _run() -> void:
	TranslationServer.set_locale("ru")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	state = State.new(data, 0, 817)
	state.tick = state.preparation_ticks + 1
	state.buildings[state.hunter_camp].level = 5
	state.units[2].position = state._shop_point("attack")
	state.gold[2] = 10000
	var hud := Control.new()
	var stock := PanelContainer.new()
	stock.name = "ShopStock"
	hud.add_child(stock)
	root.add_child(hud)
	trade = Trade.new()
	hud.add_child(trade)
	trade.configure(state)
	_expect_marks([])
	state.hunter_inventory.assign(["hammer", "citadel_maul", "sunder_spear", "mountain_bane",
		"heart", "blood_contract", "drum", "storm_drums"])
	_expect_marks([0,2,4])
	_check("Кувалда сокрушителя" in trade.bag_slots[0].tooltip_text, "Name active hammer")
	_check("22% вместо 10%" in trade.bag_slots[4].tooltip_text, "Compare lifesteal")
	_check(state._inventory_bonus("health_bonus") == 1050.0, "Both health bonuses still stack")
	trade.open_shop("attack")
	_check(not trade.stock_slots["hammer"].icon_view.has_inactive_effect, "No cross in shop")
	_check(state.apply_command(2, {"type":"craft", "item":"caldera_maul"}), "Forge dual-effect relic")
	_expect_marks([0,1,4])
	# T4 wins penetration over T5, but the T5 hammer still wins third-hit damage.
	var hint := trade.bag_slots[1].tooltip_text
	_check("Горный разлом" in hint and "60 вместо 55" in hint and "+220" in hint, "Partial override")
	_check("Кальдеры" in trade.bag_slots[0].tooltip_text, "Update stronger item in existing tooltip")
	TranslationServer.set_locale("en")
	_expect_marks([0,1,4])
	_check("Mountain Rift" in trade.bag_slots[1].tooltip_text, "Translated winner")
	_check(state.apply_command(2, {"type":"move_item", "from":1, "to":3}), "Swap relic and spear")
	_expect_marks([0,3,4])
	_check(state.apply_command(2, {"type":"sell_item", "slot":1}), "Sell spear")
	_expect_marks([0,4])
	_check("inactive" not in trade.bag_slots[3].tooltip_text, "Restore penetration hint")
	_check(state.apply_command(2, {"type":"sell_item", "slot":3}), "Sell relic")
	_expect_marks([4])
	_check(state.apply_command(2, {"type":"sell_item", "slot":4}), "Sell marked item")
	_expect_marks([])
	hud.queue_free()
	await process_frame
	print("Artifact slot errors: ", errors)
	quit(1 if errors else 0)

