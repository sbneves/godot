extends Node
## Play data from testers (autoload `Telemetry`): where they die or give up, time per level,
## spells used, frame rate and errors. Anonymous: a random code stands for the player.
## Three things must be true before anything is recorded:
##   - this build may send: TELEMETRY=1 tools/export_web.sh on the Web, `-- --telemetry` elsewhere;
##   - URL and KEY below point to a database (tools/telemetry/schema.sql);
##   - the player has read the notice (ui/telemetry_notice.tscn) and didn't turn it off in
##     Pause > Options.
## To record something new: Telemetry.track("name", {...}) for an event, or
## Telemetry.count("name") for a number that goes along with the level's events.
## What is waiting to be sent is kept on the device, so it survives a crash or no connection.

signal tracked(event: Dictionary)

## Address of the Supabase project and its publishable key, which is made to be public: it can
## only call ingest_events(). Never put a secret key here.
const URL := "https://yyurwgbdrnejovslrqww.supabase.co"
const KEY := "sb_publishable_pL2jIV1XSeCT17-i9zC3Zg_wpehizDN"

const STORE := "telemetry"
const SEND_EVERY := 30.0
## After a failure the wait doubles, up to this.
const SEND_EVERY_MAX := 600.0
## How often it notes that the game is still running, to tell a crash from leaving.
const ALIVE_EVERY := 5.0
const BATCH := 50
const QUEUE_MAX := 500
const ERRORS_MAX := 20
const SLOW_FRAME := 0.05

var url := URL
var key := KEY
## Which build this is (the commit, on the Web). Empty = this build doesn't record.
var build := ""

var _player := ""
var _session := ""
var _seq := 0
var _queue: Array = []
## What is known if the game dies now; empty while there is nothing to tell.
var _alive := {}

## Level being played ("" = none) and its numbers since it was picked.
var _level := ""
var _play_time := 0.0
var _counts := {}
var _frames := 0
var _slow_frames := 0
var _worst_frame := 0.0

var _http: HTTPRequest
var _sending := 0
var _send_wait := SEND_EVERY
var _send_left := 0.0
var _alive_left := 0.0
var _errors := {}
var _logger: ErrorLog
var _on_page: JavaScriptObject  # kept, or the page could no longer call it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build = _requested_build()
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	_http.request_completed.connect(_on_sent)
	add_child(_http)
	if can_record() and OS.has_feature("web"):
		_watch_page()
	refresh()


func _exit_tree() -> void:
	if _logger:
		OS.remove_logger(_logger)


## This build has somewhere to send to, so the player must be told.
func can_record() -> bool:
	return build != "" and url != ""


func should_tell() -> bool:
	return can_record() and Settings.share_data == Settings.ShareData.NOT_TOLD


func is_on() -> bool:
	return can_record() and Settings.share_data == Settings.ShareData.YES


## The OK of the notice, or the switch in the options.
func set_allowed(value: bool) -> void:
	Settings.share_data = Settings.ShareData.YES if value else Settings.ShareData.NO
	Settings.save()
	refresh()


## Starts a session if it is allowed and there is none; drops everything if not.
func refresh() -> void:
	if not is_on():
		if can_record():
			_forget()
		return
	if _session != "":
		return
	var saved := _load()
	_player = saved.get("player", "")
	if _player == "":
		_player = _new_id()
	_queue = saved.get("queue", [])
	_session = _new_id()
	_seq = 0
	_send_left = 0.0
	if _logger == null:
		_logger = ErrorLog.new(self)
		OS.add_logger(_logger)
	track("session_start", _device())
	var last: Dictionary = saved.get("alive", {})
	if not last.is_empty():
		# The last session never said goodbye: the page crashed or was killed.
		last["error"] = _take_page_error()
		track("crash", last)
	_note_alive()


func track(event: String, data := {}) -> void:
	if _session == "":
		return
	_seq += 1
	var row := {
		"player": _player, "session": _session, "seq": _seq, "build": build,
		"at": Time.get_unix_time_from_system(), "name": event, "level": _level, "data": data,
	}
	_queue.append(row)
	if _queue.size() > QUEUE_MAX:
		_queue.pop_front()
		_sending = maxi(_sending - 1, 0)
	_save()
	tracked.emit(row)


## Adds one to a number of the level being played.
func count(what: String) -> void:
	if _level != "":
		_counts[what] = _counts.get(what, 0) + 1


func start_level(level: String) -> void:
	end_level("left")
	if _session == "":
		return
	_level = level
	_play_time = 0.0
	_counts = {}
	_frames = 0
	_slow_frames = 0
	_worst_frame = 0.0
	track("level_start", {"tuned": not Settings.tuning.is_empty()})


func restart_level() -> void:
	var level := _level
	end_level("restart")
	if level != "":
		start_level(level)


## `how`: "complete", "restart" or "menu".
func end_level(how: String) -> void:
	if _level == "":
		return
	track("level_end", _progress({"how": how}))
	_level = ""


## `cause`: the HitBox that did it.
func death(cause: Node, is_fall: bool) -> void:
	count("deaths")
	var category = cause.get("debug_category") if cause else null
	track("death", _progress({"cause": str(category) if category else "?", "fall": is_fall}))


func checkpoint(id: String) -> void:
	track("checkpoint", _progress({"id": id}))


func _process(delta: float) -> void:
	if _session == "":
		return
	if _level != "" and not get_tree().paused:
		_play_time += delta
		_frames += 1
		_worst_frame = maxf(_worst_frame, delta)
		if delta > SLOW_FRAME:
			_slow_frames += 1
	_alive_left -= delta
	if _alive_left <= 0.0:
		_note_alive()
	_send_left -= delta
	if _send_left <= 0.0:
		_send()


## Where he is and the numbers so far, added to `data`.
func _progress(data: Dictionary) -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		data["x"] = roundi(player.global_position.x)
		data["y"] = roundi(player.global_position.y)
	data["time"] = snappedf(_play_time, 0.1)
	data["counts"] = _counts.duplicate()
	if _play_time > 0.0:
		data["fps"] = snappedf(_frames / _play_time, 0.1)
		data["slow_frames"] = _slow_frames
		data["worst_ms"] = roundi(_worst_frame * 1000.0)
	return data


## Nothing here identifies a person: only the kind of device.
func _device() -> Dictionary:
	var size := DisplayServer.window_get_size()
	var data := {
		"system": OS.get_name(), "touch": DisplayServer.is_touchscreen_available(),
		"screen": "%dx%d" % [size.x, size.y], "language": OS.get_locale_language(),
	}
	if OS.has_feature("web"):
		var agent := str(JavaScriptBridge.eval("navigator.userAgent", true))
		data["system"] = _find(agent, "iPhone OS [0-9_]+|iPad; CPU OS [0-9_]+|Android [0-9.]+|Windows|Mac OS X|Linux")
		data["browser"] = _find(agent, "(Edg|OPR|SamsungBrowser|CriOS|FxiOS|Firefox|Chrome|Version)/[0-9]+")
	return data


func _find(text: String, pattern: String) -> String:
	var found := RegEx.create_from_string(pattern).search(text)
	return found.get_string() if found else "?"


# --- sending -------------------------------------------------------------------

func _send() -> void:
	_send_left = _send_wait
	if _queue.is_empty() or _sending > 0:
		return
	_sending = mini(_queue.size(), BATCH)
	if _http.request(_address(), _headers(), HTTPClient.METHOD_POST, _body(_sending)) != OK:
		_on_sent(HTTPRequest.RESULT_CANT_CONNECT, 0, [], [])


func _on_sent(result: int, code: int, _response_headers: PackedStringArray, _response: PackedByteArray) -> void:
	var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	# The database will never take a batch it calls invalid: don't get stuck on it.
	if ok or code == 400 or code == 422:
		_queue = _queue.slice(_sending)
		_save()
	_sending = 0
	_send_wait = SEND_EVERY if ok else minf(_send_wait * 2.0, SEND_EVERY_MAX)
	# More waiting: don't take half a minute for each batch.
	_send_left = 1.0 if ok and _queue.size() >= BATCH else _send_wait
	Debug.event("telemetry", "sent, %d left" % _queue.size() if ok else "not sent (%d, %d)" % [result, code])


func _address() -> String:
	return url + "/rest/v1/rpc/ingest_events"


func _headers() -> PackedStringArray:
	return ["Content-Type: application/json", "apikey: " + key]


func _body(events: int) -> String:
	return JSON.stringify({"events": _queue.slice(0, events)})


# --- the page (Web) ------------------------------------------------------------

## On a phone, leaving is just hiding the page, and it may never come back.
func _watch_page() -> void:
	_on_page = JavaScriptBridge.create_callback(_on_page_visibility)
	JavaScriptBridge.get_interface("window").set("telemetryVisibility", _on_page)
	JavaScriptBridge.eval("""
		document.addEventListener('visibilitychange', () => window.telemetryVisibility(document.hidden));
		const keep = (text) => { try { localStorage.setItem('%s-error', String(text).slice(0, 1000)); } catch {} };
		addEventListener('error', (e) => keep(e.message + ' ' + (e.error && e.error.stack || '')));
		addEventListener('unhandledrejection', (e) => keep(e.reason && (e.reason.stack || e.reason)));
		document.addEventListener('webglcontextlost', () => keep('webglcontextlost'), true);
	""" % STORE, false)


func _on_page_visibility(args: Array) -> void:
	if _session == "":
		return
	if not args[0]:
		_note_alive()
		return
	track("hidden", _progress({}))
	_alive = {}
	_save()
	# A normal request dies with the page. These events stay in the queue and go again if the
	# player comes back; the database ignores the ones it already has.
	JavaScriptBridge.eval("fetch(%s, {method: 'POST', keepalive: true, headers: {'Content-Type': 'application/json', apikey: %s}, body: %s}).catch(() => {})" % [
		JSON.stringify(_address()), JSON.stringify(key), JSON.stringify(_body(BATCH))], true)


func _take_page_error() -> String:
	if not OS.has_feature("web"):
		return ""
	var text = JavaScriptBridge.eval("(() => { try { const t = localStorage.getItem('%s-error'); localStorage.removeItem('%s-error'); return t || ''; } catch { return ''; } })()" % [STORE, STORE], true)
	return text if text is String else ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _session != "":
		end_level("left")
		_alive = {}
		_save()


# --- what stays on the device --------------------------------------------------

func _note_alive() -> void:
	_alive_left = ALIVE_EVERY
	_alive = _progress({"in_level": _level, "after": _session})
	_save()


## On the Web, localStorage: unlike user://, it is written at once, so it survives a crash.
func _save() -> void:
	if not Settings.persist:
		return
	var text := JSON.stringify({"player": _player, "queue": _queue, "alive": _alive})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', %s); } catch {}" % [STORE, JSON.stringify(text)], true)
		return
	var file := FileAccess.open("user://%s.json" % STORE, FileAccess.WRITE)
	if file:
		file.store_string(text)


func _load() -> Dictionary:
	if not Settings.persist:
		return {}
	var text := ""
	if OS.has_feature("web"):
		var saved = JavaScriptBridge.eval("(() => { try { return localStorage.getItem('%s') || ''; } catch { return ''; } })()" % STORE, true)
		text = saved if saved is String else ""
	elif FileAccess.file_exists("user://%s.json" % STORE):
		text = FileAccess.get_file_as_string("user://%s.json" % STORE)
	var data = JSON.parse_string(text) if text != "" else null
	return data if data is Dictionary else {}


## The player turned it off: nothing of it stays, not even the code.
func _forget() -> void:
	_http.cancel_request()
	_sending = 0
	_session = ""
	_player = ""
	_queue = []
	_alive = {}
	_level = ""
	if not Settings.persist:
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.removeItem('%s'); localStorage.removeItem('%s-error'); } catch {}" % [STORE, STORE], true)
	elif FileAccess.file_exists("user://%s.json" % STORE):
		DirAccess.remove_absolute("user://%s.json" % STORE)


func _new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _requested_build() -> String:
	if OS.has_feature("web"):
		var id = JavaScriptBridge.eval("window.telemetryBuild || ''", true)
		return id if id is String else ""
	return "local" if "--telemetry" in OS.get_cmdline_user_args() else ""


## Each place in the code reports its error once, and a session only a few.
func _on_error(where: String, text: String) -> void:
	if _errors.has(where) or _errors.size() >= ERRORS_MAX:
		return
	_errors[where] = true
	track("error", {"where": where, "text": text.left(300)})


class ErrorLog extends Logger:
	var _telemetry: Node

	func _init(telemetry: Node) -> void:
		_telemetry = telemetry

	## Can come from any thread.
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			_telemetry._on_error.call_deferred("%s:%d" % [file, line], rationale if rationale else code)
