extends Enemy
## Walks back and forth, turning at walls and at ledges. Health, hits and death come from
## Enemy; touching the knight hurts him through the HitBox child.

const SlimeSplat := preload("res://enemies/slime/slime_splat.gd")
const BODY_MIDDLE := 6.0  # height of the middle of the body
## Death: spin while thrown (radians/s), then the squash before the pop.
const SPIN_SPEED := 15.0
const POP_SQUASH := Vector2(1.7, 0.35)
const POP_TIME := 0.09
const DEATH_HIT_PITCH := 1.0  # deeper than a normal hit

@export var speed := 60.0

var direction := 1

@onready var ray_cast_right: RayCast2D = $RayCastRight
@onready var ray_cast_left: RayCast2D = $RayCastLeft
@onready var ray_cast_ground_right: RayCast2D = $RayCastGroundRight
@onready var ray_cast_ground_left: RayCast2D = $RayCastGroundLeft
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hit_sound: AudioStreamPlayer2D = $HitSound
@onready var death_sound: AudioStreamPlayer2D = $DeathSound


func _move(delta: float) -> void:
	var old_direction := direction
	if ray_cast_right.is_colliding():
		direction = -1
	if ray_cast_left.is_colliding():
		direction = 1
	# Ledge: ground on one side only (both rays miss before the first physics
	# frame, and that must not turn it).
	var ground_right := ray_cast_ground_right.is_colliding()
	var ground_left := ray_cast_ground_left.is_colliding()
	if ground_left and not ground_right:
		direction = -1
	elif ground_right and not ground_left:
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


## Thrown by the killing blow it tumbles in the air, and pops when it lands.
func _on_death() -> void:
	animated_sprite.play("hit")
	hit_sound.pitch_scale = DEATH_HIT_PITCH
	hit_sound.play()
	# Spin around the middle of the body, not of the (taller) frame.
	animated_sprite.offset.y = animated_sprite.position.y + BODY_MIDDLE
	animated_sprite.position.y = -BODY_MIDDLE
	if not _knocked:
		_pop()


func _process(delta: float) -> void:
	if is_dead and _knocked:
		var side := -1.0 if _knock_velocity.x < 0.0 else 1.0
		animated_sprite.rotation += side * SPIN_SPEED * delta


func _on_landed() -> void:
	if is_dead:
		_pop()


## Flattens against the ground and bursts into drops of slime.
func _pop() -> void:
	animated_sprite.rotation = 0.0
	animated_sprite.stop()  # on the first, green frame
	var tween := create_tween()
	tween.tween_method(_flatten, Vector2.ONE, POP_SQUASH, POP_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_splat)


func _flatten(shape: Vector2) -> void:
	animated_sprite.scale = shape
	animated_sprite.position.y = -BODY_MIDDLE * shape.y  # feet on the ground


func _splat() -> void:
	Debug.event(debug_category, "%s popped at x=%.0f" % [name, position.x])
	var splat := SlimeSplat.new()
	splat.position = position
	get_parent().add_child(splat)
	# The sound outlives the slime.
	death_sound.reparent(splat)
	death_sound.pitch_scale = randf_range(1.15, 1.35)
	death_sound.play()
	queue_free()
