extends CanvasLayer
## What is always on screen while playing: the knight's health bar, in
## the top-left corner. game.gd connects it to the player's `health_changed`.
## The FPS counter (fps_counter.gd) is here too, off by default.

const TouchControls := preload("res://ui/touch_controls.gd")

@onready var health_bar: Control = $Health
@onready var fps: Label = $Fps


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


## `animate` = false shows the values right away (when the level starts).
func set_health(health: int, max_health: int, animate := true) -> void:
	health_bar.set_health(health, max_health, animate)


## Same margins as the pause button in the opposite corner.
func _layout() -> void:
	var insets := TouchControls.safe_area_insets(get_viewport().get_visible_rect().size)
	health_bar.position = insets.position + Vector2.ONE * TouchControls.MIN_MARGIN
	fps.offset_top = insets.position.y + TouchControls.MIN_MARGIN
