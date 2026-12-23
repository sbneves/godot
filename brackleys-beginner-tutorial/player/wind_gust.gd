extends Node2D
## The puff of wind under the knight's feet when he jumps. Only a visual: it
## stays where he took off, spreads along the ground and frees itself.

const LIFETIME := 0.45
const COLOR := Color(0.8, 0.97, 1.0)

var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / LIFETIME, 0.0, 1.0)
	var spread := 1.0 - (1.0 - t) * (1.0 - t)  # fast at first
	var alpha := 1.0 - t * t * t
	# A flat ring that widens on the ground.
	draw_set_transform(Vector2(0.0, -1.0), 0.0, Vector2(1.0, 0.28))
	draw_arc(Vector2.ZERO, lerpf(4.0, 15.0, spread), 0.0, TAU, 28, Color(COLOR, 0.8 * alpha), 2.0)
	# A curl rolling away on each side.
	for side: float in [-1.0, 1.0]:
		var center := Vector2(side * lerpf(4.0, 14.0, spread), -3.0 - 2.0 * spread)
		draw_set_transform(center, 0.0, Vector2(side, 1.0))
		draw_arc(Vector2.ZERO, 3.0, PI * 0.5 - 4.4 * (1.0 - 0.4 * t), PI * 0.5, 14, Color(COLOR, alpha), 1.6)
		draw_line(Vector2(-8.0 * (1.0 - 0.5 * t), 3.0), Vector2(0.0, 3.0), Color(COLOR, alpha), 1.6)
	# Streaks that lift him.
	draw_set_transform(Vector2.ZERO)
	for x: float in [-5.0, 0.0, 5.0]:
		var bottom := -2.0 - 10.0 * spread
		var length := (7.0 if x == 0.0 else 4.5) * (1.0 - t)
		draw_line(Vector2(x, bottom), Vector2(x, bottom - length), Color(COLOR, 0.9 * alpha), 1.4)
