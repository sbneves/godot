extends CanvasLayer
## Screen fade (autoload `Transition`): fades to black, changes the scene and
## fades back in. Used to restart the level after a death and to go to the
## next level (GameState calls it).

const FADE_OUT := 0.4
const FADE_IN := 0.3

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color.BLACK
	_rect.modulate.a = 0.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func reload_scene() -> void:
	_fade(get_tree().reload_current_scene)


func change_scene(path: String) -> void:
	_fade(get_tree().change_scene_to_file.bind(path))


## Fades out, runs `swap` (the scene change) and fades back in.
func _fade(swap: Callable) -> void:
	if _busy:
		return
	_busy = true
	Debug.event("scene", "fade out")
	var out := create_tween().set_ignore_time_scale()
	out.tween_property(_rect, "modulate:a", 1.0, FADE_OUT)
	await out.finished
	swap.call()
	var back := create_tween().set_ignore_time_scale()
	back.tween_property(_rect, "modulate:a", 0.0, FADE_IN)
	await back.finished
	_busy = false
