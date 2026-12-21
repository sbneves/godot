extends AnimatableBody2D
## A platform that moves back and forth by `offset`, waiting `pause` seconds
## at each end. Set the values per platform in the level.

@export var offset := Vector2(100, 0)
## Seconds for one way.
@export var travel_time := 2.0
@export var pause := 1.0


func _ready() -> void:
	var start := position
	var end := start + offset
	var tween := create_tween().set_loops()
	tween.tween_property(self, "position", end, travel_time)
	tween.tween_interval(pause)
	tween.tween_property(self, "position", start, travel_time)
	tween.tween_interval(pause)
