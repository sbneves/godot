extends Node
## Player preferences (autoload `Settings`): music and effects volume, the
## position and size of each on-screen touch control, the floating move stick,
## the fire's auto-aim, and the Developer menu's movement and spell changes and
## FPS counter. Saved to
## user://settings.cfg (on the Web the browser keeps it in IndexedDB), so they
## survive reloads.

signal touch_layout_changed
signal floating_stick_changed
signal tuning_changed
signal show_fps_changed
signal fire_auto_aim_changed

const PATH := "user://settings.cfg"
## Saved offsets are relative to the default spots in touch_controls.gd. Rename
## this key when those defaults change, so old offsets are not applied on top.
const TOUCH_LAYOUT_KEY := "layout_v2"
## Renamed when it became on by default: the old key was saved as off on every
## device, chosen or not.
const FLOATING_STICK_KEY := "floating_stick_v2"
const SWAP_KEY := "hands/swapped"
const MIN_TOUCH_SCALE := 0.6
const MAX_TOUCH_SCALE := 1.8

## 0..1, multiplies the volume set in default_bus_layout.tres.
var music_volume := 1.0
var sfx_volume := 1.0
## Touch control name -> {"offset": Vector2, "scale": float}. The offset is
## measured from the control's default spot, so it follows screen rotation.
var touch_layout := {}
## The move stick moves to wherever the thumb lands (see touch_controls.gd).
var floating_stick := true
## Fire cast without aiming goes to the nearest enemy (see spell_caster.gd).
var fire_auto_aim := true
## Set in Pause > Developer; only changed values are here. PlayerStats property
## -> number, which the player applies over player/knight.tres, or
## "<spell>/<property>" (such as "fire/radius") -> number, which Spell applies
## over its scene.
var tuning := {}
## The FPS counter on the HUD, also set in Pause > Developer.
var show_fps := false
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


func set_floating_stick(value: bool) -> void:
	floating_stick = value
	Debug.event("settings", "floating stick %s" % ("on" if value else "off"))
	floating_stick_changed.emit()


func set_tuning(property: String, value: float) -> void:
	tuning[property] = value
	Debug.event("settings", "tuning %s %s" % [property, value])
	tuning_changed.emit()


## Fire and wind in the other hand, where each one is another spell (spell_caster.gd): a test, switched on in
## the pause menu of the combat sandbox or in Pause > Developer > Combat.
func hands_swapped() -> bool:
	return tuning.get(SWAP_KEY, 0.0) > 0.0


func clear_tuning(property: String) -> void:
	if tuning.erase(property):
		Debug.event("settings", "tuning %s default" % property)
	tuning_changed.emit()


## Puts these properties back to their defaults.
func reset_tuning(properties: Array[String]) -> void:
	for property in properties:
		tuning.erase(property)
	Debug.event("settings", "tuning reset")
	tuning_changed.emit()


func set_show_fps(value: bool) -> void:
	show_fps = value
	Debug.event("settings", "fps counter %s" % ("on" if value else "off"))
	show_fps_changed.emit()


func set_fire_auto_aim(value: bool) -> void:
	fire_auto_aim = value
	Debug.event("settings", "fire auto-aim %s" % ("on" if value else "off"))
	fire_auto_aim_changed.emit()


func save() -> void:
	Debug.event("settings", "saved music %.2f sfx %.2f touch %s" % [
		music_volume, sfx_volume, touch_layout])
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("touch", FLOATING_STICK_KEY, floating_stick)
	cfg.set_value("touch", TOUCH_LAYOUT_KEY, touch_layout)
	cfg.set_value("controls", "auto_aim", fire_auto_aim)
	cfg.set_value("developer", "health_scale", 100)
	cfg.set_value("developer", "tuning", tuning)
	cfg.set_value("developer", "show_fps", show_fps)
	cfg.save(PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if persist and cfg.load(PATH) == OK:
		set_music_volume(cfg.get_value("audio", "music", 1.0))
		set_sfx_volume(cfg.get_value("audio", "sfx", 1.0))
		floating_stick = cfg.get_value("touch", FLOATING_STICK_KEY, true)
		var layout = cfg.get_value("touch", TOUCH_LAYOUT_KEY, {})
		touch_layout = layout if layout is Dictionary else {}
		fire_auto_aim = cfg.get_value("controls", "auto_aim", true)
		var saved_tuning = cfg.get_value("developer", "tuning", {})
		tuning = saved_tuning if saved_tuning is Dictionary else {}
		if not cfg.has_section_key("developer", "health_scale"):
			# From when a slime had 3 of health, not 100.
			for property: String in tuning:
				if property.ends_with("damage"):
					tuning[property] = roundf(tuning[property] * 100.0 / 3.0)
		show_fps = cfg.get_value("developer", "show_fps", false)
	else:
		set_music_volume(1.0)
		set_sfx_volume(1.0)
		floating_stick = true
		touch_layout = {}
		fire_auto_aim = true
		tuning = {}
		show_fps = false
	floating_stick_changed.emit()
	touch_layout_changed.emit()
	fire_auto_aim_changed.emit()
	tuning_changed.emit()
	show_fps_changed.emit()


func _apply_volume(bus: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_db(idx, _base_db.get(bus, 0.0) + linear_to_db(value))
	Debug.event("settings", "%s volume %.2f" % [bus, value])
