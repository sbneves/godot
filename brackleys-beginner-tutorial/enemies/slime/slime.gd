extends Enemy
## Walks back and forth, turning at walls. Health, hits and death come from
## Enemy; touching the knight hurts him through the HitBox child.

@export var speed := 60.0

var direction := 1

@onready var ray_cast_right: RayCast2D = $RayCastRight
@onready var ray_cast_left: RayCast2D = $RayCastLeft
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hit_sound: AudioStreamPlayer2D = $HitSound
@onready var death_sound: AudioStreamPlayer2D = $DeathSound


func _move(delta: float) -> void:
	var old_direction := direction
	if ray_cast_right.is_colliding():
		direction = -1
	if ray_cast_left.is_colliding():
		direction = 1
	animated_sprite.flip_h = direction < 0
	if direction != old_direction:
		Debug.event(debug_category, "%s turned %s at x=%.0f" % [
			name, "left" if direction < 0 else "right", position.x])
	position.x += direction * speed * delta


func _on_hit() -> void:
	animated_sprite.play("hit")
	hit_sound.play()


func _on_hit_recovered() -> void:
	animated_sprite.play("default")


func _on_death() -> void:
	animated_sprite.play("hit")
	death_sound.play()
	# Squash into the ground and fade out, then leave the level.
	var tween := create_tween()
	tween.tween_property(animated_sprite, "scale", Vector2(1.4, 0.2), 0.4).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(animated_sprite, "position:y", -2.0, 0.4).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(animated_sprite, "modulate:a", 0.0, 0.4)
	tween.tween_interval(0.1)
	tween.tween_callback(queue_free)
