class_name Rune
extends StillCollectible
## A rune: opens the choice of an upgrade (run/run_panel.gd), so it is only of use in a run. The writing on it is one
## of three at random and means nothing yet: the idea is for each kind of upgrade to have its own, with its colour.

const SHEET := preload("res://assets/sprites/rune.png")
const TAKE := {sheet = preload("res://assets/sprites/rune_take.png"), cell = Vector2(40, 48), origin = Vector2(20, 28)}
const WRITINGS := 3
## For the rings to be seen before the screen covers him.
const PANEL_WAIT := 0.25


func _init() -> void:
	look = {sheet = SHEET, cell = Vector2(32, 36), origin = Vector2(16, 20), row = randi() % WRITINGS, light = Color(1.0, 0.72, 0.28, 0.3), reach = 34.0}
	hold_row = 1
	rest.y = -11.0


func _can_take(_player: Player) -> bool:
	return Run.active


func _take(player: Player) -> void:
	hide()
	play_take(TAKE, player, Vector2(0.0, -11.0))
	await get_tree().create_timer(PANEL_WAIT, false).timeout
	var panel: RunPanel = get_tree().get_first_node_in_group("run_panel")
	if _hero() and panel:
		panel.open_upgrades()
	queue_free()
