extends Spell
## Fire: a small flame that hurts the enemy it hits.

const OUTER := Color(1.0, 0.3, 0.08)
const MIDDLE := Color(1.0, 0.66, 0.15)
const CORE := Color(1.0, 0.96, 0.75)


func _draw_bolt() -> void:
	draw_circle(Vector2.ZERO, 7.0 + 0.6 * sin(_age * 40.0), Color(OUTER, 0.2))
	_draw_flame(4.2, 11.0, OUTER, 0.0)
	_draw_flame(3.0, 7.0, MIDDLE, 1.3)
	_draw_flame(1.7, 3.5, CORE, 2.6)


## A round head with a pointed tail that waves behind it.
func _draw_flame(radius: float, tail: float, color: Color, phase: float) -> void:
	var points := PackedVector2Array()
	for i in 11:
		points.append(Vector2.from_angle(-PI / 2.0 + PI * i / 10.0) * radius)
	var wave := sin(_age * 35.0 + phase)
	var length := tail * (1.0 + 0.2 * sin(_age * 50.0 + phase))
	points.append(Vector2(-length * 0.5, radius * (0.6 + 0.2 * wave)))
	points.append(Vector2(-length, radius * 0.5 * wave))
	points.append(Vector2(-length * 0.5, -radius * (0.6 - 0.2 * wave)))
	draw_colored_polygon(points, color)
