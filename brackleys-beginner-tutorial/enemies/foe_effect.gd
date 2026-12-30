class_name FoeEffect
extends Node2D
## Plays one of the small effects of the enemies once and frees itself. Only a visual.
## The sheets are made by tools/spell_fx/render.mjs (FOE_FX), which has the same cells, origins
## and FPS, and one row per variation: one at random, or the `row` of its kind.
## With `real_time` in its kind, it plays at the same speed in slow motion (player/parry.gd).

const FPS := 30.0
const BONE_SHATTER := {sheet = preload("res://assets/sprites/bone_shatter.png"), cell = Vector2(32, 32), origin = Vector2(16, 16)}
const MAW_BITE := {sheet = preload("res://assets/sprites/maw_bite.png"), cell = Vector2(24, 24), origin = Vector2(2, 12)}
const WRAITH_FADE := {sheet = preload("res://assets/sprites/wraith_fade.png"), cell = Vector2(48, 48), origin = Vector2(24, 28)}

var _kind: Dictionary
var _age := 0.0
var _started := false
var _variation := 0


## `at` in the coordinates of `parent`.
static func play(kind: Dictionary, parent: Node, at: Vector2, mirrored := false) -> FoeEffect:
	var effect := FoeEffect.new()
	effect._kind = kind
	effect._variation = kind.get("row", randi() % int(kind.sheet.get_height() / kind.cell.y))
	effect.position = at
	effect.scale.x = -1.0 if mirrored else 1.0
	effect.z_index = 1
	parent.add_child(effect)
	return effect


func _process(delta: float) -> void:
	if _kind.get("real_time"):
		# In the frame after the speed changes, `delta` is still at the old one: divided by the new one
		# it would skip the best of the effect.
		_age += minf(delta / Engine.time_scale, 1.0 / FPS) if _started else 0.0
	else:
		_age += delta
	_started = true
	if int(_age * FPS) >= _kind.sheet.get_width() / _kind.cell.x:
		queue_free()
	queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(_kind.sheet, Rect2(-_kind.origin, _kind.cell),
		Rect2(Vector2(int(_age * FPS), _variation) * _kind.cell, _kind.cell))
