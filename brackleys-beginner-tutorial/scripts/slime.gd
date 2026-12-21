extends Node2D

const SPEED = 60
const MAX_HEALTH := 3
## How long the slime stops and flashes after a hit.
const HIT_TIME := 0.35

var direction = 1
var health := MAX_HEALTH
var _hit_left := 0.0
var _dead := false

@onready var ray_cast_right: RayCast2D = $RayCastRight
@onready var ray_cast_left: RayCast2D = $RayCastLeft
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_area: Area2D = $Area2D
@onready var hit_sound: AudioStreamPlayer2D = $HitSound
@onready var death_sound: AudioStreamPlayer2D = $DeathSound

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if _dead:
		return
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0:
			animated_sprite.play("default")
		return
	
	var old_direction = direction
	if ray_cast_right.is_colliding():
		direction = -1
		animated_sprite.flip_h = true
	if ray_cast_left.is_colliding():
		direction = 1
		animated_sprite.flip_h = false
	if direction != old_direction:
		Debug.event("slime", "%s turned %s at x=%.0f" % [name, "left" if direction < 0 else "right", position.x])
	
	position.x += direction * SPEED * delta


## Called by the knight's magic (spell.gd).
func take_hit(dmg: int, source: Node = null) -> void:
	if _dead:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event("slime", "%s took %d damage from %s hp %d -> %d" % [
		name, dmg, source.name if source else "?", health, new_health])
	health = new_health
	if health <= 0:
		die()
		return
	_hit_left = HIT_TIME
	animated_sprite.play("hit")
	hit_sound.play()


func die() -> void:
	if _dead:
		return
	_dead = true
	Debug.event("slime", "%s died at x=%.0f" % [name, position.x])
	# Harmless from now on.
	hurt_area.set_deferred("monitoring", false)
	animated_sprite.play("hit")
	death_sound.play()
	# Squash into the ground and fade out, then leave the level.
	var tween := create_tween()
	tween.tween_property(animated_sprite, "scale", Vector2(1.4, 0.2), 0.4).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(animated_sprite, "position:y", -2.0, 0.4).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(animated_sprite, "modulate:a", 0.0, 0.4)
	tween.tween_interval(0.1)
	tween.tween_callback(queue_free)
