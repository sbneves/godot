extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0
const MAX_HEALTH = 2

## Non-lethal hit: the knight is pushed away from what hit him and loses
## control for STUN_TIME (the "damage" animation, 4 frames at 10 fps). Then
## he blinks and can't be hurt for INVULNERABLE_TIME (counted from the hit),
## except by falling into a pit.
const KNOCKBACK := Vector2(120.0, -160.0)
const KNOCKBACK_DRAG := 300.0  # how fast the push loses speed, px/s²
const STUN_TIME := 0.4
const INVULNERABLE_TIME := 2.0
const BLINK_PERIOD := 0.12  # one on/off cycle
const BLINK_ALPHA := 0.25
const HIT_STOP := 0.08  # brief freeze that sells the impact (real seconds)

## Death: longer freeze, a small hop (not when falling into a pit), the level
## music stops, then the screen fades out and the level restarts.
const DEATH_HIT_STOP := 0.25
const DEATH_HOP := -200.0
const DEATH_TIME := 1.6  # before the fade starts (the fade adds 0.4 s)

const SHAKE_HIT := 2.0  # camera shake strength in world pixels
const SHAKE_DEATH := 3.5
const SHAKE_DECAY := 12.0

var health

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_sound: AudioStreamPlayer = $HurtSound
# Animation state enum for type safety
const AnimationState := {
	"IDLE": "idle", 	
	"RUN": "run", 
	"JUMP": "jump", 
	"DEATH": "death", 
	"DAMAGE": "damage"
	}
	
enum PlayerState {
	NORMAL,
	DEATH,
	DAMAGE
}
var player_state := PlayerState.NORMAL
var _was_on_floor := true
var _stun_left := 0.0
var _invulnerable_left := 0.0
var _shake := 0.0

func _ready() -> void:
	health = MAX_HEALTH
	# A hit stop cut short by a scene change must not leave the game slowed.
	Engine.time_scale = 1.0
	Debug.event("player", "ready at %s hp %d" % [position, health])

func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0

func _process(delta: float) -> void:
	_update_blink()
	_update_shake(delta)

func _physics_process(delta: float) -> void:
	_update_timers(delta)
	if player_state != PlayerState.NORMAL:
		# No control while hurt or dead. Gravity still pulls and the knockback
		# (or the death hop) slows down sideways until he stops.
		apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0, KNOCKBACK_DRAG * delta)
		move_and_slide()
		return
		
	apply_gravity(delta)
	handle_input()
	play_animation()
	move_and_slide()
	if is_on_floor() != _was_on_floor:
		_was_on_floor = is_on_floor()
		Debug.event("player", "%s at %s" % ["landed" if _was_on_floor else "left floor", position.round()])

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
	animated_sprite.modulate.a = alpha

func _update_shake(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, SHAKE_DECAY * delta)
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	else:
		camera.offset = Vector2.ZERO

func set_state(new_state: PlayerState) -> void:
	if new_state == player_state:
		return
	Debug.event("player", "state %s -> %s hp %d" % [
		PlayerState.keys()[player_state], PlayerState.keys()[new_state], health])
	player_state = new_state

func play(anim: String) -> void:
	if animated_sprite.animation != anim:
		Debug.event("player", "anim %s -> %s" % [animated_sprite.animation, anim])
	animated_sprite.play(anim)

func apply_gravity(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

func handle_input() -> void:
	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		Debug.event("player", "jump at %s" % position.round())

	# Get the input direction: -1, 0, 1
	var direction := Input.get_axis("move_left", "move_right")
	
	# Flip the Sprite
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true
	
	# Horizontal movement
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

func play_animation() -> void:
	var new_state: String
	
	# Play animations
	if not is_on_floor():
		new_state = AnimationState.JUMP
	elif velocity.x == 0:
		new_state = AnimationState.IDLE
	else:
		new_state = AnimationState.RUN
	
	play(new_state)

## `is_fall`: damage from falling out of the level (the killzone). It ignores
## the invulnerability after a hit, and the death that follows has no hop.
func take_damage(dmg: int, source: Node = null, is_fall := false) -> void:
	# A dead knight stays dead: no damage animation over the death one.
	if player_state == PlayerState.DEATH:
		return
	if is_invulnerable() and not is_fall:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event("player", "took %d damage from %s hp %d -> %d" % [
		dmg, source.name if source else "?", health, new_health])
	health = new_health
	if health <= 0:
		die(is_fall)
		return

	set_state(PlayerState.DAMAGE)
	play(AnimationState.DAMAGE)
	hurt_sound.play()
	_stun_left = STUN_TIME
	_invulnerable_left = INVULNERABLE_TIME
	Debug.event("player", "invulnerable for %.1f s" % INVULNERABLE_TIME)
	_knock_back(source)
	_shake = SHAKE_HIT
	_hit_stop(HIT_STOP)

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
	velocity = Vector2(KNOCKBACK.x * away, KNOCKBACK.y)
	Debug.event("player", "knocked back %s" % velocity)

## Freezes the action for a moment (real time, so slow motion doesn't stretch it).
func _hit_stop(duration: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0

func die(is_fall := false) -> void:
	if player_state == PlayerState.DEATH:
		return
	
	set_state(PlayerState.DEATH)
	_stun_left = 0.0
	_invulnerable_left = 0.0
	Music.play_death()
	hurt_sound.play()
	play(AnimationState.DEATH)
	velocity.x = 0
	if not is_fall:
		velocity.y = DEATH_HOP
	_shake = SHAKE_DEATH
	_hit_stop(DEATH_HIT_STOP)

	get_tree().create_timer(DEATH_TIME, false).timeout.connect(_on_death_timer_timeout)


func _on_death_timer_timeout() -> void:
	Debug.event("player", "death timer done, reloading level")
	Transition.reload_scene()
