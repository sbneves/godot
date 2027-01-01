class_name WindSlash
extends WindSpell
## The wind in the attacking hand, a test (Settings.hands_swapped()): a blade of air that sweeps
## around in front of the knight, towards where he aims, and hurts. Each slash goes the other way:
## down, then up. Charging makes it longer and stronger. It doesn't throw the knight.
## What the wind does to the enemies stays: it pushes them (less), breaks their attacks, sends
## their projectiles back and, just before a blow lands, parries it (with the same numbers, "wind/parry"...).
## As it hurts, it can also be the attack that follows the parry.

@export var damage := 34
@export var charged_damage := 90
@export var slash_sheet: Texture2D

## Seconds until the blade gets to the other side, as in wind_slash.mjs.
const SWING_TIME := 0.12
## The numbers that it shares with the usual wind in the Developer menu.
const PARRY_KEYS: Array[String] = ["parry", "parry_window", "slow_time", "slow_speed"]

static var _last_side := -1.0

var _side := 1.0  # 1 = clockwise


func _ready() -> void:
	super()
	_last_side = -_last_side
	# Down first when he looks to either side.
	_side = _last_side * (-1.0 if direction.x < 0.0 else 1.0)


func apply_tuning() -> void:
	for key in PARRY_KEYS:
		if Settings.tuning.has("wind/" + key):
			var value: float = Settings.tuning["wind/" + key]
			set(key, value > 0.0 if get(key) is bool else value)
	super()


func is_attack() -> bool:
	return true


## Without the wall to push against, it just goes where he looks.
func unaimed_direction(_world: World2D, _from: Vector2) -> Vector2:
	return Vector2.ZERO


## It stays where it was cast, even when it follows a parry.
func _process(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	super(delta)
	# The one that he parried, even if it ended up a little too far.
	if _is_homing() and _age >= SWING_TIME / 2.0 and not homes_on.get_instance_id() in _caught:
		_catch(homes_on, signf(homes_on.global_position.x - global_position.x), 0.0)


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
		Parry.show_critical(enemy, global_position.direction_to(enemy.global_position + ENEMY_MIDDLE))
		enemy.take_critical(dealt, self, side)
		return
	if _is_parry(enemy.strike_in()):
		_parry(enemy)
		return
	enemy.spread_fire()
	var push := enemy_push.lerp(charged_enemy_push, charge)
	push.x *= side * lerpf(1.0, edge_strength, distance)
	enemy.take_hit(dealt, self, enemy.pushed(push))
	enemy.arm_slam({gust = get_instance_id(), charge = charge, min_speed = slam_min_speed, transfer = bump_transfer})
	if charge == 0.0:
		get_tree().call_group("spell_caster", "count_hits", 1)


func _draw_cone(world: World2D, origin: Vector2, reach: float, half: float) -> void:
	var drawing := WindSlashArc.new()
	drawing.sheet = slash_sheet
	drawing.setup(cone(world, origin, direction, charge), direction, reach, half, _side)
	drawing.position = origin
	drawing.z_index = z_index
	get_parent().add_child(drawing)
