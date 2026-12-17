extends Node

## Direct ENet rooms. Attach to the networking autoload and call stop() on disconnect.
signal hosted(code: String, peer: ENetMultiplayerPeer)
signal joining(peer: ENetMultiplayerPeer)
signal failed(message: String)
signal expired()

const Stun := preload("stun.gd")
var max_clients := 9
var _api := str(ProjectSettings.get_setting("vapor/api_url", "")).trim_suffix("/")
var _game := str(ProjectSettings.get_setting("vapor/game_id", ""))
var _pass := preload("session.gd").launch_pass()
var _generation := 0
var _code := ""
var _socket: PacketPeerUDP
var _stun_ip := ""
var _stun_port := int(ProjectSettings.get_setting("vapor/stun_port", 3478))


func available() -> bool:
	return not _pass.is_empty() and not _game.is_empty() and not _api.is_empty()


func stop() -> void:
	_generation += 1
	if _socket:
		_socket.close()
		_socket = null
	if not _code.is_empty():
		_post("leave", {"code": _code})
		_code = ""


func host(port: int) -> void:
	_start(port, "")


func join(code: String) -> void:
	code = code.strip_edges().to_upper()
	if code.length() != 8 or not code.is_valid_hex_number() or code[0] in ["+", "-"]:
		failed.emit("Check the eight-character room code.")
		return
	_start(0, code)


func _start(port: int, code: String) -> void:
	stop()
	if not available():
		failed.emit("Launch from Vapor to play online.")
		return
	var run := _generation
	var udp := PacketPeerUDP.new()
	_socket = udp
	if udp.bind(port, "0.0.0.0") != OK:
		failed.emit("UDP port unavailable. Try another port.")
		return
	var local := udp.get_local_port()
	var mapped := await _discover(udp, run)
	if run != _generation:
		return
	if not mapped:
		stop()
		failed.emit("Couldn't discover your UDP port. Try joining by IP.")
		return
	var action := "host" if code.is_empty() else "join"
	var result := await _post(action, {"port": mapped, "code": code})
	if run != _generation:
		if result.has("code"):
			_post("leave", result)
		return
	# Keep the source port reserved until ENet can reuse the same router mapping.
	udp.close()
	_socket = null
	var peer := ENetMultiplayerPeer.new()
	if code.is_empty():
		_code = result.get("code", "")
		if _code.is_empty():
			failed.emit("Couldn't create a Vapor room. Check your connection and launch pass.")
			return
		if peer.create_server(local, max_clients) != OK:
			stop()
			failed.emit("Couldn't open the raid port.")
			return
		hosted.emit(_code, peer)
		_poll(peer, run)
	else:
		if not result.has("ip") or not result.has("port"):
			failed.emit("Couldn't join. Check the code and your Vapor connection.")
			return
		if peer.create_client(result.ip, int(result.port), 0, 0, 0, local) != OK:
			failed.emit("Couldn't connect to the host.")
			return
		joining.emit(peer)


func _discover(udp: PacketPeerUDP, run: int) -> int:
	var server := str(ProjectSettings.get_setting("vapor/stun_host", "stun.cloudflare.com"))
	var lookup := IP.resolve_hostname_queue_item(server, IP.TYPE_IPV4)
	if lookup == IP.RESOLVER_INVALID_ID:
		return 0
	var start := Time.get_ticks_msec()
	while IP.get_resolve_item_status(lookup) == IP.RESOLVER_STATUS_WAITING and run == _generation and Time.get_ticks_msec() - start < 4000:
		await get_tree().process_frame
	var address := ""
	if IP.get_resolve_item_status(lookup) == IP.RESOLVER_STATUS_DONE:
		address = IP.get_resolve_item_address(lookup)
	IP.erase_resolve_item(lookup)
	if run != _generation or address.is_empty() or udp.connect_to_host(address, _stun_port) != OK:
		return 0
	_stun_ip = address
	var query := Stun.request()
	for delay in [500, 1000, 2000]:
		udp.put_packet(query)
		var until := Time.get_ticks_msec() + int(delay)
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			if run != _generation:
				return 0
			if udp.get_available_packet_count():
				var mapped := Stun.mapped_port(udp.get_packet(), query)
				if mapped:
					return mapped
	return 0


func _poll(peer: ENetMultiplayerPeer, run: int) -> void:
	var misses := 0
	var keepalive := 0
	while run == _generation:
		if Time.get_ticks_msec() >= keepalive:
			peer.host.socket_send(_stun_ip, _stun_port, Stun.request(true))
			keepalive = Time.get_ticks_msec() + 15000
		var result := await _post("poll", {"code": _code})
		if run != _generation:
			return
		misses = 0 if result.has("peers") else misses + 1
		if misses >= 3:
			stop()
			expired.emit()
			return
		for endpoint in result.get("peers", []):
			# Shorter than an ENet header, discarded by the receiving game.
			peer.host.socket_send(endpoint.ip, int(endpoint.port), PackedByteArray([0]))
		await get_tree().create_timer(2.0, true, false, true).timeout


func _post(action: String, fields: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	http.max_redirects = 0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	fields.game_id = _game
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _pass])
	var err := http.request(_api + "/v1/rooms/" + action, headers, HTTPClient.METHOD_POST, JSON.stringify(fields))
	if err != OK:
		http.queue_free()
		return {}
	var response: Array = await http.request_completed
	http.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return {}
	var data = JSON.parse_string(response[3].get_string_from_utf8())
	return data if data is Dictionary else {}
