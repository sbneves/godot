class_name MoveStick
extends VirtualJoystick
## The move stick. When it floats, its touch area is half the screen
## (touch_controls.gd), so it leaves alone the touches on any button there.


func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	for button in get_parent().get_children():
		if button is TouchScreenButton:
			var area := Rect2(button.position, button.texture_normal.get_size() * button.scale)
			if area.has_point(position + point):
				return false
	return true
