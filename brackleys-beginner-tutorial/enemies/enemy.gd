class_name Enemy
extends Node2D
## Base for every enemy: health (with a bar above it), getting hit by the knight's magic, dying.
## A new enemy extends this script (see enemies/slime/slime.gd) and only writes
## what is different: how it moves and how it reacts (override `_on_hit()` and
## `_on_death()`). Hurting the knight is done by a HitBox child.
##
## Contract used by the rest of the game:
## - spell.gd calls `take_hit(damage, source, push)` on the parent of the area it
##   touches, so the HitBox must be a direct child of the enemy.
## - Enemies sit in the "enemies" group (handy for counting or for a future
##   "kill them all" goal).

signal died(enemy: Enemy)

const FLASH_SHADER := preload("res://components/flash.gdshader")
const FLASH_PERIOD := 0.12  # one red/normal cycle, same rhythm as the knight's blink
const FLASH_TIME := 0.36  # three red flashes
const FLASH_AMOUNT := 0.8  # 1 = solid red
## The killing blow: white flashes, a short freeze and a light camera shake.
const DEATH_FLASH_COLOR := Color.WHITE
const DEATH_FREEZE := 0.07  # real seconds
const DEATH_SHAKE := 1.5
const WORLD_MASK := 1  # physics layer of the ground, walls and platforms
## Size of what bumps into the level while it is thrown. Narrower than the
## distance between a walker's ledge rays, so it can walk back from any edge.
const BODY_SIZE := Vector2(12.0, 12.0)
const FALL_TIME := 0.5  # from touching the killzone to being freed, off screen

@export var max_health := 3
## How long the enemy stops after a hit (the "hurt" reaction).
@export var hit_time := 0.35
## Push of a hit: away from the spell (x) and up (y, negative).
## Starts out like the knight's (PlayerStats). Zero = never pushed.
@export var knockback := Vector2(120.0, -160.0)
## How much stronger the killing blow throws it.
@export var death_knockback := 1.25
## How fast the push loses speed, px/s².
@export var knockback_drag := 300.0
## Where the health bar floats, above the enemy's origin (its feet).
@export var health_bar_height := 17.0
## Whether the fire's auto-aim looks for it. Off where the player must aim by hand
## (the tutorial's aiming stretch).
@export var auto_aim_target := true
## Debug event category; the scene name in lowercase by default ("slime").
@export var debug_category := ""

var health: int
var is_dead := false
var health_bar: HealthBar
var _stunned := false
var _hit_left := 0.0
var _flash_left := 0.0
var _flash_material: ShaderMaterial
var _knock_velocity := Vector2.ZERO
var _knocked := false  # in the air after a hit
var _blown := false  # in the air after a push without damage (the wind)
var _body: CharacterBody2D  # moves it through the level while thrown
var _falling_out := false  # past the killzone
var _fall_left := 0.0
var _ride: Node2D  # the moving platform it landed on
var _ride_position := Vector2.ZERO
var _ground_y := 0.0  # where the hop started
var _has_ground := false  # false for an enemy that was not standing on anything


func _ready() -> void:
	if GameState.was_done(get_path()):
		queue_free()  # killed before the checkpoint
	health = max_health
	add_to_group("enemies")
	health_bar = HealthBar.new()
	health_bar.name = "HealthBar"
	health_bar.position.y = -health_bar_height
	health_bar.z_index = 1  # in front of the knight and of other enemies
	add_child(health_bar)
	_add_body()
	if debug_category.is_empty():
		debug_category = scene_file_path.get_file().get_basename()
		if debug_category.is_empty():
			debug_category = "enemy"
	var sprite := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sprite:
		# One material per enemy, so only the one that was hit flashes.
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = FLASH_SHADER
		if Level.current_light:
			Level.current_light.apply(_flash_material)
		sprite.material = _flash_material


func _physics_process(delta: float) -> void:
	_update_flash(delta)
	if Level.current_light and _flash_material:
		Lamp.light($AnimatedSprite2D, _flash_material)
	_follow_ride()
	# Also when dead: the killing blow throws it too.
	_update_knockback(delta)
	if is_dead:
		return
	if _stunned:
		_hit_left = maxf(_hit_left - delta, 0.0)
		# Never walks in the air: the stun lasts at least until it lands.
		if _hit_left <= 0.0 and not _knocked:
			_stunned = false
			_on_hit_recovered()
		return
	_move(delta)


func is_stunned() -> bool:
	return _stunned


## `push` replaces the enemy's own `knockback` and is used as it is, without
## looking at where `source` is. With no damage, it is only pushed: no hurt
## reaction, red flash or health bar.
func take_hit(dmg: int, source: Node = null, push := Vector2.ZERO) -> void:
	if is_dead:
		return
	var new_health: int = max(health - dmg, 0)
	Debug.event(debug_category, "%s took %d damage from %s hp %d -> %d" % [
		name, dmg, source.name if source else "?", health, new_health])
	if dmg > 0:
		health = new_health
		health_bar.set_health(health, max_health)
		_flash_left = FLASH_TIME
	if health <= 0:
		_knock_back(source, push, death_knockback)
		die()
		return
	_stunned = true
	_hit_left = hit_time
	_knock_back(source, push)
	if dmg > 0:
		_on_hit()
	else:
		_blown = _knocked


## Asked by its HitBox. Blown away by the wind it can't hurt the knight until it
## lands: it would throw him back just as he pushes it off.
func can_hurt() -> bool:
	return not _blown


func die() -> void:
	if is_dead:
		return
	is_dead = true
	Debug.event(debug_category, "%s died at x=%.0f" % [name, position.x])
	_make_harmless()
	if _flash_material:
		_flash_material.set_shader_parameter("flash_color", DEATH_FLASH_COLOR)
	Impact.freeze(DEATH_FREEZE)
	Impact.shake(DEATH_SHAKE)
	GameState.mark_done(get_path())
	died.emit(self)
	_on_death()


# --- internals ---------------------------------------------------------------

func _make_harmless() -> void:
	for child in get_children():
		if child is HitBox:
			child.set_deferred("monitoring", false)


## Enemies are plain Node2Ds; only while thrown they move with this body, which
## stops at walls and ceilings and lands on any ground, one-way platforms too.
## Nothing collides with it (no layer).
func _add_body() -> void:
	var shape := RectangleShape2D.new()
	shape.size = BODY_SIZE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position.y = -BODY_SIZE.y / 2.0
	_body = CharacterBody2D.new()
	_body.name = "ThrownBody"
	_body.top_level = true  # ignores the enemy's scale (it grows when spawned)
	_body.collision_layer = 0
	_body.collision_mask = WORLD_MASK
	_body.floor_snap_length = 0.0
	_body.platform_floor_layers = 0  # _follow_ride() does it
	_body.add_child(collision)
	add_child(_body)


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0 or _flash_material == null:
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	# Starts red at the moment of the hit and ends in the normal color.
	var is_red := fmod(FLASH_TIME - _flash_left, FLASH_PERIOD) < FLASH_PERIOD / 2.0
	_flash_material.set_shader_parameter(
		"amount", FLASH_AMOUNT if is_red and _flash_left > 0.0 else 0.0)


## Pushes the enemy up and away from what hit it, or exactly by `push` if given.
func _knock_back(source: Node, push: Vector2, strength := 1.0) -> void:
	if knockback == Vector2.ZERO:
		return
	var away := 0.0
	if source and source.get("direction") is Vector2:
		# A spell pushes the way it flies, even when it lands from above.
		away = signf(source.direction.x)
	elif source is Node2D:
		away = signf(global_position.x - source.global_position.x)
	# Hit again in the air: keep the ground of the first hop.
	if not _knocked:
		_ground_y = global_position.y
		_has_ground = _is_ground_at(global_position.x)
	_knocked = true
	_ride = null
	_knock_velocity = Vector2(knockback.x * away, knockback.y) if push == Vector2.ZERO else push
	_knock_velocity *= strength
	Debug.event(debug_category, "%s knocked back %s" % [name, _knock_velocity])


## The flight after a hit or a push. Walls stop it, ledges don't: it
## lands on whatever is below, or falls out of the level and dies.
func _update_knockback(delta: float) -> void:
	if not _knocked:
		return
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	_knock_velocity.y += gravity * delta
	_knock_velocity.x = move_toward(_knock_velocity.x, 0.0, knockback_drag * delta)
	_body.global_position = global_position
	_body.velocity = _knock_velocity
	_body.move_and_slide()
	_knock_velocity = _body.velocity
	global_position = _body.global_position
	if _falling_out:
		_fall_left -= delta
		if _fall_left <= 0.0:
			queue_free()
	elif _body.is_on_floor():
		_ride = _moving_floor()
		if _ride:
			_ride_position = _ride.global_position
		# The body stops a hair above the ground.
		if absf(global_position.y - _ground_y) < 1.0:
			global_position.y = _ground_y
		_land()
	elif not _has_ground and _knock_velocity.y >= 0.0 and global_position.y >= _ground_y:
		global_position.y = _ground_y  # it was floating: back to the same height
		_land()
	elif _is_in_killzone():
		_fall_out()


func _land() -> void:
	_knocked = false
	_blown = false
	Debug.event(debug_category, "%s landed at x=%.0f" % [name, position.x])
	_on_landed()


## Fell into a pit: dies without the effects of a killing blow.
func _fall_out() -> void:
	_falling_out = true
	_fall_left = FALL_TIME
	_body.collision_mask = 0
	# Killed by a spell, its bar broke and is gone before a long fall ends. On the Web, using
	# a freed node closes the game instead of only logging an error.
	if is_instance_valid(health_bar):
		health_bar.hide()
	Debug.event(debug_category, "%s fell out of the level at x=%.0f" % [name, position.x])
	if not is_dead:
		is_dead = true
		_make_harmless()
		GameState.mark_done(get_path())
		died.emit(self)


func _is_in_killzone() -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collision_mask = WORLD_MASK
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return get_world_2d().direct_space_state.intersect_point(query).any(
		func(touch): return touch.collider is HitBox and touch.collider.is_fall)


func _moving_floor() -> Node2D:
	for i in _body.get_slide_collision_count():
		var touch := _body.get_slide_collision(i)
		if touch.get_normal().y < -0.5 and touch.get_collider() is AnimatableBody2D:
			return touch.get_collider()
	return null


## Goes along with the moving platform it stands on.
func _follow_ride() -> void:
	if not is_instance_valid(_ride):
		return
	global_position += _ride.global_position - _ride_position
	_ride_position = _ride.global_position


func _is_ground_at(x: float) -> bool:
	return _hits_world(Vector2(x, _ground_y - 4.0), Vector2(x, _ground_y + 4.0))


func _hits_world(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# --- for subclasses ----------------------------------------------------------

## Movement while alive and not stunned. Called from _physics_process.
func _move(_delta: float) -> void:
	pass


## Reaction to a non-lethal hit (animation, sound), on top of the knockback and
## the red flash that every enemy gets.
func _on_hit() -> void:
	pass


## The stun after a hit or a push is over.
func _on_hit_recovered() -> void:
	pass


## Back on the ground after being thrown, also when dead.
func _on_landed() -> void:
	pass


## Death effect, at the moment of the killing blow. It is still thrown by it:
## to wait for the ground, use _on_landed() if `_knocked`. Must free the enemy at the end (default: right away).
func _on_death() -> void:
	queue_free()
