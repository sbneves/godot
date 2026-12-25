extends Node2D
## A puff of the dust that he scrapes off a wall while he slides down it (player.gd). Only
## a visual: it stays where it was left and frees itself. Its origin is on the wall.
## The sheet is made by tools/spell_fx/render.mjs, which has the same cell, origin and FPS.
## It has one row per puff, to pick from.

const SHEET := preload("res://assets/sprites/wall_dust.png")
const CELL := Vector2(16.0, 26.0)
const ORIGIN := Vector2(14.0, 20.0)
const FPS := 30.0

## The wall: 1 on the right, -1 on the left.
var side := 1.0
var _age := 0.0
var _row := 0


func _ready() -> void:
	_row = randi() % roundi(SHEET.get_height() / CELL.y)
	if Level.current_light:
		material = ShaderMaterial.new()
		material.shader = Enemy.FLASH_SHADER
		Level.current_light.apply(material)
		Lamp.light(self, material)


func _process(delta: float) -> void:
	_age += delta
	if _age * FPS >= SHEET.get_width() / CELL.x:
		queue_free()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(side, 1.0))
	draw_texture_rect_region(SHEET, Rect2(-ORIGIN, CELL), Rect2(Vector2(int(_age * FPS), _row) * CELL, CELL))
