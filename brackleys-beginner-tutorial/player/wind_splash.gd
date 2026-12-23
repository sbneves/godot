class_name WindSplash
extends Node2D
## The air that spreads over the ground or wall that throws the knight: only a
## visual, to show what pushed him. Its origin is on the surface, and up is away
## from it. The sheet is made by tools/spell_fx/render.mjs, with one row per size
## of HALF_WIDTHS (also there), from a quick cast to a full charge.

const HALF_WIDTHS: Array[int] = [14, 20, 26]
const FPS := 30.0

var sheet: Texture2D
var charge := 0.0
var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if frame() >= frame_count():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if frame() >= frame_count():
		return
	var row := roundi(charge * (HALF_WIDTHS.size() - 1))
	var size := cell(row)
	var source := Rect2(frame() * cell(HALF_WIDTHS.size() - 1).x, 0, size.x, size.y)
	for i in row:
		source.position.y += cell(i).y
	draw_texture_rect_region(sheet, Rect2(-size.x / 2.0, -size.y, size.x, size.y), source)


func frame() -> int:
	return int(_age * FPS)


func frame_count() -> int:
	return sheet.get_width() / cell(HALF_WIDTHS.size() - 1).x


## Size in the sheet of a frame of a row.
static func cell(row: int) -> Vector2i:
	return Vector2i(2 * HALF_WIDTHS[row], HALF_WIDTHS[row])
