class_name HealthBar
extends Node2D
## Small pixel-art health bar that floats above its parent. Every Enemy creates
## one by itself (see enemy.gd). It stays hidden until the first damage, and
## fades out when the health runs out.

const SIZE := Vector2(16.0, 2.0)  # the inside, without the border
const BORDER_COLOR := Color("1f1a24")
const EMPTY_COLOR := Color("54414e")
const FILL_COLOR := Color("e0403f")
## What was just lost stays in this color for a moment, then drains away.
const LOST_COLOR := Color("ffe9c4")
const LOST_DELAY := 0.25
const DRAIN_TIME := 0.25
const FADE_TIME := 0.25

## 0..1: current health, and the part still draining behind it.
var ratio := 1.0
var _shown_ratio := 1.0
var _tween: Tween


func _ready() -> void:
	hide()


func set_health(health: int, max_health: int) -> void:
	var new_ratio := clampf(float(health) / max_health, 0.0, 1.0) if max_health > 0 else 0.0
	if new_ratio == ratio:
		return
	ratio = new_ratio
	_shown_ratio = maxf(_shown_ratio, ratio)
	show()
	queue_redraw()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if ratio > 0.0:
		_tween.tween_interval(LOST_DELAY)
	_tween.tween_method(_set_shown_ratio, _shown_ratio, ratio, DRAIN_TIME)
	if ratio <= 0.0:
		_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)


func _set_shown_ratio(value: float) -> void:
	_shown_ratio = value
	queue_redraw()


func _draw() -> void:
	var top_left := Vector2(-SIZE.x / 2.0, -SIZE.y)
	draw_rect(Rect2(top_left, SIZE).grow(1.0), BORDER_COLOR)
	draw_rect(Rect2(top_left, SIZE), EMPTY_COLOR)
	draw_rect(Rect2(top_left, Vector2(SIZE.x * _shown_ratio, SIZE.y)), LOST_COLOR)
	draw_rect(Rect2(top_left, Vector2(SIZE.x * ratio, SIZE.y)), FILL_COLOR)
