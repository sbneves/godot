extends Node2D
## The burst where a wind spell hits (wind_spell.gd does the pushing). Only a
## visual: it swells to `radius`, the area that gets pushed, and frees itself.

const LIFETIME := 0.35
const COLOR := Color(0.8, 0.97, 1.0)
const GLOW := Color(0.45, 0.85, 1.0)

var radius := 40.0
var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / LIFETIME, 0.0, 1.0)
	var spread := 1.0 - pow(1.0 - t, 3.0)  # fast at first
	var alpha := 1.0 - t * t
	var size := radius * lerpf(0.2, 1.0, spread)
	draw_circle(Vector2.ZERO, size, Color(GLOW, 0.25 * alpha))
	draw_arc(Vector2.ZERO, size, 0.0, TAU, 40, Color(COLOR, 0.9 * alpha), 2.0 * (1.0 - 0.6 * t))
	# Blades that whirl outwards.
	for i in 5:
		var angle := TAU * i / 5.0 + 2.5 * spread
		draw_arc(Vector2.ZERO, size * 0.72, angle, angle + 0.8, 10, Color(COLOR, alpha), 1.6)
		draw_arc(Vector2.ZERO, size * 0.42, angle + 0.6, angle + 1.3, 8, Color(COLOR, 0.8 * alpha), 1.2)
