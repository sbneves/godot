extends Spell
## Wind: a gust that doesn't hurt, but throws the enemy far back (`push`).

const COLOR := Color(0.8, 0.97, 1.0)
const GLOW := Color(0.45, 0.85, 1.0)


func _draw_bolt() -> void:
	draw_circle(Vector2.ZERO, 6.5, Color(GLOW, 0.18))
	# Three crescents, one behind the other, that swell and shrink in turn.
	for i in 3:
		var radius := 6.5 - 1.3 * i + 0.7 * sin(_age * 30.0 - i * 1.5)
		var center := Vector2(-3.5 * i, 0.0)
		draw_arc(center, radius, -1.15, 1.15, 14, Color(COLOR, 0.95 - 0.25 * i), 1.6 - 0.3 * i)
	# And a little whirl in the middle.
	var turn := _age * 22.0
	for i in 2:
		draw_arc(Vector2(-1.0, 0.0), 2.4, turn + PI * i, turn + PI * i + 2.0, 8, COLOR, 0.9)
