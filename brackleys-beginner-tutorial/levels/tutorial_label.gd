extends Label
## A hint written in the level. Shows `touch_text` instead of the normal text
## on touch devices (e.g. "Hold Space to jump higher" -> "Hold jump to go higher").

@export_multiline var touch_text := ""


func _ready() -> void:
	if touch_text and DisplayServer.is_touchscreen_available():
		text = touch_text
