extends Node
## Player preferences (autoload `Settings`): music and effects volume, and the
## position and size of each on-screen touch control. Saved to
## user://settings.cfg (on the Web the browser keeps it in IndexedDB), so they
## survive reloads.

signal touch_layout_changed

const PATH := "user://settings.cfg"
const MIN_TOUCH_SCALE := 0.6
const MAX_TOUCH_SCALE := 1.8

## 0..1, multiplies the volume set in default_bus_layout.tres.
var music_volume := 1.0
var sfx_volume := 1.0
## Touch control name -> {"offset": Vector2, "scale": float}. The offset is
## measured from the control's default spot, so it follows screen rotation.
var touch_layout := {}
## Tests turn this off so they neither read nor overwrite the real file.
var persist := true

var _base_db := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		var idx := AudioServer.get_bus_index(bus)
		if idx >= 0:
			_base_db[bus] = AudioServer.get_bus_volume_db(idx)
	load_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_volume("Music", music_volume)


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_volume("SFX", sfx_volume)


func touch_offset(control: String) -> Vector2:
	return touch_layout.get(control, {}).get("offset", Vector2.ZERO)


func touch_scale(control: String) -> float:
	return touch_layout.get(control, {}).get("scale", 1.0)


func set_touch(control: String, offset: Vector2, scale: float) -> void:
	scale = clampf(scale, MIN_TOUCH_SCALE, MAX_TOUCH_SCALE)
	touch_layout[control] = {"offset": offset, "scale": scale}
	touch_layout_changed.emit()


func reset_touch_layout() -> void:
	touch_layout.clear()
	Debug.event("settings", "touch layout reset")
	touch_layout_changed.emit()


func save() -> void:
	Debug.event("settings", "saved music %.2f sfx %.2f touch %s" % [
		music_volume, sfx_volume, touch_layout])
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("touch", "layout", touch_layout)
	cfg.save(PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if persist and cfg.load(PATH) == OK:
		set_music_volume(cfg.get_value("audio", "music", 1.0))
		set_sfx_volume(cfg.get_value("audio", "sfx", 1.0))
		var layout = cfg.get_value("touch", "layout", {})
		touch_layout = layout if layout is Dictionary else {}
	else:
		set_music_volume(1.0)
		set_sfx_volume(1.0)
		touch_layout = {}
	touch_layout_changed.emit()


func _apply_volume(bus: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_db(idx, _base_db.get(bus, 0.0) + linear_to_db(value))
	Debug.event("settings", "%s volume %.2f" % [bus, value])
