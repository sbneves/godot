class_name WindSlam
extends Node2D
## The blow of an enemy thrown by the wind against a wall or another enemy (Enemy.arm_slam()),
## with its sound. Only a visual: it plays once and frees itself.
## The sheet is made by tools/spell_fx/render.mjs, which has the same cell and FPS. One row
## per kind: a wall, a wall after a charged wind, and two enemies.

const SHEET := preload("res://assets/sprites/wind_slam.png")
const SOUND := preload("res://assets/sounds/wind_slam.wav")
const CELL := Vector2(64.0, 64.0)
const FPS := 30.0
const PITCH := Vector2(1.15, 0.9)  # weak, strong

## Away from the wall, or zero between two enemies.
var normal := Vector2.ZERO
var strong := false
var _age := 0.0


func _ready() -> void:
	if normal:
		rotation = Vector2.UP.angle_to(normal)
	var sound := AudioStreamPlayer2D.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.pitch_scale = (PITCH.y if strong else PITCH.x) * randf_range(0.94, 1.06)
	sound.volume_db = 0.0 if strong else -3.0
	add_child(sound)
	sound.play()
	sound.finished.connect(queue_free)


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var frame := int(_age * FPS)
	if frame < SHEET.get_width() / CELL.x:
		draw_texture_rect_region(SHEET, Rect2(-CELL / 2.0, CELL), Rect2(Vector2(frame, row()) * CELL, CELL))


func row() -> int:
	return 2 if normal == Vector2.ZERO else int(strong)
