extends TouchScreenButton
## The magic button. It looks and sizes like the jump button.
## - Tap: casts straight ahead (the `attack` action) when the finger lifts.
## - Hold and drag out of the button: aims from the button's center to the
##   finger (actions aim_*); spell_caster.gd shows the line and casts when the
##   finger lifts. Dragging back onto the button drops the aim.
## The touch is tracked here because TouchScreenButton doesn't report drags.

## While aiming, the finger must come this far back in (share of the radius) to
## drop the aim, so a finger resting on the edge doesn't flicker.
const RETURN_RATIO := 0.7
## Slack for a press that starts on a corner, outside the drawn circle.
const CORNER_SLACK := 12.0

var _finger := -1
var _aiming := false
var _direction := Vector2.ZERO
## Distance from the center at which the finger counts as out of the button.
var _exit_radius := 0.0


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)


func _exit_tree() -> void:
	_reset()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _finger == -1 and is_visible_in_tree() and _rect().has_point(event.position):
				_finger = event.index
				_exit_radius = maxf(_radius(), _from_center(event.position).length() + CORNER_SLACK)
		elif event.index == _finger:
			if event.canceled:
				_reset()
			else:
				_release()
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(_from_center(event.position))


func _drag(offset: Vector2) -> void:
	if offset.length() > (_radius() * RETURN_RATIO if _aiming else _exit_radius):
		_aiming = true
		_direction = offset.normalized()
		_press_aim(_direction)
	elif _aiming:
		_drop_aim()
		_exit_radius = _radius()


func _release() -> void:
	_finger = -1
	if not _aiming:
		Debug.event("touch", "magic tapped")
		_tap_attack()
		return
	_aiming = false
	# A flick too fast for any physics frame to see it still casts.
	var caster := _caster()
	if caster and not caster.is_aiming():
		caster.cast_flick(_direction)
	_press_aim(Vector2.ZERO)


func _tap_attack() -> void:
	Input.action_press("attack")
	await get_tree().create_timer(0.05, true, true).timeout
	Input.action_release("attack")


## Forgets the current touch without casting.
func _reset() -> void:
	_finger = -1
	if _aiming:
		_drop_aim()


func _drop_aim() -> void:
	_aiming = false
	var caster := _caster()
	if caster:
		caster.cancel_aim()
	_press_aim(Vector2.ZERO)


func _press_aim(direction: Vector2) -> void:
	for a in [["aim_left", -direction.x], ["aim_right", direction.x],
			["aim_up", -direction.y], ["aim_down", direction.y]]:
		if a[1] > 0.0:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_reset()


func _caster() -> Node:
	return get_tree().get_first_node_in_group("spell_caster")


func _rect() -> Rect2:
	return Rect2(global_position, texture_normal.get_size() * scale)


func _radius() -> float:
	return _rect().size.x / 2.0


func _from_center(point: Vector2) -> Vector2:
	return point - _rect().get_center()
