class_name Parry
extends Node
## Parrying with the wind (asked for by the owner, a test): wind cast just before an enemy's blow lands
## (WindSpell.parry_window, Enemy.strike_in()) doesn't throw the enemy. It leaves it helpless, and the
## game goes into slow motion for a while, for him to attack: any spell that hurts, not aimed, flies at
## that enemy whatever is in between, and is a critical hit (Enemy.take_critical()).
## Child of the Player. The numbers are in WindSpell and Enemy, all in Pause > Developer.

const SHAKE := 1.5
## Game seconds that the enemy stays helpless after his attack leaves, for it to arrive.
const HIT_TIME := 1.0

var _enemies: Array[Enemy] = []
var _slow_left := 0.0  # real seconds
var _hit_left := 0.0

@onready var player: Player = get_parent()


## `enemy` was about to strike and the wind stopped it.
func start(enemy: Enemy, wind: WindSpell) -> void:
	if enemy.is_dead or enemy.is_helpless():
		return
	Debug.event("parry", "%s parried" % enemy.name)
	enemy.be_parried()
	_enemies.append(enemy)
	_slow_left = wind.slow_time
	_hit_left = 0.0
	Impact.shake(SHAKE)
	Impact.slow_motion(wind.slow_speed)
	# In slow motion the wait for the next shot would be a long one.
	for caster in get_tree().get_nodes_in_group("spell_caster"):
		caster.on_parry()


## The enemy that his attack goes to, the nearest one, or null.
func target() -> Enemy:
	var best: Enemy = null
	for enemy in _helpless():
		if best == null or _distance(enemy) < _distance(best):
			best = enemy
	return best


## He attacked: back to normal speed.
func on_attack() -> void:
	if _slow_left > 0.0:
		_slow_left = 0.0
		_hit_left = HIT_TIME
		Impact.slow_motion(1.0)


func _process(delta: float) -> void:
	if _enemies.is_empty():
		return
	if _slow_left > 0.0:
		_slow_left -= delta / Engine.time_scale
	else:
		_hit_left -= delta
	if _slow_left <= 0.0 and _hit_left <= 0.0 or not player.can_act() or _helpless().is_empty():
		_end()


func _exit_tree() -> void:
	_end()


func _end() -> void:
	if _enemies.is_empty():
		return
	for enemy in _helpless():
		enemy.recover_from_parry()
	_enemies.clear()
	_slow_left = 0.0
	_hit_left = 0.0
	Impact.slow_motion(1.0)
	Debug.event("parry", "over")


func _helpless() -> Array:
	return _enemies.filter(func(enemy): return is_instance_valid(enemy) and enemy.is_helpless())


func _distance(enemy: Enemy) -> float:
	return enemy.global_position.distance_to(player.global_position)
