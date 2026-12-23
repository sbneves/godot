extends SpellBlast
## The burst of the fire spell: a fireball with tongues of flame.

const MIDDLE := Color(1.0, 0.66, 0.15)
const CORE := Color(1.0, 0.96, 0.75)


func _init() -> void:
	color = Color(1.0, 0.75, 0.3)
	glow = Color(1.0, 0.3, 0.08)


func _draw_blast(t: float, size: float, alpha: float) -> void:
	draw_circle(Vector2.ZERO, size, Color(glow, 0.35 * alpha))
	draw_arc(Vector2.ZERO, size, 0.0, TAU, 40, Color(color, 0.9 * alpha), 2.0 * (1.0 - 0.6 * t))
	# The ball burns out from the hot core to the red edge.
	_draw_flames(size * 0.85, 0.0, Color(glow, 0.8 * alpha))
	_draw_flames(size * 0.62 * (1.0 - 0.4 * t), 0.4, Color(MIDDLE, 0.9 * alpha))
	draw_circle(Vector2.ZERO, size * 0.35 * (1.0 - t), Color(CORE, alpha))


func _draw_flames(size: float, turn: float, flame: Color) -> void:
	const TONGUES := 9
	var points := PackedVector2Array()
	for i in TONGUES * 2:
		var length := size if i % 2 == 0 else size * 0.62
		points.append(Vector2.from_angle(TAU * i / (TONGUES * 2) + turn) * length)
	draw_colored_polygon(points, flame)
