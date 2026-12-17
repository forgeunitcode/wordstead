extends Node

## Vapor add-on. Sends game events to Vapor.
##
## Setup (Project Settings):
##   application/config/version  your release version, like 3.1.0 (required)
##   vapor/game_id               your game's id in Vapor, like mournstar
##   vapor/api_url               the Vapor API address
##   vapor/dev_pass              a test pass, used only in debug builds
##
## In your game:
##   Vapor.track("item_used", {"item": card_id, "category": "vampire"})
##   Vapor.status("in_climb", {"floor": 9})
##
## session_start and session_end are sent for you. If the game wasn't started by
## the Vapor launcher (no launch pass), the add-on does nothing at all.
##
## Browser games: the launcher adds the pass to the game's address, and events go to the
## address the game was served from. Opened from a phone's home screen, nothing is sent.

const SDK_VERSION := "0.1.1"
const QUEUE_PATH := "user://vapor_queue.json"
const FLUSH_SECONDS := 10.0
const MAX_QUEUE := 2000
const MAX_BATCH := 100

## True when Vapor is set up and the game has a launch pass.
var enabled := false

var _api_url := ""
var _pass := ""
var _header := {}
var _queue: Array = []
var _http: HTTPRequest
var _in_flight := 0
var _started_msec := 0
var _ended := false
var _on_pagehide: JavaScriptObject  # kept so the browser callback stays alive


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep sending while the game is paused
	_api_url = str(ProjectSettings.get_setting("vapor/api_url", "")).strip_edges().trim_suffix("/")
	var game_id := str(ProjectSettings.get_setting("vapor/game_id", "")).strip_edges()
	var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	_pass = preload("session.gd").launch_pass()
	if OS.has_feature("web"):
		_api_url = preload("session.gd").web_api_url()
	if _api_url == "" or game_id == "" or _pass == "":
		return
	if version == "":
		push_warning("Vapor: set Project Settings > Application > Config > Version. Nothing is sent without it.")
		return

	enabled = true
	_header = {
		"game_id": game_id,
		"game_version": version,
		"platform": _platform(),
		"session_id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"sdk_version": SDK_VERSION,
	}
	_load_queue()

	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

	var timer := Timer.new()
	timer.wait_time = FLUSH_SECONDS
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(flush)

	_started_msec = Time.get_ticks_msec()
	track("session_start")
	flush()

	# A browser tab never says it is closing, so listen for the page going away.
	if OS.has_feature("web"):
		_on_pagehide = JavaScriptBridge.create_callback(func(_args): _end_session())
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _on_pagehide)


## Record an event from the data menu. Props must match your game card.
func track(event_name: String, props: Dictionary = {}) -> void:
	if not enabled:
		return
	_queue.append({
		"h": _header,
		"e": {"name": event_name, "props": props, "time": Time.get_unix_time_from_system()},
	})
	if _queue.size() > MAX_QUEUE:
		_queue = _queue.slice(_queue.size() - MAX_QUEUE)


## Set what the player is doing. status_id must be one of your card's status lines.
func status(status_id: String, values: Dictionary = {}) -> void:
	if values.is_empty():
		track("status", {"status": status_id})
	else:
		track("status", {"status": status_id, "values": values})


## Send queued events now. Called every few seconds on its own.
func flush() -> void:
	if not enabled or _in_flight > 0 or _queue.is_empty():
		return
	# One batch shares one header, so only take events from the same session.
	var header: Dictionary = _queue[0]["h"]
	var events: Array = []
	for item in _queue:
		if events.size() >= MAX_BATCH or item["h"]["session_id"] != header["session_id"]:
			break
		events.append(item["e"])
	var body := JSON.stringify({"header": header, "events": events})
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _pass])
	var err := _http.request(_api_url + "/v1/events", headers, HTTPClient.METHOD_POST, body)
	if err == OK:
		_in_flight = events.size()


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var sent := _in_flight
	_in_flight = 0
	if result != HTTPRequest.RESULT_SUCCESS:
		return  # Offline or server down: keep everything and try again later.
	if code == 200:
		_queue = _queue.slice(sent)
		if OS.is_debug_build():
			var reply = JSON.parse_string(body.get_string_from_utf8())
			if reply is Dictionary and reply.get("rejected", []).size() > 0:
				for r in reply["rejected"]:
					push_warning("Vapor rejected %s: %s" % [r.get("name", "?"), r.get("reason", "")])
		_save_queue()
	elif code == 400 or code == 413:
		# The batch itself is wrong (bad header or too big). Drop it so it can't block the queue.
		push_warning("Vapor: batch dropped: " + body.get_string_from_utf8())
		_queue = _queue.slice(sent)
		_save_queue()
	elif code == 401:
		push_warning("Vapor: the launch pass was refused. Events are kept until the next launch.")
		enabled = false
		_save_queue()
	# 429 and 5xx: keep the queue and retry on the next tick.


func _exit_tree() -> void:
	_end_session()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_end_session()


func _end_session() -> void:
	if not enabled or _ended:
		return
	_ended = true
	track("session_end", {"seconds": int((Time.get_ticks_msec() - _started_msec) / 1000)})
	# The game is closing, so the request may not finish. The queue is saved and sent next launch.
	_save_queue()


func _platform() -> String:
	match OS.get_name():
		"Windows":
			return "windows"
		"macOS":
			return "macos"
		"Web":
			return "web"
		_:
			return "linux"


func _load_queue() -> void:
	if not FileAccess.file_exists(QUEUE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
	if parsed is Array:
		_queue = parsed


func _save_queue() -> void:
	var f := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_queue))
		f.close()
