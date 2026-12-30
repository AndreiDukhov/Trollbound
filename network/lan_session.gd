extends Node

const LanDiscovery := preload("res://network/lan_discovery.gd")
const RoomRules := preload("res://network/room_rules.gd")
var rules: Dictionary = RoomRules.DEFAULTS.duplicate()
var _removing := {}
signal rules_changed
const MatchState := preload("res://simulation/match_state.gd")
const PlayerColors := preload("res://data/player_colors.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const MAP_LOAD_TIMEOUT_MS := 60_000
const START_DELAY_SECONDS := 5
const RoomAccess := preload("res://network/room_access.gd")
const REJOIN_MS := 60000
var access := RoomAccess.new()
var pings := {}
var reconnecting := false
var _retry_until := 0
var _retry_at := 0
var _grace := {}
var _next_ping := 0
var _journal: Array = []
var _return_at := 0
var result_seconds := 0
var recent_chat: Array = []
var ready_ids := PackedInt32Array()
var vote_counts := {}
signal returning()
signal ping_updated()

signal lobby_changed(message: String)
signal voting_opened()
signal chat_received(author: String, message: String, team: bool)
signal voting_updated(counts: Dictionary, ready_ids: PackedInt32Array, total: int)
signal launch(settings: Dictionary)
signal match_started()
signal closed(message: String)
signal command_rejected()
signal local_order_accepted(command: Dictionary)
signal server_list_changed()

var discovery := LanDiscovery.new()

var hosting: bool = false
var online: bool = false
var playing: bool = false
var seats: Dictionary = {}
var map_presets: Dictionary
var voting := false
var loading := false
var match_error := ""
var _loaded_peers: Dictionary = {}
var _load_deadline: int = 0
var _start_deadline: int
var _start_seconds: int = 0
var _start_config: Dictionary = {}
var _ballots: Dictionary = {}
var _vote_round := 0
var _vote_seed: int
var room_title := ""
var room_port := 0
var roster: Dictionary = {}
var _chat_times: Dictionary = {}
var state: MatchState
var command_quota: Dictionary = {}
var accumulator: float = 0.0
var _frame_usec: int = 0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	map_presets = data["map"]["presets"]
	multiplayer.peer_connected.connect(_peer_changed)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.peer_authenticating.connect(_auth_start)
	multiplayer.peer_authentication_failed.connect(_auth_failed)


func host(port: int, title: String = "Лобби", nickname: String = "", password: String = "", options: Dictionary = RoomRules.DEFAULTS) -> Error:
	if online or port < 1 or port > 65535 or port == LanDiscovery.DISCOVERY_PORT or not RoomRules.valid(options):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 6)
	if error != OK:
		return error
	hosting = true
	online = true
	rules = options.duplicate()
	discovery.capacity = rules.capacity
	access.password = password
	access.names[1] = nickname.strip_escapes().strip_edges().left(16)
	discovery.locked = not password.is_empty()
	_setup_auth()
	match_error = ""
	multiplayer.multiplayer_peer = peer
	var advertised := discovery.advertise(port, title)
	lobby_changed.emit(tr("Лобби открыто   ·   UDP %d") % port if advertised else tr("Лобби открыто. Доступен вход по IP и порту %d.") % port)
	begin_voting(Time.get_ticks_usec())
	return OK


func join(address: String, port: int, nickname: String = "", password: String = "") -> Error:
	if online or address.is_empty() or port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	online = true
	access.address = address
	access.port = port
	access.nickname = nickname.strip_edges().left(16)
	access.password = password
	_setup_auth()
	match_error = ""
	multiplayer.multiplayer_peer = peer
	lobby_changed.emit(tr("Подключение к %s…") % address)
	return OK


func _setup_auth() -> void:
	multiplayer.server_relay = false
	multiplayer.auth_callback = _authenticate


func _auth_start(id: int) -> void:
	if hosting:
		access.challenge(multiplayer, id)


func _authenticate(id: int, data: PackedByteArray) -> void:
	if not hosting:
		if id == 1:
			access.answer(multiplayer, data, reconnecting)
		return
	var full := voting and access.tickets.size() + 1 >= int(rules.capacity)
	var error := "Все места заняты" if full else access.verify(multiplayer, id, data, voting, playing)
	if error.is_empty():
		multiplayer.complete_auth(id)
	else:
		multiplayer.send_auth(id, error.to_utf8_buffer())
		_reject_auth(id, access)


func _reject_auth(id: int, room: RoomAccess) -> void:
	await get_tree().create_timer(0.25).timeout
	if room == access and hosting and multiplayer.get_authenticating_peers().has(id):
		multiplayer.disconnect_peer(id)


func _auth_failed(id: int) -> void:
	if hosting:
		access.remove(id)
	elif online:
		_connection_failed.call_deferred()


@rpc("authority", "call_remote", "reliable")
func _ticket(value: String) -> void:
	access.ticket = value
	access.old_id = multiplayer.get_unique_id()


func display_name(id: int) -> String:
	var name_tag: String = access.names.get(id, "")
	return name_tag if not name_tag.is_empty() else tr("Игрок %d") % int(roster.get(id, 1))


func ping_text(id: int) -> String:
	return tr("%d мс") % int(pings[id]) if pings.has(id) else "—"


func _send_pings() -> void:
	_next_ping = Time.get_ticks_msec() + 1500
	var samples := {1:0}
	for id: int in multiplayer.get_peers():
		var peer: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id)
		if peer:
			samples[id] = roundi(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	_ping_samples.rpc(samples)


@rpc("authority", "call_local", "unreliable_ordered")
func _ping_samples(samples: Dictionary) -> void:
	pings = samples
	ping_updated.emit()


func _retry_connection() -> void:
	var now := Time.get_ticks_msec()
	if now >= _retry_until:
		_end_with_error(tr("Связь с хозяином не восстановлена за 60 секунд"))
	elif _retry_at > 0 and now >= _retry_at:
		_retry_at = 0
		multiplayer.multiplayer_peer.close()
		var peer := ENetMultiplayerPeer.new()
		if peer.create_client(access.address, access.port) == OK:
			multiplayer.multiplayer_peer = peer
		else:
			_retry_at = now + 1200


func _connection_event(player: int, command: Dictionary) -> void:
	if not command.offline:
		state.disconnected.erase(player)
	else:
		state.disconnected[player] = true
		if command.get("expired", false):
			state.forfeit(player)


func _expire_seats() -> void:
	var now := Time.get_ticks_msec()
	for id: int in _grace.keys():
		if now >= _grace[id]:
			_grace.erase(id)
			access.tickets.erase(id)
			_record_event(seats[id], {"offline":true, "expired":true})


# Replay only the accepted orders missed since this client's last reliable packet.
func _record_event(player: int, command: Dictionary) -> void:
	access.cursor += 1
	_journal.append([state.tick, player, command.duplicate(true)])
	if _journal.size() > 16000:
		_journal = _journal.slice(2000)
	if command.has("offline"):
		_connection_event(player, command)
	_command.rpc(player, command)


func _resume_peer(id: int) -> void:
	var request: Array = access.resume_requests.get(id, [])
	access.resume_requests.erase(id)
	if request.is_empty() or not _grace.has(request[0]) or request[1] > access.cursor or request[1] < access.cursor - _journal.size():
		multiplayer.disconnect_peer(id)
		return
	var old: int = request[0]
	_grace.erase(old)
	var player: int = seats[old]
	var missed := _journal.slice(_journal.size() - access.cursor + int(request[1]))
	access.tickets[id] = access.tickets[old]
	access.names[id] = access.names.get(old, "")
	access.remove(old)
	roster[id] = roster[old]
	roster.erase(old)
	seats[id] = player
	seats.erase(old)
	_sync_roster.rpc(seats, roster, access.names)
	_resume.rpc_id(id, state.tick, missed, access.cursor)
	_record_event(player, {"offline":false})


@rpc("authority", "call_remote", "reliable")
func _sync_roster(places: Dictionary, members: Dictionary, names: Dictionary) -> void:
	seats = places
	roster = members
	access.names = names


@rpc("authority", "call_remote", "reliable")
func _resume(target_tick: int, missed: Array, cursor: int) -> void:
	if not reconnecting or state == null or target_tick < state.tick or target_tick - state.tick > state.ticks_per_second * 120:
		_sync_failed()
		return
	for entry: Array in missed:
		while state.tick < int(entry[0]) and state.winner.is_empty():
			state.step()
		if state.tick != int(entry[0]):
			_sync_failed()
			return
		_command(entry[1], entry[2])
		if state == null:
			return
	while state.tick < target_tick and state.winner.is_empty():
		state.step()
	if state.tick != target_tick or cursor != access.cursor:
		_sync_failed()
		return
	access.old_id = multiplayer.get_unique_id()
	reconnecting = false
	_frame_usec = Time.get_ticks_usec()


func _result_countdown() -> void:
	var now := Time.get_ticks_msec()
	if _return_at == 0:
		_return_at = now + 12000
	var seconds := maxi(0, ceili((_return_at - now) / 1000.0))
	if seconds != result_seconds:
		_result_timer.rpc(seconds)
	if now < _return_at:
		return
	for id: int in roster.keys():
		if id != 1 and not multiplayer.get_peers().has(id):
			roster.erase(id)
			access.remove(id)
	_return_room.rpc()
	discovery.advertise(room_port, room_title)
	begin_voting(Time.get_ticks_usec())


@rpc("authority", "call_local", "reliable")
func _result_timer(seconds: int) -> void:
	result_seconds = seconds


@rpc("authority", "call_local", "reliable")
func _return_room() -> void:
	_return_at = 0
	_grace.clear()
	reconnecting = false
	playing = false
	seats.clear()
	state = null
	recent_chat.clear()
	returning.emit()


func leave() -> void:
	if hosting and playing and not multiplayer.get_peers().is_empty():
		playing = false
		var server := multiplayer.multiplayer_peer
		server.refuse_new_connections = true
		_host_leaving.rpc()
		# Let ENet deliver the last RPC before it closes the connection.
		await get_tree().create_timer(0.2).timeout
		if multiplayer.multiplayer_peer != server:
			return
	_reset()
	lobby_changed.emit(tr("Сетевое подключение закрыто"))


@rpc("authority", "call_remote", "reliable")
func _host_leaving() -> void:
	access.ticket = ""
	_server_disconnected.call_deferred()


func _reset() -> void:
	_removing.clear()
	rules = RoomRules.DEFAULTS.duplicate()
	discovery.capacity = rules.capacity
	reconnecting = false
	_grace.clear()
	_return_at = 0
	result_seconds = 0
	_journal.clear()
	recent_chat.clear()
	pings.clear()
	access = RoomAccess.new()
	discovery.stop_advertising()
	discovery.stop_searching()
	state = null
	online = false
	hosting = false
	playing = false
	seats.clear()
	roster.clear()
	_chat_times.clear()
	voting = false
	loading = false
	_start_seconds = 0
	_start_config.clear()
	_loaded_peers.clear()
	_ballots.clear()
	accumulator = 0.0
	command_quota.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	multiplayer.auth_callback = Callable()


func _peer_changed(peer_id: int) -> void:
	if hosting and playing:
		_resume_peer(peer_id)
		return
	if hosting and voting:
		if access.tickets.has(peer_id):
			_ticket.rpc_id(peer_id, access.tickets[peer_id])
		_open_vote.rpc_id(peer_id, _vote_round, room_title, room_port, rules)
		_refresh_vote.call_deferred()


func _peer_left(peer_id: int) -> void:
	if not hosting:
		return
	_chat_times.erase(peer_id)
	_removing.erase(peer_id)
	pings.erase(peer_id)
	command_quota.erase(peer_id)
	if playing and seats.has(peer_id):
		_grace[peer_id] = Time.get_ticks_msec() + REJOIN_MS
		_record_event(int(seats[peer_id]), {"offline":true})
	elif loading and seats.has(peer_id):
		_end_with_error(tr("Игрок отключился перед стартом матча"))
	elif voting:
		access.remove(peer_id)
		_ballots.erase(peer_id)
		roster.erase(peer_id)
		_refresh_vote.call_deferred()


func _connected() -> void:
	if reconnecting:
		return
	lobby_changed.emit(tr("Подключено. Открываем лобби…"))


func _lobby_members() -> PackedInt32Array:
	var people := multiplayer.get_peers()
	people.append(1)
	people.sort()
	return people


func _connection_failed() -> void:
	if not online:
		return
	if reconnecting:
		_retry_at = Time.get_ticks_msec() + 1200
		return
	var message := access.error
	_reset()
	lobby_changed.emit(tr(message) if not message.is_empty() else tr("Не удалось подключиться"))


func _server_disconnected() -> void:
	if not online:
		return
	if not playing and not loading and not voting:
		_connection_failed()
		return
	if online and playing and not hosting and not access.ticket.is_empty() and state != null:
		if not reconnecting:
			_retry_until = Time.get_ticks_msec() + REJOIN_MS
		reconnecting = true
		_retry_at = Time.get_ticks_msec() + 1200
		return
	_end_with_error(tr("Хозяин отключился"))


func _end_with_error(message: String) -> void:
	_reset()
	match_error = message
	lobby_changed.emit(message)
	closed.emit(message)


func begin_voting(seed_value: int) -> bool:
	if not hosting or playing or voting or loading:
		return false
	recent_chat.clear()
	_vote_seed = seed_value
	_ballots.clear()
	_open_vote.rpc(_vote_round + 1, discovery.lobby_name, discovery.game_port, rules)
	_refresh_vote()
	return true


@rpc("authority", "call_local", "reliable")
func _open_vote(round_id: int, title: String, port: int, options: Dictionary) -> void:
	if online and not playing and not loading and RoomRules.valid(options):
		rules = options.duplicate()
		room_title = title
		room_port = port
		_vote_round = round_id
		voting = true
		voting_opened.emit()


func change_rules(options: Dictionary) -> bool:
	if not hosting or not voting or not RoomRules.valid(options):
		return false
	if int(options.capacity) < maxi(roster.size(), access.tickets.size() + 1):
		return false
	if options != rules:
		_ballots.clear()
		_sync_rules.rpc(_vote_round + 1, options)
		_refresh_vote()
	return true


@rpc("authority", "call_local", "reliable")
func _sync_rules(round_id: int, options: Dictionary) -> void:
	if not voting or round_id <= _vote_round or not RoomRules.valid(options):
		return
	_vote_round = round_id
	rules = options.duplicate()
	discovery.capacity = rules.capacity
	rules_changed.emit()


func kick_player(id: int) -> void:
	if not hosting or not voting or id == 1 or id in _removing or not roster.has(id):
		return
	_removing[id] = true
	_ballots.erase(id)
	_removed_from_room.rpc_id(id)
	var server := multiplayer.multiplayer_peer
	await get_tree().create_timer(0.25).timeout
	if server == multiplayer.multiplayer_peer and _removing.has(id) and multiplayer.get_peers().has(id):
		server.disconnect_peer(id)


@rpc("authority", "call_remote", "reliable")
func _removed_from_room() -> void:
	if online and not hosting and voting:
		_end_with_error.call_deferred(tr("Хозяин исключил вас из лобби"))


func submit_ballot(role: String, map_id: String, color_id: String = "", appearance: Dictionary = {}) -> bool:
	if not voting or not _valid_ballot(role, map_id, color_id):
		return false
	if hosting:
		return _record_ballot(1, role, map_id, color_id, appearance)
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	_request_ballot.rpc_id(1, _vote_round, role, map_id, color_id, appearance)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _request_ballot(round_id: int, role: String, map_id: String, color_id: String = "", appearance: Dictionary = {}) -> void:
	if hosting and round_id == _vote_round:
		_record_ballot(multiplayer.get_remote_sender_id(), role, map_id, color_id, appearance)


func _valid_ballot(role: String, map_id: String, color_id: String) -> bool:
	return role in ["elf", "troll"] and map_presets.has(map_id) and (color_id.is_empty() or PlayerColors.PALETTE.has(color_id))


func _record_ballot(peer_id: int, role: String, map_id: String, color_id: String, appearance: Dictionary) -> bool:
	if not hosting or not voting or peer_id in _removing or not _valid_ballot(role, map_id, color_id) or _ballots.has(peer_id):
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	_ballots[peer_id] = {"role": role, "map": map_id, "color": color_id, "appearance": ElfAppearance.normalize(appearance)}
	_refresh_vote()
	return true


func _refresh_vote() -> void:
	if not hosting or not voting:
		return
	var people := _lobby_members()
	# Keep player numbers stable as new clients join in arbitrary peer ID order.
	for id: int in people:
		if not roster.has(id):
			var number := 1
			while number in roster.values():
				number += 1
			roster[id] = number
	var counts := {}
	var roles := {}
	for id: int in people:
		if not _ballots.has(id):
			continue
		var ballot: Dictionary = _ballots[id]
		var map_id: String = ballot["map"]
		counts[map_id] = int(counts.get(map_id, 0)) + 1
		roles[id] = ballot["role"]
	_update_vote.rpc(counts, roster, PackedInt32Array(roles.keys()), access.names)
	if people.size() >= 2 and roles.size() == people.size() and _removing.is_empty():
		multiplayer.multiplayer_peer.refuse_new_connections = true
		discovery.stop_advertising()
		_start_voted_match(people, roles, counts)


@rpc("authority", "call_local", "reliable")
func _update_vote(counts: Dictionary, members: Dictionary, ready: PackedInt32Array, names: Dictionary) -> void:
	if voting:
		access.names = names
		ready_ids = ready
		vote_counts = counts
		roster = members
		voting_updated.emit(counts, ready_ids, members.size())


func choose_map(counts: Dictionary, seed_value: int) -> String:
	var maps := map_presets.keys()
	maps.sort()
	var best := -1
	var leaders: Array[String] = []
	for map_id: String in maps:
		var count := int(counts.get(map_id, 0))
		if count > best:
			best = count
			leaders.clear()
		if count == best:
			leaders.append(map_id)
	var random := RandomNumberGenerator.new()
	random.seed = hash([seed_value, "map"])
	return leaders[random.randi_range(0, leaders.size() - 1)]


func assign_roles(people: PackedInt32Array, selected_roles: Dictionary, seed_value: int) -> Dictionary:
	var volunteers := PackedInt32Array()
	for id: int in people:
		if selected_roles.get(id) == "troll":
			volunteers.append(id)
	var candidates := volunteers if not volunteers.is_empty() else people
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var troll := candidates[random.randi_range(0, candidates.size() - 1)]
	var roles := {troll: 2}
	var elf := 1
	for id: int in people:
		if id == troll:
			continue
		roles[id] = elf
		elf = 3 if elf == 1 else elf + 1
	return roles


func _start_voted_match(people: PackedInt32Array, roles: Dictionary, counts: Dictionary) -> void:
	var assigned := assign_roles(people, roles, _vote_seed)
	var preferred_colors := {}
	var elf_looks := {}
	for id: int in people:
		var player: int = assigned[id]
		if player != 2:
			preferred_colors[player] = _ballots[id]["color"]
			elf_looks[player] = _ballots[id]["appearance"]
	var config := {
		"map": choose_map(counts, _vote_seed), "seed": _vote_seed, "roles": assigned,
		"colors": PlayerColors.assign(assigned.values(), preferred_colors), "elf_looks": elf_looks,
		"rules": rules.duplicate(),
		"bots": 0,
		"extra_humans": people.size() - 2
	}
	_ballots.clear()
	_prepare_match.rpc(_vote_round, config)


@rpc("authority", "call_local", "reliable")
func _prepare_match(round_id: int, config: Dictionary) -> void:
	if not voting or round_id != _vote_round:
		return
	seats = config["roles"]
	if not seats.has(multiplayer.get_unique_id()):
		_end_with_error(tr("Хозяин не назначил место в матче"))
		return
	voting = false
	loading = true
	_loaded_peers.clear()
	_start_config = config
	_start_deadline = Time.get_ticks_msec() + START_DELAY_SECONDS * 1000
	_show_start_countdown(round_id, START_DELAY_SECONDS)


@rpc("authority", "call_local", "reliable")
func _show_start_countdown(round_id: int, seconds: int) -> void:
	if not loading or round_id != _vote_round or _start_config.is_empty():
		return
	_start_seconds = seconds
	lobby_changed.emit(tr("Матч начнётся через %d с") % seconds)


@rpc("authority", "call_local", "reliable")
func _begin_map_load(round_id: int) -> void:
	if not loading or round_id != _vote_round or _start_config.is_empty():
		return
	var config := _start_config
	_start_config = {}
	_start_seconds = 0
	_load_deadline = Time.get_ticks_msec() + MAP_LOAD_TIMEOUT_MS
	lobby_changed.emit(tr("Загрузка карты…"))
	_load_scene.call_deferred(round_id, config)


func _load_scene(round_id: int, config: Dictionary) -> void:
	if loading and round_id == _vote_round:
		launch.emit(config)


func attach(simulation: MatchState) -> void:
	state = simulation
	accumulator = 0.0
	_frame_usec = Time.get_ticks_usec()
	if loading:
		_report_map_loaded.call_deferred(_vote_round)


func _report_map_loaded(round_id: int) -> void:
	if not loading or _start_seconds > 0 or state == null or round_id != _vote_round:
		return
	if hosting:
		_accept_map_loaded(1)
	else:
		_map_loaded.rpc_id(1, round_id)


@rpc("any_peer", "call_remote", "reliable")
func _map_loaded(round_id: int) -> void:
	if hosting and loading and _start_seconds == 0 and round_id == _vote_round:
		_accept_map_loaded(multiplayer.get_remote_sender_id())


func _accept_map_loaded(peer_id: int) -> void:
	if not seats.has(peer_id) or (peer_id != 1 and not multiplayer.get_peers().has(peer_id)):
		return
	_loaded_peers[peer_id] = true
	if _loaded_peers.size() == seats.size():
		_activate_match.rpc(_vote_round)


@rpc("authority", "call_local", "reliable")
func _activate_match(round_id: int) -> void:
	if not loading or state == null or round_id != _vote_round:
		return
	loading = false
	playing = true
	if hosting:
		multiplayer.multiplayer_peer.refuse_new_connections = false
	recent_chat.clear()
	access.cursor = 0
	_journal.clear()
	_chat_times.clear()
	accumulator = 0.0
	_frame_usec = Time.get_ticks_usec()
	match_started.emit()


func fail_map_load(error: Error) -> void:
	_end_with_error(tr("Godot не открыл сцену матча (%s)") % error_string(error))


func local_player() -> int:
	return int(seats.get(multiplayer.get_unique_id(), 1))


func chat_team(player: int) -> String:
	if player == 2 or state.warband.leaders.has(player):
		return "troll"
	return "observers" if state.units[player].health <= 0.0 else "humans"


func send_chat(message: String, team: bool) -> void:
	if not online or reconnecting or not (playing or voting or loading):
		return
	if hosting:
		_relay_chat(1, message, team, playing)
	else:
		_request_chat.rpc_id(1, _vote_round, message, team, playing)


@rpc("any_peer", "call_remote", "reliable")
func _request_chat(round_id: int, message: String, team: bool, in_match: bool) -> void:
	if hosting and round_id == _vote_round:
		_relay_chat(multiplayer.get_remote_sender_id(), message, team, in_match)


func _relay_chat(sender: int, message: String, team: bool, in_match: bool) -> void:
	if playing != in_match or not roster.has(sender) or message.length() > 180:
		return
	if not playing and not voting and not loading:
		return
	message = message.strip_escapes().strip_edges()
	if message.is_empty():
		return
	var now := Time.get_ticks_msec()
	var recent: Array = _chat_times.get(sender, [])
	while not recent.is_empty() and now - int(recent.front()) >= 3000:
		recent.pop_front()
	if recent.size() >= 5:
		return
	recent.append(now)
	_chat_times[sender] = recent
	# Keep the existing chat format on the wire, independent of the host's locale.
	var author: String = access.names.get(sender, "")
	if author.is_empty():
		author = "Игрок %d" % int(roster[sender])
	var side := ""
	team = team and playing
	if playing:
		if not seats.has(sender) or state == null:
			return
		var player: int = seats[sender]
		side = chat_team(player)
		if side == "troll":
			author += " · Тролль" if player == 2 else " · Вожак"
		elif side == "observers":
			author += " · Наблюдатель"
	# Deliver private chat only to the current allies, even if a player changed sides.
	for id: int in _lobby_members():
		if team and (not seats.has(id) or chat_team(seats[id]) != side):
			continue
		if id == 1:
			_receive_chat(author, message, team, playing)
		else:
			_receive_chat.rpc_id(id, author, message, team, playing)


func _chat_author(author: String) -> String:
	var names := access.names.values()
	if author in names:
		return author
	var role := ""
	for suffix: String in [" · Тролль", " · Вожак", " · Наблюдатель"]:
		if author.ends_with(suffix):
			author = author.trim_suffix(suffix)
			role = tr(suffix)
			break
	var slot := author.trim_prefix("Игрок ")
	if slot != author and slot.is_valid_int() and author not in names:
		author = tr("Игрок %d") % int(slot)
	return author + role


@rpc("authority", "call_remote", "reliable")
func _receive_chat(author: String, message: String, team: bool, in_match: bool) -> void:
	if online and playing == in_match:
		author = _chat_author(author)
		if not playing:
			recent_chat.append([author, message, false])
			if recent_chat.size() > 40:
				recent_chat.pop_front()
		chat_received.emit(author, message, team)


func issue(command: Dictionary) -> bool:
	if not playing or reconnecting or state == null:
		return false
	if hosting:
		return _accept(1, command)
	_request.rpc_id(1, command)
	return true


func _process(delta: float) -> void:
	if reconnecting:
		_retry_connection()
		return
	if hosting and Time.get_ticks_msec() >= _next_ping:
		_send_pings()
	if hosting and playing and state != null and not state.winner.is_empty():
		_result_countdown()
		return
	var players := multiplayer.get_peers().size() + 1 if hosting else 0
	if discovery.poll(players):
		server_list_changed.emit()
	if loading:
		_step_launch()
		return
	if not playing or not hosting or state == null or not state.winner.is_empty():
		return
	if not _grace.is_empty():
		_expire_seats()
	var interval := 1.0 / state.ticks_per_second
	accumulator += delta
	while accumulator >= interval and state.winner.is_empty():
		state.step()
		_frame_usec = Time.get_ticks_usec()
		_advance.rpc(state.tick)
		accumulator -= interval


func _step_launch() -> void:
	var now := Time.get_ticks_msec()
	if _start_seconds > 0:
		if hosting:
			var seconds := ceili((_start_deadline - now) / 1000.0)
			if seconds <= 0:
				_begin_map_load.rpc(_vote_round)
			elif seconds != _start_seconds:
				_show_start_countdown.rpc(_vote_round, seconds)
	elif now >= _load_deadline:
		_end_with_error(tr("Истекло время ожидания загрузки карты у игроков"))


@rpc("any_peer", "call_remote", "reliable")
func _request(command: Dictionary) -> void:
	if not hosting or not playing or state == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not seats.has(sender) or command.size() > 6:
		return
	var frame := state.tick / float(state.ticks_per_second)
	var quota: Dictionary = command_quota.get(sender, {})
	var second := floori(frame)
	if int(quota.get("second", -1)) != second:
		quota = {"second": second, "count": 0}
	if int(quota["count"]) >= 24:
		return
	quota["count"] += 1
	command_quota[sender] = quota
	if not _accept(sender, command):
		_rejected.rpc_id(sender)


func _accept(sender: int, command: Dictionary) -> bool:
	if not seats.has(sender) or command.has("offline"):
		return false
	var player := int(seats[sender])
	if not state.apply_command(player, command):
		return false
	_record_event(player, command)
	if sender == 1:
		local_order_accepted.emit(command)
	return true


@rpc("authority", "call_remote", "reliable")
func _command(player: int, command: Dictionary) -> void:
	if playing and state != null:
		access.cursor += 1
		if command.has("offline"):
			_connection_event(player, command)
		elif not state.apply_command(player, command):
			_sync_failed()
		elif player == local_player():
			local_order_accepted.emit(command)


@rpc("authority", "call_remote", "reliable")
func _advance(expected_tick: int) -> void:
	if not playing or state == null:
		return
	state.step()
	_frame_usec = Time.get_ticks_usec()
	if state.tick != expected_tick:
		_sync_failed()


@rpc("authority", "call_remote", "reliable")
func _rejected() -> void:
	command_rejected.emit()


func _sync_failed() -> void:
	_end_with_error(tr("Матч потерял синхронизацию"))


func visual_alpha() -> float:
	if state == null:
		return 1.0
	return clampf(float(Time.get_ticks_usec() - _frame_usec) * state.ticks_per_second / 1000000.0, 0.0, 1.0)
