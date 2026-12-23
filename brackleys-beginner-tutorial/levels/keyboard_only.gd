extends Node
## Whatever is under this node exists only without a touchscreen: help for the
## parts of a level that need aiming, which the keyboard can't do.


func _enter_tree() -> void:
	if DisplayServer.is_touchscreen_available():
		queue_free()
