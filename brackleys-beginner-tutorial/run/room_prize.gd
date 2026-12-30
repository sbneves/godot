class_name RoomPrize
extends Node2D
## What the room gives (Run.PRIZES), floating before the doors; also the treasure of an optional way, somewhere in
## the room. Pale until the room is clear; then touching it gives coins or health, or opens the choice of an upgrade or the shop (run_panel.gd). Provisional drawing.

signal taken

const REACH := Vector2(12.0, 26.0)
const LOCKED_ALPHA := 0.35
const SOUND := preload("res://assets/sounds/power_up.wav")

var kind := "upgrade"
## Coins besides the prize.
var is_risky := false
var is_locked := true
var _taken := false
var _age := 0.0


func _ready() -> void:
	z_index = 2
	modulate.a = LOCKED_ALPHA


func unlock() -> void:
	is_locked = false
	modulate.a = 1.0


func _physics_process(_delta: float) -> void:
	if is_locked or _taken:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.can_act():
		return
	var offset := (player.global_position - global_position).abs()
	if offset.x <= REACH.x and offset.y <= REACH.y:
		_take(player)


func _take(player: Player) -> void:
	_taken = true
	hide()
	Debug.event("run", "prize %s" % kind)
	var sound := AudioStreamPlayer.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.volume_db = -6.0
	add_child(sound)
	sound.play()
	if is_risky:
		Run.earn(Run.RISKY_COINS)
	match kind:
		"coins":
			Run.earn(Run.COINS_PRIZE)
			get_tree().call_group("run_hud", "announce", "+%d moedas" % (Run.COINS_PRIZE + (Run.RISKY_COINS if is_risky else 0)))
		"heart":
			player.heal(Run.HEART_PRIZE)
			get_tree().call_group("run_hud", "announce", "+%d de vida" % Run.HEART_PRIZE)
		"upgrade", "shop":
			var panel: RunPanel = get_tree().get_first_node_in_group("run_panel")
			if kind == "upgrade":
				panel.open_upgrades()
			else:
				panel.open_shop()
			await panel.closed
	taken.emit()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(0.0, -14.0 + 2.0 * sin(_age * 3.0))
	draw_circle(middle, 11.0, Color(1.0, 0.95, 0.8, 0.12))
	draw_icon(self, kind, middle)


## Also on the doors and in the panel. 16 px wide or so.
static func draw_icon(on: CanvasItem, what: String, at: Vector2) -> void:
	match what:
		"coins":
			on.draw_texture_rect_region(preload("res://assets/sprites/coin.png"), Rect2(at - Vector2(8, 8), Vector2(16, 16)), Rect2(0, 0, 16, 16))
		"heart":
			on.draw_texture_rect_region(preload("res://assets/ui/heart.png"), Rect2(at - Vector2(6.5, 6), Vector2(13, 12)), Rect2(0, 0, 13, 12))
		"shop":  # a bag
			var leather := Color(0.72, 0.5, 0.28)
			on.draw_rect(Rect2(at + Vector2(-5, -2), Vector2(10, 8)), leather)
			on.draw_rect(Rect2(at + Vector2(-3, -4), Vector2(6, 2)), leather.lightened(0.35))
			on.draw_rect(Rect2(at + Vector2(-4, -6), Vector2(8, 2)), leather)
			on.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(2, 4)), Color(1.0, 0.85, 0.3))
		"upgrade":  # an arrow up
			var gold := Color(1.0, 0.85, 0.35)
			for row in 5:
				on.draw_rect(Rect2(at + Vector2(-1 - row, -6 + row), Vector2(2 + 2 * row, 1)), gold)
			on.draw_rect(Rect2(at + Vector2(-2, -1), Vector2(4, 7)), gold)
		_:  # the final challenge: a crown
			var gold := Color(1.0, 0.85, 0.35)
			on.draw_rect(Rect2(at + Vector2(-6, 1), Vector2(12, 4)), gold)
			for x: float in [-6, -1, 4]:
				on.draw_rect(Rect2(at + Vector2(x, -4), Vector2(2, 5)), gold)
