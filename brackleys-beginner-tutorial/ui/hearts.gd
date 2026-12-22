extends Control
## A row of hearts, one per health point. Losing health drains a heart from top
## to bottom; healing fills it back.

const TEXTURE := preload("res://assets/ui/heart.png")
## heart.png has two frames side by side: full and empty.
const FRAME := Vector2(13.0, 12.0)
## Screen pixels per art pixel, the same as the camera zoom.
const PIXEL := 4.0
const SPACING := 8.0
const DRAIN_TIME := 0.45
## The heart grows this much when it changes, and settles back.
const POP := 0.3

## How full each heart is being drawn, 0..1.
var fills: Array[float] = []
var _pops: Array[float] = []
var _health := 0


func set_health(health: int, max_health: int, animate := true) -> void:
	_health = health
	var count := fills.size()
	fills.resize(max_health)
	_pops.resize(max_health)
	for i in max_health:
		if not animate or i >= count:
			fills[i] = _target(i)
			_pops[i] = 0.0
		elif fills[i] != _target(i):
			_pops[i] = 1.0
	custom_minimum_size = Vector2(
		max_health * (FRAME.x * PIXEL + SPACING) - SPACING, FRAME.y * PIXEL)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	var moving := false
	for i in fills.size():
		fills[i] = move_toward(fills[i], _target(i), delta / DRAIN_TIME)
		_pops[i] = move_toward(_pops[i], 0.0, delta / DRAIN_TIME)
		moving = moving or fills[i] != _target(i) or _pops[i] > 0.0
	queue_redraw()
	set_process(moving)


func _target(index: int) -> float:
	return 1.0 if index < _health else 0.0


func _draw() -> void:
	for i in fills.size():
		var area := Rect2(Vector2(i * (FRAME.x * PIXEL + SPACING), 0.0), FRAME * PIXEL)
		area = area.grow_individual(
			area.size.x * POP * _pops[i] / 2.0, area.size.y * POP * _pops[i] / 2.0,
			area.size.x * POP * _pops[i] / 2.0, area.size.y * POP * _pops[i] / 2.0)
		draw_texture_rect_region(TEXTURE, area, Rect2(Vector2(FRAME.x, 0.0), FRAME))
		# The full heart on top, cut at whole art pixels from the top down.
		var rows := roundf(FRAME.y * fills[i])
		var cut := FRAME.y - rows
		if rows > 0.0:
			var row_height := area.size.y / FRAME.y
			draw_texture_rect_region(TEXTURE,
				Rect2(area.position + Vector2(0.0, cut * row_height), Vector2(area.size.x, rows * row_height)),
				Rect2(0.0, cut, FRAME.x, rows))
