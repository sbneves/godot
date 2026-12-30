class_name SpellBlast
extends Node2D
## The burst where a spell hits (spell.gd applies the effect). Only a visual: it
## plays the frames of `sheet` once and frees itself. Its edge is at `radius`, the
## area that is affected, and nothing is drawn outside.
## The sheets are made by tools/spell_fx/render.mjs, which has the same RADII,
## MARGIN and FPS. They have one row per radius, so that a pixel keeps about the
## same size with any charge; the nearest row is resized to fit exactly.

const RADII: Array[int] = [18, 23, 29, 36, 44, 52]
const MARGIN := 1
const FPS := 30.0

var sheet: Texture2D
var radius := 40.0
## Seconds before it is seen.
var wait := 0.0
var _age := 0.0


func _ready() -> void:
	_age = -wait


func _process(delta: float) -> void:
	_age += delta
	if frame() >= frame_count():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _age < 0.0 or frame() >= frame_count():
		return
	var row := nearest_row()
	var size := Vector2.ONE * _cell(RADII[row])
	var top := 0
	for i in row:
		top += _cell(RADII[i])
	var source := Rect2(Vector2(frame() * _cell(RADII[-1]), top), size)
	var drawn := size * radius / RADII[row]
	draw_texture_rect_region(sheet, Rect2(-drawn / 2.0, drawn), source)


func frame() -> int:
	return int(_age * FPS)


func frame_count() -> int:
	return sheet.get_width() / _cell(RADII[-1])


## The row whose size has to change the least to get to `radius`.
func nearest_row() -> int:
	var best := 0
	for i in RADII.size():
		if absf(log(radius / RADII[i])) < absf(log(radius / RADII[best])):
			best = i
	return best


static func _cell(of_radius: int) -> int:
	return 2 * (of_radius + MARGIN)
