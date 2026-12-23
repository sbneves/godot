extends Label
## Frames per second, at the top center of the HUD. Off by default; switched on
## in Pause > Developer (`Settings.show_fps`). The engine updates the number
## once per second. Runs while paused too, so the switch can be seen working.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.show_fps_changed.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	text = "%d FPS" % Engine.get_frames_per_second()


func _refresh() -> void:
	visible = Settings.show_fps
	set_process(visible)
