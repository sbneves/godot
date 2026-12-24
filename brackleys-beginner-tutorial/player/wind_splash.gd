class_name WindSplash
extends Node2D
## The air that spreads over the ground or wall that the wind meets (WindSpell.spread()
## applies the effect). It plays the frames of `sheet` once and frees itself. Its
## origin is on the surface, and up is away from it. It covers the strip that is
## affected, cut where a wall stops it, and nothing outside.
## The sheet is made by tools/spell_fx/render.mjs, which has the same REACHES,
## HEIGHT and FPS, and front() is also in wind_splash.mjs. It has one row per reach; the nearest one is resized to fit.

const REACHES: Array[int] = [18, 26, 38, 52]
## Height of the strip, as a part of its reach.
const HEIGHT := 0.4
const FPS := 30.0
## Seconds until the air gets to the ends of the strip.
const FRONT_TIME := 0.34

var sheet: Texture2D
## To each side, and where it is stopped on the left and on the right.
var reach := 18.0
var left := 18.0
var right := 18.0
var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if frame() >= frame_count():
		queue_free()
	queue_redraw()


func _draw() -> void:
	if frame() >= frame_count() or left + right <= 0.0:
		return
	var row := nearest_row()
	var zoom := REACHES[row] / reach  # from here to the sheet
	var middle := frame() * cell(REACHES.size() - 1).x + REACHES[row]
	var top := 0
	for i in row:
		top += cell(i).y
	var area := Rect2(-left, -cell(row).y / zoom, left + right, cell(row).y / zoom)
	draw_texture_rect_region(sheet, area,
		Rect2(middle - left * zoom, top, (left + right) * zoom, cell(row).y))


## How far the air has got to each side, `age` seconds after it met the surface,
## as a part of the reach.
static func front(age: float) -> float:
	return 0.25 + 0.75 * (1.0 - pow(1.0 - clampf(age / FRONT_TIME, 0.0, 1.0), 3.0))


func frame() -> int:
	return int(_age * FPS)


func frame_count() -> int:
	return sheet.get_width() / cell(REACHES.size() - 1).x


## The row whose size has to change the least to get to `reach`.
func nearest_row() -> int:
	var best := 0
	for i in REACHES.size():
		if absf(log(reach / REACHES[i])) < absf(log(reach / REACHES[best])):
			best = i
	return best


## Size in the sheet of a frame of a row.
static func cell(row: int) -> Vector2i:
	return Vector2i(2 * REACHES[row], floori(REACHES[row] * HEIGHT))
