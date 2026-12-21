extends Node2D
## Lets the knight cast magic bolts (scenes/spell.tscn). Lives as a child of
## the Player, so player.gd needs no changes.
## - Touch: the aim stick on the right (actions aim_*) shoots while held, in
##   the direction it points; a quick tap on it shoots straight ahead.
## - Keyboard: the `attack` action shoots straight ahead.
## No casting while hurt or dead.

const SPELL := preload("res://scenes/spell.tscn")
const COOLDOWN := 0.35
## How far the aim stick must be pushed (0..1) before it shoots.
const AIM_THRESHOLD := 0.5

var _cooldown := 0.0
var _aiming := false

@onready var player: CharacterBody2D = get_parent()
@onready var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	var aiming := aim.length() >= AIM_THRESHOLD
	if aiming != _aiming:
		_aiming = aiming
		Debug.event("input", "aim %s" % ("started" if aiming else "released"))

	if player.player_state != player.PlayerState.NORMAL:
		return
	if aiming:
		cast(aim.normalized())
	elif Input.is_action_just_pressed("attack"):
		cast(_facing())


func cast(direction: Vector2) -> bool:
	if _cooldown > 0.0:
		return false
	_cooldown = COOLDOWN
	# Turn the knight toward the shot.
	if absf(direction.x) > 0.1:
		sprite.flip_h = direction.x < 0
	var spell := SPELL.instantiate()
	spell.direction = direction
	# Start from about the knight's hands, a little ahead of him.
	spell.global_position = global_position + direction * 8.0
	# In the level, not under the knight, so it doesn't follow him.
	player.get_parent().add_child(spell)
	Debug.event("spell", "cast dir (%.2f, %.2f) from %s" % [direction.x, direction.y, spell.global_position.round()])
	return true


func _facing() -> Vector2:
	return Vector2.LEFT if sprite.flip_h else Vector2.RIGHT
