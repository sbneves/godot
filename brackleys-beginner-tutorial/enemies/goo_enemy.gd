class_name GooEnemy
extends Enemy
## An enemy made of goo: how it is hurt and how it dies. The killing blow makes it tumble in
## the air dripping goo; when it lands it flattens and bursts (slime_splat.gd, slime_drops.gd).
## The scene needs an AnimatedSprite2D (animations "default" and "hit"), a HitSound and a DeathSound.

const SlimeSplat := preload("res://enemies/slime/slime_splat.gd")
const SlimeDrops := preload("res://enemies/slime/slime_drops.gd")
const BODY_MIDDLE := 8.0  # height of the middle of the body
## Death: spin while thrown (radians/s), then the squash before the pop.
const SPIN_SPEED := 15.0
const POP_SQUASH := Vector2(1.7, 0.35)
const POP_TIME := 0.09
const DEATH_HIT_PITCH := 1.0  # deeper than a normal hit
## Drops of slime: torn off by the killing blow, lost one by one in the air, thrown by the pop.
## Few and small, in proportion to its body.
const HIT_DROPS := 3
const TRAIL_PERIOD := 0.12
const POP_DROPS := 6

## Whose goo it is, one of Goo.SHEETS.
@export var goo := &"slime"

var _drops: SlimeDrops
var _trail_left := 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hit_sound: AudioStreamPlayer2D = $HitSound
@onready var death_sound: AudioStreamPlayer2D = $DeathSound


func _on_hit() -> void:
	animated_sprite.play("hit")
	hit_sound.play()


func _on_hit_unmoved() -> void:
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
	_drops = SlimeDrops.new()
	_drops.goo = goo
	get_parent().add_child(_drops)
	tree_exiting.connect(_drops.finish)
	# The way it is thrown.
	for i in HIT_DROPS:
		_drops.throw(_middle(), _knock_velocity.rotated(randf_range(-0.7, 0.7)) * randf_range(0.4, 0.9))
	if not _knocked:
		_pop()


func _process(delta: float) -> void:
	if _drops and _knocked:
		var side := -1.0 if _knock_velocity.x < 0.0 else 1.0
		animated_sprite.rotation += side * SPIN_SPEED * delta
		_trail_left -= delta
		if _trail_left <= 0.0:
			_trail_left = TRAIL_PERIOD
			_drops.throw(_middle(), _knock_velocity * 0.3 + Vector2(randf_range(-25.0, 25.0), 0.0))


func _on_landed() -> void:
	if is_dead:
		_pop()


func _middle() -> Vector2:
	return global_position + Vector2(0.0, -BODY_MIDDLE)


## Flattens against the ground and bursts, leaving its face to sink in a puddle.
func _pop() -> void:
	animated_sprite.rotation = 0.0
	animated_sprite.stop()  # on the first frame, not hurt
	var tween := create_tween()
	tween.tween_method(_flatten, Vector2.ONE, POP_SQUASH, POP_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_splat)


func _flatten(shape: Vector2) -> void:
	animated_sprite.scale = shape
	animated_sprite.position.y = -BODY_MIDDLE * shape.y  # feet on the ground


func _splat() -> void:
	Debug.event(debug_category, "%s popped at x=%.0f" % [name, position.x])
	var splat := SlimeSplat.new()
	splat.goo = goo
	splat.position = position
	splat.mirrored = animated_sprite.flip_h
	splat.ride = _ride
	get_parent().add_child(splat)
	for i in POP_DROPS:
		# A fan from side to side, mostly upwards.
		var angle := lerpf(-PI * 0.95, -PI * 0.05, (i + randf()) / POP_DROPS)
		_drops.throw(global_position + Vector2(0.0, -5.0),
			Vector2.from_angle(angle) * randf_range(70.0, 140.0))
	# The sound outlives the slime.
	death_sound.reparent(splat)
	death_sound.pitch_scale = randf_range(1.15, 1.35)
	death_sound.play()
	queue_free()
