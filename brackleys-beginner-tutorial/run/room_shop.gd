class_name RoomShop
extends Node2D
## The shop of a room, before the doors: a bag that floats, pale until the room is clear. Touching it opens the shop
## (run_panel.gd). The other prizes of the rooms are in a chest (objects/chest.gd). Provisional drawing.

signal opened

const REACH := Vector2(12.0, 26.0)
const LOCKED_ALPHA := 0.35
const SOUND := preload("res://assets/sounds/power_up.wav")

var is_locked := true
var is_open := false
var _age := 0.0


func _ready() -> void:
	z_index = 2
	modulate.a = LOCKED_ALPHA


func unlock() -> void:
	is_locked = false
	modulate.a = 1.0


func _physics_process(_delta: float) -> void:
	if is_locked or is_open:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.can_act():
		return
	var offset := (player.global_position - global_position).abs()
	if offset.x <= REACH.x and offset.y <= REACH.y:
		_open()


func _open() -> void:
	is_open = true
	hide()
	Debug.event("run", "shop")
	var sound := AudioStreamPlayer.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.volume_db = -6.0
	add_child(sound)
	sound.play()
	var panel: RunPanel = get_tree().get_first_node_in_group("run_panel")
	panel.open_shop()
	await panel.closed
	opened.emit()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(0.0, -14.0 + 2.0 * sin(_age * 3.0))
	draw_circle(middle, 11.0, Color(1.0, 0.95, 0.8, 0.12))
	draw_icon(self, "shop", middle)


## What a door leads to: one of Run.PRIZES. 16 px wide or so.
static func draw_icon(on: CanvasItem, what: String, at: Vector2) -> void:
	match what:
		"coins":
			Collectible.draw_icon(on, 0, at)
		"heart":
			Collectible.draw_icon(on, 1, at)
		"upgrade":
			Collectible.draw_icon(on, 2, at)
		"shop":  # a bag
			var leather := Color(0.72, 0.5, 0.28)
			on.draw_rect(Rect2(at + Vector2(-5, -2), Vector2(10, 8)), leather)
			on.draw_rect(Rect2(at + Vector2(-3, -4), Vector2(6, 2)), leather.lightened(0.35))
			on.draw_rect(Rect2(at + Vector2(-4, -6), Vector2(8, 2)), leather)
			on.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(2, 4)), Color(1.0, 0.85, 0.3))
		_:  # the final challenge: a crown
			var gold := Color(1.0, 0.85, 0.35)
			on.draw_rect(Rect2(at + Vector2(-6, 1), Vector2(12, 4)), gold)
			for x: float in [-6, -1, 4]:
				on.draw_rect(Rect2(at + Vector2(x, -4), Vector2(2, 5)), gold)
