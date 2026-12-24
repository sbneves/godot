class_name WindCone
extends Node2D
## The drawing of the wind (wind_spell.gd applies the effect). It plays the
## frames of `sheet` once and frees itself. It fills the cone that is affected,
## cut where the level stops it, and nothing outside.
## The sheet is made by tools/spell_fx/render.mjs, which has the same LENGTHS,
## HALF_ANGLES, MARGIN and FPS, and front() is also in wind_cone.mjs. It has one row per size, so that a pixel keeps
## about the same size with any charge; the nearest row is bent to fit exactly.

const LENGTHS: Array[int] = [36, 48, 60, 72, 84, 96]
const HALF_ANGLES: Array[float] = [24.0, 25.6, 27.2, 28.8, 30.4, 32.0]
const MARGIN := 1
const FPS := 30.0
## Seconds until the wind gets to the end of the cone.
const FRONT_TIME := 0.216

var sheet: Texture2D
var _age := 0.0
var _row := 0
var _points := PackedVector2Array()
## The same points in the sheet, in pixels from the tip of the cone.
var _sheet_points := PackedVector2Array()


## `outline`: the tip and then the far side, in the level (WindSpell.cone()).
func setup(outline: PackedVector2Array, direction: Vector2, length: float, half_angle: float) -> void:
	_row = nearest_row(length)
	for point in outline:
		var offset := point - outline[0]
		_points.append(offset)
		var angle := direction.angle_to(offset) / half_angle * deg_to_rad(HALF_ANGLES[_row]) if offset else 0.0
		_sheet_points.append(Vector2.from_angle(angle) * offset.length() / length * LENGTHS[_row])


func _process(delta: float) -> void:
	_age += delta
	if frame() >= frame_count():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if frame() >= frame_count() or _points.size() < 3:
		return
	var tip := Vector2(frame() * cell(LENGTHS.size() - 1).x + MARGIN, cell(_row).y / 2.0)
	for i in _row:
		tip.y += cell(i).y
	var uvs := PackedVector2Array()
	for point in _sheet_points:
		uvs.append((tip + point) / sheet.get_size())
	draw_fan(self, _points, Color.WHITE, uvs, sheet)


## How far the wind has got `age` seconds after the cast, as a part of the length.
## It bursts out and slows down.
static func front(age: float) -> float:
	return 0.1 + 0.9 * (1.0 - pow(1.0 - clampf(age / FRONT_TIME, 0.0, 1.0), 3.0))


func frame() -> int:
	return int(_age * FPS)


func frame_count() -> int:
	return sheet.get_width() / cell(LENGTHS.size() - 1).x


## The row whose size has to change the least to get to `length`.
static func nearest_row(length: float) -> int:
	var best := 0
	for i in LENGTHS.size():
		if absf(log(length / LENGTHS[i])) < absf(log(length / LENGTHS[best])):
			best = i
	return best


## Size in the sheet of a frame of a row.
static func cell(row: int) -> Vector2i:
	var half := ceili(LENGTHS[row] * sin(deg_to_rad(HALF_ANGLES[row])))
	return Vector2i(LENGTHS[row] + 2 * MARGIN, 2 * (half + MARGIN))


## Fills an outline made of a tip and its far side. draw_colored_polygon() can't:
## it fails on some of the shapes that the level cuts.
static func draw_fan(on: CanvasItem, points: PackedVector2Array, color: Color,
		uvs := PackedVector2Array(), texture: Texture2D = null) -> void:
	var indices := PackedInt32Array()
	for i in range(1, points.size() - 1):
		indices.append_array([0, i, i + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), indices, points,
		PackedColorArray([color]), uvs, PackedInt32Array(), PackedFloat32Array(),
		texture.get_rid() if texture else RID())
