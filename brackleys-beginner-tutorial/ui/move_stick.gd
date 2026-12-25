class_name MoveStick
extends VirtualJoystick
## The move stick. When it floats, its touch area is half the screen
## (touch_controls.gd): a touch there becomes its center, which stays put during
## the drag and after it, until the next touch. It leaves alone the touches on
## any button in that half.

const NO_SPOT := Vector2(-1, -1)

## The center chosen by the last touch, as a share of the touch area. Static, so
## it survives the scene reload after a death.
static var spot := NO_SPOT

var _finger := -1


## Runs before the native code handles the same event. Changing the offset resets
## the stick, so it is only done as a new touch begins.
func _gui_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if not touch.pressed:
		if touch.index == _finger:
			_finger = -1
	elif _finger == -1:
		_finger = touch.index
		if joystick_mode == JOYSTICK_DYNAMIC:
			spot = touch.position / size
			initial_offset_ratio = spot


func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	for button in get_parent().get_children():
		if button is TouchScreenButton:
			var area := Rect2(button.position, button.texture_normal.get_size() * button.scale)
			if area.has_point(position + point):
				return false
	return true
