extends Node
## Autoload `Impact`: the speed of the game and the camera shake, which sell a strong hit, for the knight and
## the enemies alike. Several at once don't add up: the longest freeze and the
## strongest shake win.

const FREEZE_SCALE := 0.05  # how slow the game runs while frozen
const SHAKE_DECAY := 12.0

var _freezes := 0
var _speed := 1.0  # when not frozen
var _shake := 0.0


## Freezes the action for a moment (real seconds, so slow motion doesn't
## stretch it).
func freeze(duration: float) -> void:
	_freezes += 1
	Engine.time_scale = FREEZE_SCALE
	await get_tree().create_timer(duration, true, false, true).timeout
	_freezes -= 1
	if _freezes == 0:
		Engine.time_scale = _speed


## The game runs at this speed until told otherwise: 1 = normal. A freeze goes on top of it.
func slow_motion(speed: float) -> void:
	_speed = speed
	if _freezes == 0:
		Engine.time_scale = speed


func speed() -> float:
	return _speed


## Shakes the camera. `strength` in world pixels.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _process(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = move_toward(_shake, 0.0, SHAKE_DECAY * delta)
	var camera := get_viewport().get_camera_2d()
	if camera:
		# Zero again when the shake is over.
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
