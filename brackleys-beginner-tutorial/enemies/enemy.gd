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
## Thrown by the wind against something: a short freeze and a light shake, how much of the
## speed comes back from a wall, and how long it stays stunned.
const SLAM_FREEZE := 0.05  # real seconds
const SLAM_SHAKE := 1.2
const SLAM_BOUNCE := 0.3
const SLAM_STUN := 0.8
## Two enemies bump when they are this near. Taller than their bodies: at the top of its
## flight, the one thrown still brushes the head of the others.
const BUMP_SIZE := Vector2(13.0, 22.0)
## Speed that one keeps after bumping into another, and how high the other one is thrown.
const BUMP_KEEP := 0.5
const BUMP_LIFT := -140.0
const NUDGE_SPEED := 40.0
## The numbers that the Developer menu can change, as "<debug_category>/<property>".
const TUNABLE: Array[StringName] = [&"max_health", &"attack_damage", &"wind_push", &"slam_damage", &"charged_slam_damage", &"bump_damage",
	&"fire_nudge", &"fire_stagger", &"parry_kills", &"parry_critical"]
const STRONG_SLAM := 50  # damage from which the drawing of it is the big one
const HELPLESS_BLINK := 0.4  # real seconds, one white cycle
const FLAMES := preload("res://player/fire_spell.tscn")
const FALL_TIME := 0.5  # from touching the killzone to being freed, off screen

@export var max_health := 100
## What the knight loses when it touches him or its attack hits.
@export var attack_damage := 20
## How long the enemy stops after a hit (the "hurt" reaction).
@export var hit_time := 0.35
## Push of a hit: away from the spell (x) and up (y, negative).
## Starts out like the knight's (PlayerStats). Zero = never pushed.
@export var knockback := Vector2(120.0, -160.0)
## How much stronger the killing blow throws it.
@export var death_knockback := 1.25
## How fast the push loses speed, px/s².
@export var knockback_drag := 300.0
## What each spell does to it, on top of the strength of the spell: every kind of enemy has
## its own. All of them are in Pause > Developer > Enemies (TUNABLE).
@export_group("Magic")
## How far the wind throws it: 1 = as far as the wind says, less = heavy, 0 = it doesn't move.
@export var wind_push := 1.0
## Damage it takes when the wind throws it against a wall or a ceiling, without charge and
## with a full one; and when it bumps into another enemy, or one bumps into it.
@export var slam_damage := 34
@export var charged_slam_damage := 67
@export var bump_damage := 34
## The fire only touches it: it slides back this much, in px, and stops for this long, in
## seconds, before coming again. It never leaves its platform because of it.
@export var fire_nudge := 2.0
@export var fire_stagger := 0.12
## The attack that follows a parry (player/parry.gd) kills it or, if not, does its damage this many times.
@export var parry_kills := true
@export var parry_critical := 3.0
@export_group("")
## Where the health bar floats, above the enemy's origin (its feet).
@export var health_bar_height := 17.0
## Whether the fire's auto-aim looks for it. Off where the player must aim by hand
## (the tutorial's aiming stretch).
@export var auto_aim_target := true
## Debug event category; the scene name in lowercase by default ("slime").
@export var debug_category := ""

## No enemy goes past this, whether it walks, leaps, flies or is thrown: the doors of a room of the roguelite are there.
var end_x := INF

var health: int
var is_dead := false
var health_bar: HealthBar
var _stunned := false
var _helpless := false  # parried
var _recovering := false  # from that, for a moment: touching it doesn't hurt yet, so he can step away
var _hit_left := 0.0
var _flash_left := 0.0
var _flash_material: ShaderMaterial
var _knock_velocity := Vector2.ZERO
var _knocked := false  # in the air after a hit
var _blown := false  # in the air after a push without damage (the wind)
var _nudge_left := 0.0  # px still to slide after the fire's touch, with its side
var _untuned := {}  # the values of TUNABLE in the scene
var _slam := {}  # what the flight does to it and to others, see arm_slam()
var _gust := 0  # instance id of the last wind that threw it, itself or through another enemy
var _bumped := false  # already hurt by bumping into others in this flight
var _body: CharacterBody2D  # moves it through the level while thrown
var _falling_out := false  # past the killzone
var _fall_left := 0.0
var _burn_left := 0.0  # on fire, see ignite()
var _flames: CPUParticles2D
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
	for property in TUNABLE:
		_untuned[property] = get(property)
	_apply_tuning()
	Settings.tuning_changed.connect(_apply_tuning)
	var sprite := get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sprite:
		# One material per enemy, so only the one that was hit flashes.
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = FLASH_SHADER
		if Level.current_light:
			Level.current_light.apply(_flash_material)
		sprite.material = _flash_material


func _physics_process(delta: float) -> void:
	_act(delta)
	if global_position.x > end_x:
		global_position.x = end_x
		_knock_velocity.x = minf(_knock_velocity.x, 0.0)


func _act(delta: float) -> void:
	_update_flash(delta)
	if Level.current_light and _flash_material:
		Lamp.light($AnimatedSprite2D, _flash_material)
	_follow_ride()
	_update_burn(delta)
	# Also when dead: the killing blow throws it too.
	_update_knockback(delta)
	if is_dead:
		return
	_slide_back(delta)
	if _stunned:
		if _helpless:
			return
		_hit_left = maxf(_hit_left - delta, 0.0)
		# Never walks in the air: the stun lasts at least until it lands.
		if _hit_left <= 0.0 and not _knocked:
			_stunned = false
			_recovering = false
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


## The fire: hurts, but barely moves it. `side`: the way it slides (-1, 0 or 1); `strength`: of
## the slide. The killing blow still throws the body, as any other. An attack goes on as if
## nothing had happened, unless it `breaks` attacks.
func take_light_hit(dmg: int, source: Node, side: float, strength := 1.0, breaks := false) -> void:
	if is_dead:
		return
	if dmg >= health:
		take_hit(dmg, source, Vector2(knockback.x * side, knockback.y) * strength)
		return
	health -= dmg
	Debug.event(debug_category, "%s took %d damage from %s hp %d -> %d" % [
		name, dmg, source.name, health + dmg, health])
	health_bar.set_health(health, max_health)
	_flash_left = FLASH_TIME
	if is_attacking() and not breaks:
		_on_hit_unmoved()
		return
	_hit_left = maxf(_hit_left if _stunned else 0.0, fire_stagger)
	_stunned = true
	if not _knocked:
		_nudge_left = side * fire_nudge * strength
	elif not _blown:
		_knock_velocity.x *= 0.5  # it was leaping: falls short
	_on_hit()


## Asked by its HitBox. Blown away by the wind it can't hurt the knight until it
## lands: it would throw him back just as he pushes it off.
func can_hurt() -> bool:
	return not _blown and not _helpless and not _recovering


## Seconds until the blow of its attack reaches the knight: 0 = now, INF = it isn't attacking him.
## For the parry.
func strike_in() -> float:
	return INF


## Whether the blow of its attack is, right now, on a point of `path`, places of the knight: he isn't there
## anymore, or not yet. For the parry of the flight (FireFlight).
func strikes(_path: PackedVector2Array) -> bool:
	return false


## Its attack was met by the wind just in time (parry.gd): it stops where it is, or drops to the
## ground, and can't do anything until recover_from_parry() or take_critical().
func be_parried() -> void:
	_nudge_left = 0.0
	_stunned = true
	_helpless = true
	if _knocked:
		_knock_velocity = Vector2(0.0, maxf(_knock_velocity.y, 0.0))
	_on_hit()


func is_helpless() -> bool:
	return _helpless and not is_dead


func recover_from_parry() -> void:
	_helpless = false
	_recovering = true
	_hit_left = hit_time
	_show_flash(0.0)


## The attack that follows the parry, or its own projectile sent back by one, which would do `dmg`.
func take_critical(dmg: int, source: Node, side: float) -> void:
	if _helpless:
		recover_from_parry()
	var dealt := health if parry_kills else roundi(dmg * parry_critical)
	Debug.event(debug_category, "%s critical hit" % name)
	take_hit(dealt, source, Vector2(knockback.x * side, knockback.y))


## Makes the flight it is in dangerous for it and for the others: hitting a wall or a
## ceiling hurts it, and bumping into another enemy hurts both and throws the other one
## the same way. Called by the wind right after take_hit(); a flight that starts in any
## other way hurts nobody. `slam`:
## - `gust`: the instance id of the WindSpell.
## - `charge`: of the wind, 0 to 1. How much it hurts is up to each enemy (`slam_damage`...).
## - `min_speed`: slower than this, nothing happens.
## - `transfer`: the part of the speed that the one it bumps into gets.
func arm_slam(slam: Dictionary) -> void:
	_gust = slam.gust
	if is_dead or not _knocked:
		return  # never thrown (no knockback)
	_slam = slam
	_blown = true
	_bumped = false


## A push of the wind, as strong as this enemy feels it. A heavy one also hops lower.
func pushed(push: Vector2) -> Vector2:
	return Vector2(push.x * wind_push, push.y * minf(wind_push, 1.0))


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
	if is_helpless():
		var time := Time.get_ticks_msec() / 1000.0
		_show_flash(FLASH_AMOUNT if fmod(time, HELPLESS_BLINK) < HELPLESS_BLINK / 2.0 else 0.0, DEATH_FLASH_COLOR)
		return
	if _flash_left <= 0.0 or _flash_material == null:
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	# Starts red at the moment of the hit and ends in the normal color.
	var is_red := fmod(FLASH_TIME - _flash_left, FLASH_PERIOD) < FLASH_PERIOD / 2.0
	_flash_material.set_shader_parameter(
		"amount", FLASH_AMOUNT if is_red and _flash_left > 0.0 else 0.0)


func _show_flash(amount: float, color := Color(1.0, 0.15, 0.15)) -> void:
	if _flash_material:
		_flash_material.set_shader_parameter("flash_color", color)
		_flash_material.set_shader_parameter("amount", amount)


## Pushes the enemy up and away from what hit it, or exactly by `push` if given.
func _knock_back(source: Node, push: Vector2, strength := 1.0) -> void:
	if knockback == Vector2.ZERO:
		return
	_nudge_left = 0.0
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
	var flying := _knock_velocity
	_body.move_and_slide()
	_knock_velocity = _body.velocity
	global_position = _body.global_position
	if _slam and not is_dead and not _falling_out:
		_check_bumps(flying)
		_check_slam(flying)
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
	var on_thorns := _blown and _is_on_thorns()
	_knocked = false
	_blown = false
	_slam = {}
	Debug.event(debug_category, "%s landed at x=%.0f" % [name, position.x])
	_on_landed()
	if on_thorns and not is_dead:
		Debug.event(debug_category, "%s fell on thorns" % name)
		take_hit(health, null, Vector2(0.0, BUMP_LIFT))


## Hit a wall or a ceiling at the speed `flying`: hurt once, and thrown back a little.
func _check_slam(flying: Vector2) -> void:
	for i in _body.get_slide_collision_count():
		var normal := _body.get_slide_collision(i).get_normal()
		if normal.y < -0.5 or -flying.dot(normal) < _slam.min_speed:
			continue  # the ground, or too slow
		var dealt := roundi(lerpf(slam_damage, charged_slam_damage, _slam.charge))
		_slam = {}
		if dealt <= 0:
			return
		var place := global_position + _body_middle() - normal * BODY_SIZE / 2.0
		_show_slam(place, normal, dealt, "the level")
		get_tree().call_group("spell_caster", "count_hits", 1)
		_hurt_around(place, [self])
		take_hit(dealt, null, flying.bounce(normal) * SLAM_BOUNCE)
		_hit_left = maxf(_hit_left, SLAM_STUN)
		return


## Bumps into the enemies in its way. Those that the same wind threw, or is about to, fly
## along with it and don't count.
func _check_bumps(flying: Vector2) -> void:
	var gust := instance_from_id(_gust) as WindSpell if is_instance_id_valid(_gust) else null
	for other: Enemy in get_tree().get_nodes_in_group("enemies"):
		if other == self or other.is_dead or other._gust == _gust:
			continue
		var offset := other.global_position - global_position
		if absf(offset.x) > BUMP_SIZE.x or absf(offset.y) > BUMP_SIZE.y:
			continue
		var speed := flying - (other._knock_velocity if other._knocked else Vector2.ZERO)
		if speed.length() < _slam.min_speed or speed.dot(offset) < 0.0 or gust and gust.will_catch(other):
			continue
		_show_slam((global_position + other.global_position) / 2.0 + _body_middle(), Vector2.ZERO, other.bump_damage, other.name)
		get_tree().call_group("spell_caster", "count_hits", 1)
		_hurt_around(global_position + _body_middle(), [self, other])
		other.take_hit(other.bump_damage, self,
			other.pushed(Vector2(flying.x * _slam.transfer, minf(flying.y, BUMP_LIFT))))
		other.arm_slam(_slam)
		_knock_velocity.x *= BUMP_KEEP
		if not _bumped:
			_bumped = true
			if bump_damage > 0:
				take_hit(bump_damage, other, _knock_velocity)
				_hit_left = maxf(_hit_left, SLAM_STUN)
			if is_dead:
				return


func _show_slam(at: Vector2, normal: Vector2, damage: int, what: String) -> void:
	Debug.event(debug_category, "%s slammed into %s" % [name, what])
	Impact.freeze(SLAM_FREEZE)
	Impact.shake(SLAM_SHAKE)
	var drawing := WindSlam.new()
	drawing.position = at
	drawing.normal = normal
	drawing.strong = damage >= STRONG_SLAM
	drawing.z_index = z_index + 1
	get_parent().add_child(drawing)


## The upgrade "impact": what it hits shakes the enemies around.
func _hurt_around(place: Vector2, but: Array) -> void:
	if not Run.has(&"impact"):
		return
	var blast := SpellBlast.new()
	blast.sheet = preload("res://assets/sprites/fire_burst.png")
	blast.modulate = Color(0.75, 0.95, 1.0, 0.6)
	blast.radius = Upgrades.IMPACT_RADIUS
	blast.position = place
	get_parent().add_child(blast)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var offset := enemy.global_position + _body_middle() - place
		if not enemy.is_dead and not enemy in but and offset.length() <= Upgrades.IMPACT_RADIUS:
			enemy.take_hit(Upgrades.IMPACT_DAMAGE, null, enemy.pushed(Vector2(Upgrades.IMPACT_PUSH.x * signf(offset.x), Upgrades.IMPACT_PUSH.y)))


## The upgrade "wildfire": hit by the fire, it burns for a while. It doesn't hurt, but the wind takes the
## flames to the others.
func ignite() -> void:
	if is_dead:
		return
	_burn_left = Upgrades.BURN_TIME
	if _flames == null:
		var spell := FLAMES.instantiate()
		_flames = spell.get_node("Trail").duplicate()
		spell.free()
		_flames.emission_sphere_radius = 6.0
		_flames.amount = 14
		_flames.position = _body_middle()
		_flames.show_behind_parent = false
		add_child(_flames)
	_flames.emitting = true


func spread_fire() -> void:
	if _burn_left <= 0.0:
		return
	_burn_left = 0.0
	Debug.event(debug_category, "%s spreads its fire" % name)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == self or enemy.is_dead \
				or enemy.global_position.distance_to(global_position) > Upgrades.BURN_RADIUS:
			continue
		var blast := SpellBlast.new()
		blast.sheet = preload("res://assets/sprites/fire_burst.png")
		blast.radius = 18.0
		blast.position = enemy.global_position + _body_middle()
		enemy.get_parent().add_child(blast)
		enemy.take_light_hit(Upgrades.FLAME_DAMAGE, self, 0.0)
		enemy.ignite()


func _update_burn(delta: float) -> void:
	if _flames and _flames.emitting:
		_burn_left -= delta
		_flames.emitting = _burn_left > 0.0 and not is_dead


func _body_middle() -> Vector2:
	return Vector2(0.0, -BODY_SIZE.y / 2.0)


func _is_on_thorns() -> bool:
	return _touches_hitbox(global_position + Vector2(0.0, -2.0),
		func(box: HitBox): return not box.is_fall and not box.parent_is_source)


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
	return _touches_hitbox(global_position, func(box: HitBox): return box.is_fall)


func _touches_hitbox(at: Vector2, which: Callable) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = at
	query.collision_mask = WORLD_MASK
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return get_world_2d().direct_space_state.intersect_point(query).any(
		func(touch): return touch.collider is HitBox and which.call(touch.collider))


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


## The fire's touch. Walls and ledges stop it.
func _slide_back(delta: float) -> void:
	if _nudge_left == 0.0 or _knocked:
		return
	var step := clampf(_nudge_left, -NUDGE_SPEED * delta, NUDGE_SPEED * delta)
	_nudge_left -= step
	var edge := Vector2(signf(step) * BODY_SIZE.x / 2.0 + step, 0.0)
	var middle := global_position + _body_middle()
	var below := Vector2(0.0, 4.0)
	var stands := _hits_world(global_position - below, global_position + below)
	if _hits_world(middle, middle + edge) \
			or stands and not _hits_world(global_position + edge - below, global_position + edge + below):
		_nudge_left = 0.0
		return
	global_position.x += step


func _apply_tuning() -> void:
	var old_max := max_health
	for property in TUNABLE:
		set(property, type_convert(Settings.tuning.get("%s/%s" % [debug_category, property], _untuned[property]), typeof(_untuned[property])))
	if max_health != old_max and not is_dead:
		health = maxi(roundi(health * float(max_health) / old_max), 1)  # as hurt as it was
	for child in get_children():
		if child is HitBox:
			child.damage = attack_damage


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


## Hurt in the middle of an attack that goes on (is_attacking()).
func _on_hit_unmoved() -> void:
	pass


## About to attack or attacking: the fire doesn't stop it.
func is_attacking() -> bool:
	return false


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
