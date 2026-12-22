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

@export var stats: PlayerStats = preload("res://player/knight.tres")

var health: int
var player_state := PlayerState.NORMAL
var _was_on_floor := true
var _stun_left := 0.0
var _invulnerable_left := 0.0
var _shake := 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_sound: AudioStreamPlayer = $HurtSound


func _ready() -> void:
	if stats.sprite_frames:
		animated_sprite.sprite_frames = stats.sprite_frames
	health = stats.max_health
	# A hit stop cut short by a scene change must not leave the game slowed.
	Engine.time_scale = 1.0
	Debug.event("player", "ready at %s hp %d" % [position, health])


func _process(delta: float) -> void:
	_update_blink()
	_update_shake(delta)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	if player_state == PlayerState.NORMAL:
		_handle_input()
		_play_movement_animation()
	else:
		# No control while hurt, dead or celebrating. Gravity still pulls and the knockback
		# (or the death hop) slows down sideways until he stops.
		velocity.x = move_toward(velocity.x, 0, stats.knockback_drag * delta)
		if player_state == PlayerState.WIN:
			_play_movement_animation()
	move_and_slide()
	if player_state == PlayerState.NORMAL and is_on_floor() != _was_on_floor:
		_was_on_floor = is_on_floor()
		Debug.event("player", "%s at %s" % ["landed" if _was_on_floor else "left floor", position.round()])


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
	_stun_left = stats.stun_time
	_invulnerable_left = stats.invulnerable_time
	Debug.event("player", "invulnerable for %.1f s" % stats.invulnerable_time)
	_knock_back(source)
	_shake = SHAKE_HIT
	_hit_stop(HIT_STOP)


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

func _set_health(value: int) -> void:
	health = value
	health_changed.emit(health, stats.max_health)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta


func _handle_input() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = stats.jump_velocity
		Debug.event("player", "jump at %s" % position.round())

	# -1..1; the touch stick gives values in between.
	var direction := Input.get_axis("move_left", "move_right")
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	if direction:
		velocity.x = direction * stats.speed
	else:
		velocity.x = move_toward(velocity.x, 0, stats.speed)


func _play_movement_animation() -> void:
	if not is_on_floor():
		play(ANIM_JUMP)
	elif velocity.x == 0:
		play(ANIM_IDLE)
	else:
		play(ANIM_RUN)


func _update_timers(delta: float) -> void:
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
