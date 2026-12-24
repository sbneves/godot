extends Node
## Optional event log, mainly for automated tests. Off by default, so normal
## play prints nothing. Turn it on with:
##   - headless / desktop: godot --path . -- --debug
##   - Web: add ?debug=1 to the page URL (lines go to the browser console)
##   - previews with the crash log (tools/crash_log.js): always on
## Each line is one event, never one per frame, e.g.
##   [DBG f=245 t=4.08s] player: state NORMAL -> DAMAGE hp 2 -> 1 (Area2D)
## Tests can also set `enabled = true` and listen to the `logged` signal.

signal logged(category: String, message: String)

var enabled := false
## Print each event. Tests may turn this off and only use the signal.
var echo := true

var _last_axis := 0.0
var _last_jump := false


func _ready() -> void:
	# Keep logging input and menus while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = _requested()
	get_tree().scene_changed.connect(_on_scene_changed)


func event(category: String, message: String) -> void:
	if not enabled:
		return
	if echo:
		print("[DBG f=%d t=%.2fs] %s: %s" % [
			Engine.get_physics_frames(), Time.get_ticks_msec() / 1000.0, category, message])
	logged.emit(category, message)


func _physics_process(_delta: float) -> void:
	if not enabled:
		return
	# Input from the keyboard and from the touch controls goes through the same
	# actions, so watching the actions covers both. Logged only on change.
	var axis := snappedf(Input.get_axis("move_left", "move_right"), 0.1)
	if axis != _last_axis:
		event("input", "move axis %.1f -> %.1f" % [_last_axis, axis])
		_last_axis = axis
	var jump := Input.is_action_pressed("jump")
	if jump != _last_jump:
		event("input", "jump %s" % ("pressed" if jump else "released"))
		_last_jump = jump


func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	event("scene", "loaded %s" % (scene.scene_file_path if scene else "<none>"))


func _requested() -> bool:
	if "--debug" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web"):
		var query = JavaScriptBridge.eval("window.location.search", true)
		return query is String and "debug=1" in query \
			or JavaScriptBridge.eval("String(window.crashLog)", true) == "true"
	return false
