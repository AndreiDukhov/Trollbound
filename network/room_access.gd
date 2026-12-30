extends RefCounted

# A per-connection challenge keeps the room password out of discovery and RPC traffic.
const VERSION := "tb-4"
var password := ""
var nickname := ""
var names := {}
var tickets := {}
var challenges := {}
var resume_requests := {}
var ticket := ""
var old_id := 0
var cursor := 0
var address := ""
var port := 0
var error := ""
var crypto := Crypto.new()


func challenge(api: SceneMultiplayer, id: int) -> void:
	var nonce := crypto.generate_random_bytes(32)
	challenges[id] = nonce
	api.send_auth(id, nonce)


func _proof(secret: String, nonce: PackedByteArray, fields: Array) -> PackedByteArray:
	var payload := nonce.duplicate()
	payload.append_array(var_to_bytes(fields))
	return crypto.hmac_digest(HashingContext.HASH_SHA256, ("Trollbound/" + secret).to_utf8_buffer(), payload)


func answer(api: SceneMultiplayer, data: PackedByteArray, resuming: bool) -> void:
	if data.size() != 32:
		error = data.get_string_from_utf8().left(90)
		return
	var fields := [VERSION, nickname, old_id if resuming else 0, cursor]
	var proof := _proof(ticket if resuming else password, data, fields)
	api.send_auth(1, var_to_bytes([fields, proof]))
	api.complete_auth(1)


func verify(api: SceneMultiplayer, id: int, data: PackedByteArray, voting: bool, playing: bool) -> String:
	if data.size() > 512 or not challenges.has(id):
		return "Ошибка входа"
	var nonce: PackedByteArray = challenges[id]
	challenges.erase(id)
	var packet: Variant = bytes_to_var(data)
	if not packet is Array or packet.size() != 2 or not packet[0] is Array or not packet[1] is PackedByteArray:
		return "Ошибка входа"
	var fields: Array = packet[0]
	if fields.size() != 4 or fields[0] != VERSION or not fields[1] is String or not fields[2] is int or not fields[3] is int:
		return "Версии игры различаются"
	var previous: int = fields[2]
	var secret := password
	if previous != 0:
		if not playing or not tickets.has(previous) or api.get_peers().has(previous):
			return "Место недоступно"
		secret = tickets[previous]
	elif not voting:
		return "Матч уже идёт"
	if not crypto.constant_time_compare(_proof(secret, nonce, fields), packet[1]):
		return "Неверный пароль"
	if previous != 0:
		resume_requests[id] = [previous, fields[3]]
	else:
		var base := str(fields[1]).strip_escapes().strip_edges().left(16)
		if not base.is_empty():
			var label := base
			var suffix := 2
			while label in names.values():
				label = "%s #%d" % [base, suffix]
				suffix += 1
			names[id] = label
		tickets[id] = crypto.generate_random_bytes(32).hex_encode()
	return ""


func remove(id: int) -> void:
	challenges.erase(id)
	resume_requests.erase(id)
	names.erase(id)
	tickets.erase(id)
