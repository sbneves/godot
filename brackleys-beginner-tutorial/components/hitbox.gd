class_name HitBox
extends Area2D
## Hurts bodies that touch it by calling their `take_damage(amount, source,
## is_fall)` (today only the knight has one). Reusable by any hazard: enemies,
## spikes, the killzone at the bottom of a level...
## Put it in a scene as an Area2D with this script and a CollisionShape2D, and
## set collision_mask to the layer of what it should hurt (2 = player).

## Damage per touch. Of an enemy, its `attack_damage` counts instead.
@export var damage := 20
## Falling out of the level: kills even while the knight is invulnerable, and
## his death has no hop.
@export var is_fall := false
## Keep hurting a body that stays inside (body_entered fires only once per
## touch): when the knight's invulnerability ends inside an enemy, he gets hurt
## again.
@export var repeat_while_touching := true
## Who is blamed for the hit (knockback pushes away from it): the parent (an
## enemy with a HitBox child) or, when off, the HitBox itself (a killzone).
@export var parent_is_source := true
## Category of the Debug event on touch, e.g. "slime" or "killzone".
@export var debug_category := "hitbox"

var source: Node2D


func _ready() -> void:
	source = get_parent() as Node2D if parent_is_source else self
	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	# An enemy that died turns `monitoring` off; asking for overlaps then is an
	# engine error.
	if not repeat_while_touching or not monitoring:
		return
	for body in get_overlapping_bodies():
		_hurt(body)


func _on_body_entered(body: Node2D) -> void:
	Debug.event(debug_category, "%s touched %s at %s" % [
		source.name, body.name, body.position.round()])
	_hurt(body)


func _hurt(body: Node2D) -> void:
	if source.has_method("can_hurt") and not source.can_hurt():
		return
	if body.has_method("take_damage"):
		body.take_damage(damage, source, is_fall)
