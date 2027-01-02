class_name WindSlash
extends WindSpell
## The wind in the attacking hand, a test (Settings.hands_swapped()): a blade of air that sweeps
## around in front of the knight, towards where he aims, and hurts. Each slash goes the other way:
## down, then up. Charging makes it longer and stronger. It doesn't throw the knight.
## It pushes the enemies (less than the other wind) and sends their projectiles back, but one that is
## attacking is only hurt and goes on (asked for by the owner), unless `breaks_attacks`. It never
## parries: that is for the moving hand (asked for by the owner).
## The attack that follows a parry (asked for by the owner): not aimed, the wind carries him in a dash to the
## helpless enemy, through anything, and there he slashes it, a critical hit. The blow pushes the others
## around a little, out of his way, so that nothing hurts him right after it (asked for by the owner).

@export var damage := 34
@export var charged_damage := 90
## Whether it stops and pushes an enemy in the middle of an attack.
@export var breaks_attacks := false
@export var slash_sheet: Texture2D
## Of the dash to the one he parried, px per real second: as fast in slow motion.
@export var dash_speed := 700.0
## The critical hit pushes the enemies this near to it, px, away from him, without hurting them: px/s, to the
## side and up. Each one feels it by its weight (Enemy.pushed()).
@export var critical_radius := 56.0
@export var critical_push := Vector2(190, -130)

## Seconds until the blade gets to the other side, as in wind_slash.mjs.
const SWING_TIME := 0.12
## The dash ends this far from the enemy, from feet to feet.
const STAND_OFF := 18.0
## The air it leaves behind, from tools/spell_fx/parry_fx.mjs (cell also in render.mjs, PARRY_FX), and the
## px between one and the next.
const DASH := {sheet = preload("res://assets/sprites/wind_dash.png"), cell = Vector2(48, 28), origin = Vector2(30, 14), real_time = true}
const DASH_STRIDE := 11.0

static var _last_side := -1.0

var _side := 1.0  # 1 = clockwise
var _dashing := false
var _dash_side := 0.0  # of the enemy that he comes from
var _dash_at := Vector2.INF  # the last piece of its trail


func _ready() -> void:
	super()
	_last_side = -_last_side
	_choose_swing()
	if _is_homing():
		_dashing = true
		_dash_side = -1.0 if direction.x > 0.0 else 1.0
		knight.start_lunge()
		Debug.event("spell", "dashes to %s" % homes_on.name)


## Down first when he looks to either side.
func _choose_swing() -> void:
	_side = _last_side * (-1.0 if direction.x < 0.0 else 1.0)


func can_cast() -> bool:
	return not knight.is_lunging()


func is_attack() -> bool:
	return true


## Without the wall to push against, it just goes where he looks.
func unaimed_direction(_world: World2D, _from: Vector2) -> Vector2:
	return Vector2.ZERO


## The dash: here, because in slow motion there are few physics frames.
func _process(delta: float) -> void:
	if not _dashing:
		return
	if not _is_homing() or not knight.is_lunging():
		_end_dash()  # a slash like any other, wherever he is
		return
	var goal := _beside(homes_on)
	var from := knight.global_position
	knight.global_position = from.move_toward(goal, dash_speed * delta / Impact.speed())
	_leave_trail(from, knight.global_position)
	if knight.global_position.distance_to(goal) < 0.5:
		_end_dash()
		direction = global_position.direction_to(homes_on.global_position + ENEMY_MIDDLE)
		_choose_swing()
		_catch(homes_on, -_dash_side, 0.0)


func _end_dash() -> void:
	_dashing = false
	knight.end_lunge()
	global_position = knight.cast_origin()


## Where he stands to slash it: on the side he comes from if he fits there, or on the other one.
func _beside(enemy: Enemy) -> Vector2:
	var query := PhysicsShapeQueryParameters2D.new()
	var body := CircleShape2D.new()
	body.radius = Player.BODY_RADIUS - 0.5
	query.shape = body
	query.collision_mask = WORLD_MASK
	for side: float in [_dash_side, -_dash_side]:
		var place := enemy.global_position + Vector2(side * STAND_OFF, -1.0)
		query.transform = Transform2D(0.0, place + Player.BODY_MIDDLE)
		if get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty() \
				and ray(get_world_2d(), enemy.global_position + ENEMY_MIDDLE, place + Player.BODY_MIDDLE).is_empty():
			return place
	return enemy.global_position + Vector2(0.0, -1.0)


func _leave_trail(from: Vector2, to: Vector2) -> void:
	if _dash_at == Vector2.INF:
		_dash_at = from
	var way := _dash_at.direction_to(to)
	while _dash_at.distance_to(to) >= DASH_STRIDE:
		_dash_at += way * DASH_STRIDE
		var air := FoeEffect.play(DASH, get_parent(), Vector2.ZERO)
		air.global_position = _dash_at + FireFlight.DRAWN_MIDDLE
		air.rotation = way.angle()
		air.z_index = knight.z_index - 1


func _physics_process(delta: float) -> void:
	if not _dashing:
		super(delta)


## What the blade has passed over by now.
func _touches_cone(offset: Vector2, reach: float, half: float) -> bool:
	if not super(offset, cone_length(charge) if reach > 0.0 else 0.0, half):
		return false
	var slack := asin(minf(ENEMY_SIZE / maxf(offset.length(), ENEMY_SIZE), 1.0))
	return direction.angle_to(offset) * _side <= lerpf(-half, half, swing(_age)) + slack


## How far around it is, 0 to 1, `age` seconds after the cast.
static func swing(age: float) -> float:
	var left := 1.0 - clampf(age / SWING_TIME, 0.0, 1.0)
	return 1.0 - left * left


func _affect_enemy(enemy: Enemy, side: float, distance: float) -> void:
	var dealt := roundi(lerpf(damage, charged_damage, charge))
	if enemy.is_helpless():
		Parry.show_critical(enemy, global_position.direction_to(enemy.global_position + ENEMY_MIDDLE), Parry.WIND_CRITICAL)
		enemy.take_critical(dealt, self, side)
		_push_around(enemy)
		return
	enemy.spread_fire()
	if enemy.is_attacking() and not breaks_attacks and dealt < enemy.health:
		enemy.take_light_hit(dealt, self, side)
	else:
		var push := enemy_push.lerp(charged_enemy_push, charge)
		push.x *= side * lerpf(1.0, edge_strength, distance)
		enemy.take_hit(dealt, self, enemy.pushed(push))
		enemy.arm_slam({gust = get_instance_id(), charge = charge, min_speed = slam_min_speed, transfer = bump_transfer})
	if charge == 0.0:
		get_tree().call_group("spell_caster", "count_hits", 1)


## It stops their attacks too: a blow on its way would still land. Walls protect them, and the ones he parried
## stay where they are, for their own critical hit.
func _push_around(target: Enemy) -> void:
	var middle := target.global_position + ENEMY_MIDDLE
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == target or enemy.is_dead or enemy.is_helpless():
			continue
		var place := enemy.global_position + ENEMY_MIDDLE
		if place.distance_to(middle) > critical_radius or ray(get_world_2d(), middle, place):
			continue
		_caught[enemy.get_instance_id()] = true  # not by the rest of this slash
		# Seen from him, right beside it: one in between would land on him.
		var away := signf(place.x - knight.global_position.x)
		if away == 0.0:
			away = signf(middle.x - knight.global_position.x)
		enemy.take_hit(0, self, enemy.pushed(Vector2(critical_push.x * away, critical_push.y)))


func _draw_cone(world: World2D, origin: Vector2, reach: float, half: float) -> void:
	var drawing := WindSlashArc.new()
	drawing.sheet = slash_sheet
	drawing.setup(cone(world, origin, direction, charge), direction, reach, half, _side)
	drawing.position = origin
	drawing.z_index = z_index
	get_parent().add_child(drawing)
