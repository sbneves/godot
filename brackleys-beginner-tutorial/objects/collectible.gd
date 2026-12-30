class_name Collectible
extends Node2D
## What the hero collects: aether (aether.gd), soul embers (soul_ember.gd) and runes (rune.gd). This is what they
## share: the drawing, which floats, and its light on the scenery. All the drawings come from
## tools/spell_fx/collectibles.mjs (COLLECTIBLES in render.mjs has the same cells and origins).

const FPS := 15.0
const EFFECT_FPS := 30.0
const LIGHT := preload("res://assets/sprites/collect_light.png")
const ICONS := preload("res://assets/sprites/collect_icons.png")  # rows: aether, ember, rune
const ICON := Vector2(16.0, 16.0)
const BOB := 1.5

## Of its look: sheet, cell, origin and row; `light`: its colour, and `reach` of it in px.
var look := {}
## Where the drawing is from this node, which stands on the floor or floats by itself.
var offset := Vector2.ZERO
var _age := 0.0
var _light: Sprite2D


func _ready() -> void:
	z_index = 1
	_age = randf() * 10.0
	_light = Sprite2D.new()
	_light.texture = LIGHT
	_light.show_behind_parent = true
	_light.material = CanvasItemMaterial.new()
	_light.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.modulate = look.light
	_light.scale = Vector2.ONE * look.reach / (LIGHT.get_width() / 2.0)
	add_child(_light)


func _process(delta: float) -> void:
	_age += delta
	_light.position = _middle()
	queue_redraw()


func _draw() -> void:
	draw_cell(look.sheet, look.cell, look.origin, int(_age * FPS) % int(look.sheet.get_width() / look.cell.x), look.row)


## At the place of the drawing, whole pixels up and down.
func draw_cell(sheet: Texture2D, cell: Vector2, origin: Vector2, frame: int, row: int, extra := Vector2.ZERO) -> void:
	draw_texture_rect_region(sheet, Rect2(_middle() + extra - origin, cell), Rect2(Vector2(frame, row) * cell, cell))


func _middle() -> Vector2:
	return offset + Vector2(0.0, roundf(BOB * sin(_age * 2.5)))


## The alive hero, or null.
func _hero() -> Player:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player if player and player.player_state != Player.PlayerState.DEATH else null


## Played over the hero, `at` from his feet.
static func play_take(effect: Dictionary, on: Node2D, at: Vector2) -> void:
	FoeEffect.play(effect, on, at)


## 16 px wide, for the doors, the screen and the shop. row: 0 aether, 1 soul ember, 2 rune.
static func draw_icon(on: CanvasItem, row: int, at: Vector2, size := ICON.x) -> void:
	on.draw_texture_rect_region(ICONS, Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size), Rect2(Vector2(0, row) * ICON, ICON))
