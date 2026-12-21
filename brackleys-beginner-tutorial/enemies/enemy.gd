class_name Enemy
extends Node2D
## Base for every enemy: health, getting hit by the knight's magic, dying.
## A new enemy extends this script (see enemies/slime/slime.gd) and only writes
## what is different: how it moves and how it reacts (override `_on_hit()` and
## `_on_death()`). Hurting the knight is done by a HitBox child.
##
## Contract used by the rest of the game:
## - spell.gd calls `take_hit(damage, source)` on the parent of the area it
##   touches, so the HitBox must be a direct child of the enemy.
## - Enemies sit in the "enemies" group (handy for counting or for a future
##   "kill them all" goal).

signal died(enemy: Enemy)

@export var max_health := 3
## How long the enemy stops after a hit (the "hurt" reaction).
@export var hit_time := 0.35
## Debug event category; the scene name in lowercase by default ("slime").
@export var debug_category := ""

var health: int
var is_dead := false
var _hit_left := 0.0


func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	if debug_category.is_empty():
		debug_category = scene_file_path.get_file().get_basename()
		if debug_category.is_empty():
			debug_category = "enemy"


func _process(delta: float) -> void:
	if is_dead:
		return
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0:
			_on_hit_recovered()
		return
	_move(delta)


func is_stunned() -> bool:
	return _hit_left > 0.0


func take_hit(dmg: int, source: Node = null) -> void:
	if is_dead:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event(debug_category, "%s took %d damage from %s hp %d -> %d" % [
		name, dmg, source.name if source else "?", health, new_health])
	health = new_health
	if health <= 0:
		die()
		return
	_hit_left = hit_time
	_on_hit()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	Debug.event(debug_category, "%s died at x=%.0f" % [name, position.x])
	# Harmless from now on.
	for child in get_children():
		if child is HitBox:
			child.set_deferred("monitoring", false)
	died.emit(self)
	_on_death()


# --- for subclasses ----------------------------------------------------------

## Movement while alive and not stunned. Called from _process.
func _move(_delta: float) -> void:
	pass


## Reaction to a non-lethal hit (animation, sound).
func _on_hit() -> void:
	pass


## The stun after a hit is over.
func _on_hit_recovered() -> void:
	pass


## Death effect. Must free the enemy at the end (default: right away).
func _on_death() -> void:
	queue_free()
