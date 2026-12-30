extends Control
## The knight's health, as a bar in the colors of the enemies' one (HealthBar). What was just lost stays pale for
## a moment and then drains away; healing fills it up. The bar is as long as his maximum health.

const Bar := preload("res://components/health_bar.gd")
## Screen pixels per art pixel, the same as the camera zoom.
const PIXEL := 4.0
## Art pixels, of the inside.
const LENGTH := 72.0  # with 100 of maximum health
const MAX_LENGTH := 160.0
const THICKNESS := 5.0
const LOST_DELAY := 0.35
## Of the whole bar per second.
const DRAIN_SPEED := 1.0
const HEAL_SPEED := 0.8

## 0..1: the health, the part drawn in red and the pale one behind it.
var ratio := 1.0
var fill := 1.0
var lost := 1.0
var _length := LENGTH
var _delay_left := 0.0


func set_health(health: int, max_health: int, animate := true) -> void:
	var old := ratio
	ratio = clampf(float(health) / maxi(max_health, 1), 0.0, 1.0)
	_length = roundf(clampf(LENGTH * max_health / 100.0, THICKNESS, MAX_LENGTH))
	custom_minimum_size = Vector2(_length + 2.0, THICKNESS + 2.0) * PIXEL
	if not animate:
		fill = ratio
		lost = ratio
	elif ratio < old:
		fill = minf(fill, ratio)
		_delay_left = LOST_DELAY
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	fill = move_toward(fill, ratio, HEAL_SPEED * delta)
	_delay_left = maxf(_delay_left - delta, 0.0)
	if lost < fill:
		lost = fill
	elif _delay_left <= 0.0:
		lost = move_toward(lost, fill, DRAIN_SPEED * delta)
	queue_redraw()
	set_process(fill != ratio or lost != fill)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * PIXEL)
	draw_rect(Rect2(0.0, 0.0, _length + 2.0, THICKNESS + 2.0), Bar.BORDER_COLOR)
	draw_rect(Rect2(1.0, 1.0, _length, THICKNESS), Bar.EMPTY_COLOR)
	draw_rect(Rect2(1.0, 1.0, _pixels(lost), THICKNESS), Bar.LOST_COLOR)
	draw_rect(Rect2(1.0, 1.0, _pixels(fill), THICKNESS), Bar.FILL_COLOR)


## Whole art pixels, and at least one while there is something left.
func _pixels(part: float) -> float:
	return ceilf(snappedf(part * _length, 0.01))
