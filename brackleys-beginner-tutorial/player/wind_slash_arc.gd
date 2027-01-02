class_name WindSlashArc
extends Node2D
## The drawing of the slash of the wind (wind_slash.gd applies the effect). It plays the frames of
## `sheet` once and frees itself, cut where the level stops the blade, as the cone is (wind_cone.gd).
## The sheet is made by tools/spell_fx/render.mjs, with the same SLASHES (REACHES), SLASH_ANGLE
## (HALF_ANGLE), MARGIN and FPS: one row per size, the nearest one is bent to fit.

const REACHES: Array[int] = [50, 58, 65]
const HALF_ANGLE := 75.0
const MARGIN := 1
const FPS := 30.0
const ALPHA := 0.7  # it is air

var sheet: Texture2D
var _age := 0.0
var _row := 0
var _points := PackedVector2Array()
var _sheet_points := PackedVector2Array()


## `side`: 1 = the blade goes clockwise, -1 = the other way.
func setup(outline: PackedVector2Array, direction: Vector2, reach: float, half_angle: float, side: float) -> void:
	for i in REACHES.size():
		if absf(log(reach / REACHES[i])) < absf(log(reach / REACHES[_row])):
			_row = i
	for point in outline:
		var offset := point - outline[0]
		_points.append(offset)
		var angle := side * direction.angle_to(offset) / half_angle * deg_to_rad(HALF_ANGLE) if offset else 0.0
		_sheet_points.append(Vector2.from_angle(angle) * offset.length() / reach * REACHES[_row])


func _process(delta: float) -> void:
	_age += delta
	if frame() >= frame_count():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if frame() >= frame_count() or _points.size() < 3:
		return
	var tip := Vector2(frame() * cell(REACHES.size() - 1).x + MARGIN, cell(_row).y / 2.0)
	for i in _row:
		tip.y += cell(i).y
	var uvs := PackedVector2Array()
	for point in _sheet_points:
		uvs.append((tip + point) / sheet.get_size())
	WindCone.draw_fan(self, _points, Color(1.0, 1.0, 1.0, ALPHA), uvs, sheet)


func frame() -> int:
	return int(_age * FPS)


func frame_count() -> int:
	return sheet.get_width() / cell(REACHES.size() - 1).x


static func cell(row: int) -> Vector2i:
	return Vector2i(REACHES[row] + 2 * MARGIN, 2 * (REACHES[row] + MARGIN))
