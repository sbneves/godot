class_name Player
extends CharacterBody2D
## The knight: movement, jumping, getting hurt and dying.
## - Numbers that define the character (speed, jump, health, knockback, look)
##   live in `stats` (a PlayerStats resource, player/knight.tres), so a new
##   character or upgrade is a new .tres, not a code change.
## - Input comes from the actions move_left/move_right/jump, so keyboard and
##   touch controls work the same.
## - The player doesn't know about levels or menus: on death it emits `died`
##   and, when the death animation is over, `death_finished`; game.gd decides
##   what happens next (stop the music, restart the level...).
## - Extra abilities are child nodes that ask `can_act()` (see spell_caster.gd).

signal health_changed(health: int, max_health: int)
signal died
signal death_finished

enum PlayerState {
	NORMAL,
	DEATH,
	DAMAGE,
	WIN,
}

## Animation names in the SpriteFrames.
const ANIM_IDLE := &"idle"
const ANIM_RUN := &"run"
const ANIM_JUMP := &"jump"
const ANIM_DAMAGE := &"damage"
const ANIM_DEATH := &"death"

## Game feel, the same for every character.
const BLINK_PERIOD := 0.12  # one on/off cycle while invulnerable
const BLINK_ALPHA := 0.25
const HIT_STOP := 0.08  # brief freeze that sells the impact (real seconds)
## Death: longer freeze, a small hop (not when falling into a pit), then
## death_finished after DEATH_TIME (game.gd fades out and restarts).
const DEATH_HIT_STOP := 0.25
const DEATH_HOP := -200.0
const DEATH_TIME := 1.6
const SHAKE_HIT := 2.0  # camera shake strength in world pixels
const SHAKE_DEATH := 3.5
const SHAKE_DECAY := 12.0
## Squash and stretch of the sprite on jumping and landing (the collision shape
## never changes). A landing slower than SQUASH_MIN_SPEED doesn't squash.
const STRETCH_JUMP := Vector2(0.85, 1.15)
const SQUASH_LAND := Vector2(1.15, 0.85)
const SQUASH_MIN_SPEED := 150.0
const SQUASH_RECOVERY := 1.5  # scale units per second
## Thrown sideways faster than this (see push()), for PUSH_TIME he keeps only
## PUSH_CONTROL of his running acceleration: otherwise he would stop at once.
const PUSH_MIN_SPEED := 60.0
const PUSH_TIME := 0.3
const PUSH_CONTROL := 0.15
## A sideways push also lifts him a little, off the ground's friction.
const PUSH_LIFT := -130.0
const WIND_GUST := preload("res://player/wind_gust.tscn")

@export var stats: PlayerStats = preload("res://player/knight.tres")

## The untouched `stats`; `stats` becomes a copy with the Developer menu's
## changes (Settings.tuning) on top.
var base_stats: PlayerStats
var health: int
var player_state := PlayerState.NORMAL
var _was_on_floor := true
var _stun_left := 0.0
var _invulnerable_left := 0.0
var _shake := 0.0
var _push_left := 0.0
var _coyote_left := 0.0
var _jump_buffer_left := 0.0
## Rising or falling from a jump (not a ledge or a knockback).
var _jumping := false
var _jump_time := 0.0
var _jump_released := false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_sound: AudioStreamPlayer = $HurtSound
## Distance from the sprite's center to the knight's feet, which stay put
## while the sprite is squashed.
@onready var _sprite_y := animated_sprite.position.y


func _ready() -> void:
	add_to_group("player")
	base_stats = stats
	Settings.tuning_changed.connect(_apply_tuning)
	_apply_tuning()
	if stats.sprite_frames:
		animated_sprite.sprite_frames = stats.sprite_frames
	health = stats.max_health
	# A hit stop cut short by a scene change must not leave the game slowed.
	Engine.time_scale = 1.0
	Debug.event("player", "ready at %s hp %d" % [position, health])


func _process(delta: float) -> void:
	_update_blink()
	_update_shake(delta)
	_update_squash(delta)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	if player_state == PlayerState.NORMAL:
		_handle_jump(delta)
		_handle_run(delta)
		_play_movement_animation()
	else:
		# No control while hurt, dead or celebrating. Gravity still pulls and the knockback
		# (or the death hop) slows down sideways until he stops.
		velocity.x = move_toward(velocity.x, 0, stats.knockback_drag * delta)
		if player_state == PlayerState.WIN:
			_play_movement_animation()
	if player_state == PlayerState.NORMAL and velocity.y < 0.0:
		_correct_corner(delta)
	var fall_speed := velocity.y
	move_and_slide()
	if player_state == PlayerState.NORMAL and is_on_floor() != _was_on_floor:
		_was_on_floor = is_on_floor()
		Debug.event("player", "%s at %s" % ["landed" if _was_on_floor else "left floor", position.round()])
		if _was_on_floor and fall_speed > SQUASH_MIN_SPEED:
			_squash(SQUASH_LAND)


## True when the knight can move and use abilities (not hurt or dead).
func can_act() -> bool:
	return player_state == PlayerState.NORMAL


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func set_state(new_state: PlayerState) -> void:
	if new_state == player_state:
		return
	Debug.event("player", "state %s -> %s hp %d" % [
		PlayerState.keys()[player_state], PlayerState.keys()[new_state], health])
	player_state = new_state


func play(anim: StringName) -> void:
	if animated_sprite.animation != anim:
		Debug.event("player", "anim %s -> %s" % [animated_sprite.animation, anim])
	animated_sprite.play(anim)


## Called by anything that hurts (HitBox). `is_fall`: damage from falling out
## of the level (the killzone). It ignores the invulnerability after a hit,
## and the death that follows has no hop.
func take_damage(dmg: int, source: Node = null, is_fall := false) -> void:
	# A dead knight stays dead: no damage animation over the death one. And
	# nothing can hurt him once the level is complete.
	if player_state == PlayerState.DEATH or player_state == PlayerState.WIN:
		return
	if is_invulnerable() and not is_fall:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event("player", "took %d damage from %s hp %d -> %d" % [
		dmg, source.name if source else "?", health, new_health])
	_set_health(new_health)
	if health <= 0:
		die(is_fall)
		return

	set_state(PlayerState.DAMAGE)
	play(ANIM_DAMAGE)
	hurt_sound.play()
	_reset_jump()
	_push_left = 0.0
	_stun_left = stats.stun_time
	_invulnerable_left = stats.invulnerable_time
	Debug.event("player", "invulnerable for %.1f s" % stats.invulnerable_time)
	_knock_back(source)
	_shake = SHAKE_HIT
	_hit_stop(HIT_STOP)


## Throws him at `push_velocity` without hurting him or taking the control away
## (his own wind magic, wind_spell.gd).
func push(push_velocity: Vector2) -> void:
	if not can_act():
		return
	# Thrown up, he keeps his run, so it works as a long jump.
	velocity.y = push_velocity.y
	if absf(push_velocity.x) > PUSH_MIN_SPEED:
		# Along with his run, the faster of the two; against it, only the push.
		if push_velocity.x * velocity.x < 0.0 or absf(push_velocity.x) > absf(velocity.x):
			velocity.x = push_velocity.x
		_push_left = PUSH_TIME
		if push_velocity.y < push_velocity.length() * 0.5:  # not when pushed down
			velocity.y = minf(velocity.y, PUSH_LIFT)
	# Not a jump: letting go of the button must not cut it.
	_reset_jump()
	Debug.event("player", "pushed %s" % velocity.round())


## Where his spells come from.
func cast_origin() -> Vector2:
	return $FireCaster.global_position


## For pickups (not used yet): restores health up to the maximum.
func heal(amount: int) -> void:
	if player_state == PlayerState.DEATH:
		return
	_set_health(mini(health + amount, stats.max_health))


func die(is_fall := false) -> void:
	if player_state == PlayerState.DEATH:
		return
	set_state(PlayerState.DEATH)
	_stun_left = 0.0
	_invulnerable_left = 0.0
	hurt_sound.play()
	play(ANIM_DEATH)
	velocity.x = 0
	if not is_fall:
		velocity.y = DEATH_HOP
	_shake = SHAKE_DEATH
	_hit_stop(DEATH_HIT_STOP)
	died.emit()
	get_tree().create_timer(DEATH_TIME, false).timeout.connect(_on_death_timer_timeout)


## The level is complete: no more control or damage; he slides to a stop.
func win() -> void:
	if player_state == PlayerState.DEATH:
		return
	set_state(PlayerState.WIN)
	_stun_left = 0.0
	_invulnerable_left = 0.0


# --- internals ---------------------------------------------------------------

func _apply_tuning() -> void:
	stats = base_stats.duplicate()
	for property: String in Settings.tuning:
		if property in stats:
			stats.set(property, Settings.tuning[property])


func _set_health(value: int) -> void:
	health = value
	health_changed.emit(health, stats.max_health)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	if player_state != PlayerState.NORMAL:
		velocity += get_gravity() * delta
		return
	var floating := _jumping and not _jump_released
	velocity += get_gravity() * stats.gravity_multiplier(velocity.y, floating) * delta
	velocity.y = minf(velocity.y, stats.max_fall_speed)


func _handle_jump(delta: float) -> void:
	# (velocity.y < 0: pushed up this very frame, already leaving the floor.)
	if is_on_floor() and velocity.y >= 0.0:
		_coyote_left = stats.coyote_time
		_jumping = false
	else:
		_coyote_left = maxf(_coyote_left - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_left = stats.jump_buffer_time
	else:
		_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)

	if _jump_buffer_left > 0.0 and _coyote_left > 0.0:
		_jump()
	elif _jumping:
		_jump_time += delta
		if not Input.is_action_pressed("jump") and not _jump_released \
				and _jump_time >= stats.min_jump_time:
			_jump_released = true
			if velocity.y < 0.0:
				velocity.y *= stats.jump_cut
				Debug.event("player", "jump cut")


func _jump() -> void:
	var kind := ""
	if not is_on_floor():
		kind = " (coyote)"
	elif not Input.is_action_just_pressed("jump"):
		kind = " (buffered)"
	_reset_jump()
	_jumping = true
	velocity.y = stats.jump_velocity
	_squash(STRETCH_JUMP)
	_spawn_wind_gust()
	Debug.event("player", "jump at %s%s" % [position.round(), kind])


## A puff of wind under his feet, left behind in the level.
func _spawn_wind_gust() -> void:
	var gust := WIND_GUST.instantiate()
	gust.position = position
	get_parent().add_child(gust)


func _reset_jump() -> void:
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_jumping = false
	_jump_time = 0.0
	_jump_released = false


func _handle_run(delta: float) -> void:
	# -1..1; the touch stick gives values in between.
	var direction := Input.get_axis("move_left", "move_right")
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	var rate: float
	if direction == 0.0:
		rate = stats.ground_friction if is_on_floor() else stats.air_friction
	elif direction * velocity.x < 0.0:
		rate = stats.turn_acceleration
	else:
		rate = stats.ground_acceleration if is_on_floor() else stats.air_acceleration
	if _push_left > 0.0:
		rate *= PUSH_CONTROL
	velocity.x = move_toward(velocity.x, direction * stats.speed, rate * delta)


## Rising into the corner of a ceiling: shift sideways just enough to pass
## instead of losing the jump.
func _correct_corner(delta: float) -> void:
	var up := Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, up):
		return
	for distance in range(1, stats.corner_correction + 1):
		for side: float in [1.0, -1.0]:
			var shift := Vector2(distance * side, 0.0)
			# Never against the way he is moving.
			if shift.x * velocity.x < 0.0 or test_move(global_transform, shift):
				continue
			if not test_move(global_transform.translated(shift), up):
				global_position += shift
				Debug.event("player", "corner corrected by %d" % shift.x)
				return


func _play_movement_animation() -> void:
	if not is_on_floor():
		play(ANIM_JUMP)
	elif velocity.x == 0:
		play(ANIM_IDLE)
	else:
		play(ANIM_RUN)


func _update_timers(delta: float) -> void:
	_push_left = maxf(_push_left - delta, 0.0)
	if _stun_left > 0.0:
		_stun_left -= delta
		if _stun_left <= 0.0 and player_state == PlayerState.DAMAGE:
			set_state(PlayerState.NORMAL)
	if _invulnerable_left > 0.0:
		_invulnerable_left -= delta
		if _invulnerable_left <= 0.0:
			Debug.event("player", "invulnerability over")


func _update_blink() -> void:
	var alpha := 1.0
	if is_invulnerable() and player_state != PlayerState.DEATH:
		if fmod(_invulnerable_left, BLINK_PERIOD) < BLINK_PERIOD / 2.0:
			alpha = BLINK_ALPHA
	animated_sprite.modulate = Color(stats.tint, alpha)


func _update_shake(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, SHAKE_DECAY * delta)
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		camera.offset = Vector2.ZERO


func _squash(shape: Vector2) -> void:
	animated_sprite.scale = Vector2.ONE.lerp(shape, stats.squash)


func _update_squash(delta: float) -> void:
	animated_sprite.scale = animated_sprite.scale.move_toward(Vector2.ONE, SQUASH_RECOVERY * delta)
	animated_sprite.position.y = _sprite_y * animated_sprite.scale.y


## Pushes the knight up and away from `source`, and turns him to face it.
func _knock_back(source: Node) -> void:
	var away := 0.0
	if source is Node2D:
		away = signf(global_position.x - source.global_position.x)
	if away == 0.0:
		# Hit from exactly above/below or unknown source: back off from where
		# he is facing.
		away = 1.0 if animated_sprite.flip_h else -1.0
	animated_sprite.flip_h = away > 0.0
	velocity = Vector2(stats.knockback.x * away, stats.knockback.y)
	Debug.event("player", "knocked back %s" % velocity)


## Freezes the action for a moment (real time, so slow motion doesn't stretch it).
func _hit_stop(duration: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _on_death_timer_timeout() -> void:
	Debug.event("player", "death timer done, reloading level")
	death_finished.emit()
