class_name Player
extends CharacterBody2D
## The knight: movement, jumping, getting hurt and dying.
## - Numbers that define the character (speed, jump, health, knockback, look)
##   live in `stats` (a PlayerStats resource, player/knight.tres), so a new
##   character or upgrade is a new .tres, not a code change.
## - Input comes from the actions move_left/move_right/move_down/jump, so keyboard and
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
## The touch stick only gives a direction (see _run_direction()): dragged
## sideways less than this fraction of its up/down drag, he stands still.
const STICK_MIN_SLOPE := 0.35
## The longest flight predict_flight() looks at, in physics frames.
const FLIGHT_FRAMES := 180
## Sliding down a wall (see _slide_side()): how fast he loses the speed of a fall,
## px/s², and the speed that brings him to a wall he isn't touching.
const SLIDE_BRAKE := 4000.0
const SLIDE_PULL := 40.0
## How fast he slows down when he holds on, steering at the wall, and gets his speed
## back when he stops, px/s².
const SLIDE_HOLD_RATE := 600.0
## Flying in flames (see fly()): the part of that speed he keeps at the end.
const FLIGHT_KEEP := 0.4
## His body, a circle: its middle from his origin, and its radius.
const BODY_MIDDLE := Vector2(0.0, -6.0)
const BODY_RADIUS := 6.0
## The wall has to be there this far above and below the middle of his body, so
## edges and thin platforms don't count.
const SLIDE_GRIP := 5.0
## With the ground nearer than this under his feet he doesn't start to slide.
const SLIDE_MIN_HEIGHT := 16.0
## Dropping through a thin platform (see _handle_drop()): how far down the stick has to be
## held, how far he falls before thin platforms hold him again, px, and how far around his
## feet the pieces of the platform are let go of.
const DROP_STICK := 0.5
const DROP_DEPTH := 10.0
const DROP_REACH := 32.0
const WALL_DUST := preload("res://player/wall_dust.gd")
## Between puffs of dust: the seconds, less the faster he slides, and the px that sets.
const DUST_PERIOD := Vector2(0.05, 0.16)
const DUST_STRIDE := 9.0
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
var _push_left := 0.0
var _coyote_left := 0.0
var _jump_buffer_left := 0.0
## Seconds since he walked off the floor (see off_floor_time()).
var _off_floor_time := INF
## How many times the wind has thrown him in the air since he last stood on the floor.
var _air_pushes := 0
## Seconds left of a flight in flames, and until something can hurt him again after it.
var _flight_left := 0.0
var _flight_safe := 0.0
## Whether he can fly again: once until he lands or slides down a wall other than `_flown_from`.
var _can_fly := true
## Carried by the wind to the enemy he parried: see start_lunge().
var _lunging := false
var _flown_from := 0.0
## The highest he has been (y) since he left the floor.
var _fall_top := INF
## Rising or falling from a jump (not a ledge or a knockback).
var _jumping := false
## The wall he is sliding down: -1 left, 1 right, 0 none.
var _slide := 0.0
## The speed of the slide if he doesn't hold on, which can grow the longer he slides
## (`wall_slide_acceleration`), and the one he is allowed now.
var _slide_speed := 0.0
var _slide_limit := 0.0
var _dust_left := 0.0
## How long he has been standing with the stick held down.
var _drop_time := 0.0
## The bodies he is falling through now, and where he let go.
var _dropping: Array[RID] = []
var _drop_from := 0.0
var _jump_time := 0.0
var _jump_released := false
## Makes the flights of predict_flight().
var _ghost: CharacterBody2D

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurt_sound: AudioStreamPlayer = $HurtSound
@onready var parry: Parry = $Parry
## Distance from the sprite's center to the knight's feet, which stay put
## while the sprite is squashed.
@onready var _sprite_y := animated_sprite.position.y


func _ready() -> void:
	add_to_group("player")
	base_stats = stats
	Settings.tuning_changed.connect(_apply_tuning)
	Run.upgrades_changed.connect(_apply_tuning)
	_apply_tuning()
	_add_ghost()
	if stats.sprite_frames:
		# Another skin: its own animations instead of the hooded hero (hero.gd).
		animated_sprite.sprite_frames = stats.sprite_frames
		animated_sprite.self_modulate = Color.WHITE
		$AnimatedSprite2D/Hero.hide()
	health = stats.max_health
	Debug.event("player", "ready at %s hp %d" % [position, health])


## The light of the level he is in (null = none).
func set_light(light: LevelLight) -> void:
	$AnimatedSprite2D/Hero.set_light(light)


## Same shape and collisions as him, but nothing sees it or bumps into it.
func _add_ghost() -> void:
	_ghost = CharacterBody2D.new()
	_ghost.name = "FlightGhost"
	_ghost.top_level = true
	_ghost.collision_layer = 0
	_ghost.collision_mask = collision_mask
	_ghost.add_child($CollisionShape2D.duplicate())
	add_child(_ghost)


func _process(delta: float) -> void:
	_update_blink()
	_update_squash(delta)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	if _lunging:
		return
	if is_flying():
		_flight_left -= delta
		if not is_flying():
			_end_flight()
	if is_flying():
		_play_movement_animation()
	else:
		_apply_gravity(delta)
	if is_flying():
		pass  # straight on, whatever he steers
	elif player_state == PlayerState.NORMAL:
		_handle_jump(delta)
		_handle_run(delta)
		_handle_slide(delta)
		_handle_drop(delta)
		_play_movement_animation()
	else:
		_slide = 0.0
		_drop_time = 0.0
		# No control while hurt, dead or celebrating. Gravity still pulls and the knockback
		# (or the death hop) slows down sideways until he stops.
		velocity.x = move_toward(velocity.x, 0, stats.knockback_drag * delta)
		if player_state == PlayerState.WIN:
			_play_movement_animation()
	if player_state == PlayerState.NORMAL and velocity.y < 0.0:
		_correct_corner(delta)
	var fall_speed := velocity.y
	move_and_slide()
	if _dropping and (is_on_floor() or absf(global_position.y - _drop_from) > DROP_DEPTH):
		_end_drop()
	_check_fall()
	if player_state == PlayerState.NORMAL and is_on_floor() != _was_on_floor:
		_was_on_floor = is_on_floor()
		Debug.event("player", "%s at %s" % ["landed" if _was_on_floor else "left floor", position.round()])
		# The hooded hero bends his knees instead (hero.gd).
		if _was_on_floor and fall_speed > SQUASH_MIN_SPEED and stats.sprite_frames:
			_squash(SQUASH_LAND)


## True when the knight can move and use abilities (not hurt or dead).
func can_act() -> bool:
	return player_state == PlayerState.NORMAL


## Seconds since he walked off a ledge: 0 on the floor, INF once he jumped, was
## thrown or was hurt, until he lands. For the coyote time of the wind.
func off_floor_time() -> float:
	return _off_floor_time


## In the air, and not thrown there yet since he left the floor (or once more, with an upgrade).
func can_air_push() -> bool:
	return _off_floor_time > 0.0 and _air_pushes < (Upgrades.AIR_PUSHES if Run.has(&"second_wind") else 1)


## The wall he is sliding down: -1 on his left, 1 on his right, 0 none.
func slide_side() -> float:
	return _slide


## Whether he is braking that slide, steering at the wall.
func holds_wall() -> bool:
	return _slide != 0.0 and _run_direction() == _slide


## Flies straight at `flight_velocity` for `time` seconds, without gravity or control: the fire of the
## moving hand (fire_flight.gd). `safe_after`: nothing hurts him until this long after it, seconds;
## negative = it does.
func fly(flight_velocity: Vector2, time: float, safe_after: float) -> void:
	if not can_act():
		return
	_flown_from = _slide
	_can_fly = false
	_slide = 0.0
	_push_left = 0.0
	_reset_jump()
	velocity = flight_velocity
	_flight_left = time
	_flight_safe = time + safe_after if safe_after >= 0.0 else 0.0
	Debug.event("player", "flies %s for %.2f s from %s" % [velocity.round(), time, position.round()])


func is_flying() -> bool:
	return _flight_left > 0.0


func can_fly() -> bool:
	return _can_fly and not is_flying() and not _lunging


## The fire met a blow (a parry): nothing hurts him for the rest of the flight, and until `safe_after` seconds after it.
func protect_flight(safe_after: float) -> void:
	if is_flying():
		_flight_safe = maxf(_flight_safe, _flight_left + safe_after)


## From here to end_lunge() it is the spell that moves him (WindSlash), through anything, and nothing hurts him.
func start_lunge() -> void:
	_lunging = true
	_flight_left = 0.0
	_slide = 0.0
	_push_left = 0.0
	velocity = Vector2.ZERO
	_reset_jump()
	_end_drop()


func end_lunge() -> void:
	_lunging = false


func is_lunging() -> bool:
	return _lunging


func _end_flight() -> void:
	_flight_left = 0.0
	velocity *= FLIGHT_KEEP
	Debug.event("player", "flight over at %s" % position.round())


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func set_state(new_state: PlayerState) -> void:
	if new_state == player_state:
		return
	Debug.event("player", "state %s -> %s hp %d" % [
		PlayerState.keys()[player_state], PlayerState.keys()[new_state], health])
	player_state = new_state
	if new_state != PlayerState.NORMAL:
		_flight_left = 0.0
		_lunging = false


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
	if (is_invulnerable() or _flight_safe > 0.0 or _lunging) and not is_fall:
		return
	if EnemySpawner.infinite_health and get_tree().has_group("enemy_spawner"):
		dmg = 0
	var new_health: int = max(health - dmg, 0)
	if new_health == 0 and not is_fall and dmg < stats.max_health and health >= stats.last_stand_from:
		new_health = mini(stats.last_stand_health, health - 1)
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
	Impact.shake(SHAKE_HIT)
	Impact.freeze(HIT_STOP)


## Throws him at `push_velocity` without hurting him or taking the control away
## (his own wind magic, wind_spell.gd). `in_air`: with nothing near to push
## against, which works once until he lands (see can_air_push()).
func push(push_velocity: Vector2, in_air := false) -> void:
	if not can_act():
		return
	velocity = _pushed_velocity(push_velocity)
	if in_air:
		_air_pushes += 1
	if absf(push_velocity.x) > PUSH_MIN_SPEED:
		_push_left = PUSH_TIME
	# Not a jump: letting go of the button must not cut it.
	_reset_jump()
	Debug.event("player", "pushed %s" % velocity.round())


## With the upgrade, landing from high up blows away the enemies around him.
func _check_fall() -> void:
	if not is_on_floor():
		_fall_top = minf(_fall_top, position.y)
		return
	var fallen := position.y - _fall_top
	_fall_top = position.y
	if fallen < Upgrades.LANDING_HEIGHT or not can_act() or not Run.has(&"landing"):
		return
	Debug.event("player", "lands hard, from %.0f px" % fallen)
	var splash := WindSplash.new()
	splash.sheet = $WindCaster.current_spell().splash_sheet
	splash.reach = Upgrades.LANDING_REACH
	splash.left = splash.reach
	splash.right = splash.reach
	splash.position = position
	splash.z_index = z_index
	get_parent().add_child(splash)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var offset := enemy.global_position - global_position
		if not enemy.is_dead and absf(offset.x) <= splash.reach and absf(offset.y) <= 20.0:
			var push := Upgrades.LANDING_PUSH
			enemy.take_hit(0, self, enemy.pushed(Vector2(push.x * (-1.0 if offset.x < 0.0 else 1.0), push.y)))
			enemy.arm_slam({gust = splash.get_instance_id(), charge = 0.0, min_speed = 110.0, transfer = 0.8})


## Where a push() now would take him, one point per physics frame from where he
## is until he lands or starts to slide down a wall (or FLIGHT_FRAMES). It takes the same steps as
## _physics_process(), as if he kept running the way he is now (or not running).
## Enemies are left out, and platforms stay where they are now. Call it from a
## physics frame. With `flight_time`, of a fly() instead.
func predict_flight(push_velocity: Vector2, flight_time := 0.0) -> PackedVector2Array:
	var delta := get_physics_process_delta_time()
	_ghost.global_transform = global_transform
	_ghost.velocity = push_velocity if flight_time else _pushed_velocity(push_velocity)
	var push_left := PUSH_TIME if absf(push_velocity.x) > PUSH_MIN_SPEED and not flight_time else _push_left
	var direction := _run_direction()
	var on_floor := is_on_floor()
	var points := PackedVector2Array([global_position])
	for i in FLIGHT_FRAMES:
		if flight_time > 0.0:
			flight_time -= delta
			if flight_time > 0.0:
				_ghost.global_position += _corner_shift(_ghost.global_transform, _ghost.velocity, delta) if _ghost.velocity.y < 0.0 else Vector2.ZERO
				_ghost.move_and_slide()
				points.append(_ghost.global_position)
				on_floor = _ghost.is_on_floor()
				continue
			_ghost.velocity *= FLIGHT_KEEP
		push_left = maxf(push_left - delta, 0.0)
		if not on_floor:
			_ghost.velocity = _fall(_ghost.velocity, false, delta)
		_ghost.velocity.x = _run(_ghost.velocity.x, direction, on_floor, push_left > 0.0, delta)
		if not on_floor and _slide_side(_ghost.global_transform, _ghost.velocity, direction, false):
			break
		if _ghost.velocity.y < 0.0:
			_ghost.global_position += _corner_shift(_ghost.global_transform, _ghost.velocity, delta)
		_ghost.move_and_slide()
		points.append(_ghost.global_position)
		if _ghost.is_on_floor():
			break
		if on_floor:
			_ghost.velocity += get_platform_velocity()  # taking off from a moving one
			on_floor = false
	return points


## Where his spells come from.
func cast_origin() -> Vector2:
	return $FireCaster.global_position


## Restores health up to the maximum.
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
	Impact.shake(SHAKE_DEATH)
	Impact.freeze(DEATH_HIT_STOP)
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
	var old_max := stats.max_health
	stats = base_stats.duplicate()
	for property: String in Settings.tuning:
		if property in stats:
			stats.set(property, Settings.tuning[property])
	if Run.has(&"heart"):
		stats.max_health += Upgrades.HEART_HEALTH
	if stats.max_health != old_max and player_state != PlayerState.DEATH:
		# What is added comes full.
		_set_health(clampi(health + maxi(stats.max_health - old_max, 0), 1, stats.max_health))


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
	velocity = _fall(velocity, floating, delta)


## The steps shared by his real movement and predict_flight(): a speed in, the
## new speed out.
func _fall(speed: Vector2, floating: bool, delta: float) -> Vector2:
	speed += get_gravity() * stats.gravity_multiplier(speed.y, floating) * delta
	speed.y = minf(speed.y, stats.max_fall_speed)
	return speed


func _run(speed: float, direction: float, on_floor: bool, pushed: bool, delta: float) -> float:
	var rate: float
	if direction == 0.0:
		rate = stats.ground_friction if on_floor else stats.air_friction
	elif direction * speed < 0.0:
		rate = stats.turn_acceleration
	else:
		rate = stats.ground_acceleration if on_floor else stats.air_acceleration
	if pushed:
		rate *= PUSH_CONTROL
	return move_toward(speed, direction * stats.speed, rate * delta)


func _pushed_velocity(push_velocity: Vector2) -> Vector2:
	# Thrown up, he keeps his run, so it works as a long jump.
	var result := Vector2(velocity.x, push_velocity.y)
	if absf(push_velocity.x) > PUSH_MIN_SPEED:
		# Along with his run, the faster of the two; against it, only the push.
		if push_velocity.x * velocity.x < 0.0 or absf(push_velocity.x) > absf(velocity.x):
			result.x = push_velocity.x
		if push_velocity.y < push_velocity.length() * 0.5:  # not when pushed down
			result.y = minf(result.y, PUSH_LIFT)
	return result


func _handle_jump(delta: float) -> void:
	# (velocity.y < 0: pushed up this very frame, already leaving the floor.)
	if is_on_floor() and velocity.y >= 0.0:
		_coyote_left = stats.coyote_time
		_off_floor_time = 0.0
		_air_pushes = 0
		_can_fly = true
		_flown_from = 0.0
		_jumping = false
	else:
		_coyote_left = maxf(_coyote_left - delta, 0.0)
		_off_floor_time += delta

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
	_off_floor_time = INF
	_jump_buffer_left = 0.0
	_jumping = false
	_jump_time = 0.0
	_jump_released = false


func _handle_run(delta: float) -> void:
	var direction := _run_direction()
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	velocity.x = _run(velocity.x, direction, is_on_floor(), _push_left > 0.0, delta)


## Falling with a wall right next to him he slides down it, slower while he steers at it,
## until he lands, steers away from it, is thrown off it or the wall ends.
func _handle_slide(delta: float) -> void:
	var side := 0.0
	if not is_on_floor():
		side = _slide_side(global_transform, velocity, _run_direction(), _slide != 0.0)
	if side != _slide:
		Debug.event("player", "slides down the wall on the %s at %s" % ["left" if side < 0.0 else "right", position.round()]
			if side else "off the wall at %s" % position.round())
		_slide = side
		_slide_speed = stats.wall_slide_speed
		_slide_limit = _slide_speed
		_dust_left = 0.0
		if side and side != _flown_from:
			_can_fly = true
	if side == 0.0:
		return
	velocity.x = side * maxf(velocity.x * side, SLIDE_PULL)
	velocity.y = minf(velocity.y, maxf(_slide_limit, velocity.y - SLIDE_BRAKE * delta))
	_slide_speed = move_toward(_slide_speed, maxf(stats.wall_slide_max_speed, stats.wall_slide_speed), stats.wall_slide_acceleration * delta)
	_slide_limit = move_toward(_slide_limit, minf(stats.wall_slide_hold_speed, _slide_speed) if holds_wall() else _slide_speed, SLIDE_HOLD_RATE * delta)
	animated_sprite.flip_h = side > 0.0  # his back to the wall
	_dust_left -= delta
	if _dust_left <= 0.0:
		_dust_left = clampf(DUST_STRIDE / maxf(velocity.y, 1.0), DUST_PERIOD.x, DUST_PERIOD.y)
		# From his foot; the hand holds on with the wind (see hero.gd).
		var dust: Node2D = WALL_DUST.new()
		dust.side = side
		dust.position = position + Vector2(side * BODY_RADIUS, 0.0)
		get_parent().add_child(dust)
		get_parent().move_child(dust, get_index())  # behind him


## Standing on a thin platform (one that he can jump through from below) with the stick held
## down for `drop_delay`, he falls through it. The same hold makes the camera look down on
## any floor (game_camera.gd). Each platform on the way down takes its own hold.
func _handle_drop(delta: float) -> void:
	if not is_on_floor() or velocity.y < 0.0 or _run_direction() != 0.0 \
			or Input.get_axis("move_up", "move_down") < DROP_STICK:
		_drop_time = 0.0
		return
	_drop_time += delta
	if _drop_time < stats.drop_delay or not _let_go():
		return
	_drop_time = 0.0
	_reset_jump()
	Debug.event("player", "drops through the platform at %s" % position.round())


## Makes everything thin around his feet stop holding him, until _end_drop(). False, and
## nothing changes, if solid ground holds him. With the middle of his body over the platform and
## only a side of it over solid ground, or the top of a wall, he is moved clear of that.
## All the pieces around at once: a one-way shape lets go only of who is deep enough inside it,
## and his body is round, so where two pieces meet the corner of the other one would catch him.
func _let_go() -> bool:
	var area := RectangleShape2D.new()
	area.size = Vector2(DROP_REACH * 2.0, DROP_DEPTH)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = area
	query.transform = Transform2D(0.0, global_position + Vector2(0.0, DROP_DEPTH / 2.0))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		if hit.rid not in _dropping and _is_thin(hit):
			_dropping.append(hit.rid)
			PhysicsServer2D.body_add_collision_exception(get_rid(), hit.rid)
	_drop_from = global_position.y
	if not _dropping.is_empty():
		for distance in int(BODY_RADIUS) + 1:
			for side: float in [1.0, -1.0]:
				var shift := Vector2(distance * side, 0.0)
				if not test_move(global_transform.translated(shift), Vector2(0.0, DROP_DEPTH)) \
						and not (distance and test_move(global_transform, shift)):
					global_position += shift
					return true
	_end_drop()
	return false


func _end_drop() -> void:
	for body in _dropping:
		PhysicsServer2D.body_remove_collision_exception(get_rid(), body)
	_dropping.clear()


## Several tiles share a body, so a tile layer is thin only if every tile under his feet is:
## keep solid tiles and one-way ones in separate layers.
func _is_thin(hit: Dictionary) -> bool:
	if hit.collider is TileMapLayer:
		var tiles: TileMapLayer = hit.collider
		var found := false
		for x: float in [-BODY_RADIUS, 0.0, BODY_RADIUS]:
			var tile := tiles.get_cell_tile_data(tiles.local_to_map(tiles.to_local(global_position + Vector2(x, 2.0))))
			if tile == null or tile.get_collision_polygons_count(0) == 0:
				continue
			if not tile.is_collision_polygon_one_way(0, 0):
				return false
			found = true
		return found
	var body: CollisionObject2D = hit.collider
	return body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(hit.shape))


## The wall that someone at `from` with that `speed`, steering to `direction`, slides
## down: -1 left, 1 right, 0 none. It has to be within `wall_slide_distance` of his body.
func _slide_side(from: Transform2D, speed: Vector2, direction: float, sliding: bool) -> float:
	if speed.y <= 0.0 or stats.wall_slide_distance <= 0.0:
		return 0.0
	var world := get_world_2d()
	var middle := from.origin + BODY_MIDDLE
	for side: float in [signf(speed.x), -signf(speed.x)] if speed.x else [-1.0, 1.0]:
		# Steering or flying away from it.
		if direction * side < 0.0 or speed.x * side < 0.0:
			continue
		var reach := Vector2(side * (BODY_RADIUS + stats.wall_slide_distance), 0.0)
		var is_wall := true
		for height: float in [-SLIDE_GRIP, SLIDE_GRIP]:
			var start := middle + Vector2(0.0, height)
			var hit := Spell.ray(world, start, start + reach)
			is_wall = is_wall and not hit.is_empty() and absf(hit.normal.x) > 0.7
		if not is_wall:
			continue
		if not sliding and Spell.ray(world, middle, from.origin + Vector2(0.0, SLIDE_MIN_HEIGHT)):
			return 0.0
		return side
	return 0.0


## -1, 0 or 1. He has a single running speed: how far the touch stick is pulled
## doesn't matter, only the side.
func steering() -> float:
	return _run_direction()


func _run_direction() -> float:
	var sideways := Input.get_axis("move_left", "move_right")
	# Pulled almost straight up or down, the finger's wobble must not make him run.
	if absf(sideways) < STICK_MIN_SLOPE * absf(Input.get_axis("move_up", "move_down")):
		return 0.0
	return signf(sideways)


## Rising into the corner of a ceiling: shift sideways just enough to pass
## instead of losing the jump.
func _correct_corner(delta: float) -> void:
	var shift := _corner_shift(global_transform, velocity, delta)
	if shift:
		global_position += shift
		Debug.event("player", "corner corrected by %d" % shift.x)


func _corner_shift(from: Transform2D, speed: Vector2, delta: float) -> Vector2:
	var up := Vector2(0.0, speed.y * delta)
	if not test_move(from, up):
		return Vector2.ZERO
	for distance in range(1, stats.corner_correction + 1):
		for side: float in [1.0, -1.0]:
			var shift := Vector2(distance * side, 0.0)
			# Never against the way he is moving.
			if shift.x * speed.x < 0.0 or test_move(from, shift):
				continue
			if not test_move(from.translated(shift), up):
				return shift
	return Vector2.ZERO


func _play_movement_animation() -> void:
	if not is_on_floor():
		play(ANIM_JUMP)
	elif velocity.x == 0:
		play(ANIM_IDLE)
	else:
		play(ANIM_RUN)


func _update_timers(delta: float) -> void:
	_push_left = maxf(_push_left - delta, 0.0)
	_flight_safe = maxf(_flight_safe - delta, 0.0)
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


func _on_death_timer_timeout() -> void:
	Debug.event("player", "death timer done, reloading level")
	death_finished.emit()
