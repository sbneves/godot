class_name Parry
extends Node
## Parrying with the wind (asked for by the owner, a test): wind cast just before an enemy's blow lands
## (WindSpell.parry_window, Enemy.strike_in()) doesn't throw the enemy. It leaves it helpless, and the
## game goes into slow motion for a while, for him to attack: any spell that hurts, not aimed, flies at
## that enemy whatever is in between, and is a critical hit (Enemy.take_critical()).
## Child of the Player. The numbers are in WindSpell and Enemy, all in Pause > Developer.

const SHAKE := 1.5
## The drawings, from tools/spell_fx/parry_fx.mjs (cells and origins also in render.mjs, PARRY_FX): the blow
## stopped, what goes around the shot that answers it (a loop, drawn by Spell) and where that shot lands.
## They have a colour and shapes of their own, of no element: any element may parry or answer.
const BURST := {sheet = preload("res://assets/sprites/parry_burst.png"), cell = Vector2(72, 72), origin = Vector2(36, 36), real_time = true,
	sound = preload("res://assets/sounds/parry.wav")}
const MARK := {sheet = preload("res://assets/sprites/parry_mark.png"), cell = Vector2(36, 22), origin = Vector2(26, 11)}
const CRITICAL := {sheet = preload("res://assets/sprites/parry_critical.png"), cell = Vector2(96, 80), origin = Vector2(40, 40), real_time = true,
	sound = preload("res://assets/sounds/parry_critical.wav")}
## The burst is this much nearer to the knight than the middle of the enemy: where they meet.
const MEETING := 7.0
## The sounds are made by tools/make_parry_sounds.py.
const PITCH_VARIATION := 0.03
const EFFECT_Z := 8  # in front of both
const CRITICAL_FREEZE := 0.12  # real seconds
const CRITICAL_SHAKE := 2.5
## The usual burst of the spell comes after that freeze: game seconds, very slow while it lasts.
const BLAST_WAIT := 0.03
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
	var place := enemy.global_position + Spell.ENEMY_MIDDLE
	place = place.move_toward(player.global_position + Player.BODY_MIDDLE, MEETING)
	_show(BURST, enemy, place)
	_slow_left = wind.slow_time
	_hit_left = 0.0
	Impact.shake(SHAKE)
	Impact.slow_motion(wind.slow_speed)
	# In slow motion the wait for the next shot would be a long one.
	for caster in get_tree().get_nodes_in_group("spell_caster"):
		caster.on_parry()


## The attack lands on `enemy`, flying toward `way`.
static func show_critical(enemy: Enemy, way: Vector2) -> void:
	_show(CRITICAL, enemy, enemy.global_position + Spell.ENEMY_MIDDLE).rotation = way.angle()
	Impact.freeze(CRITICAL_FREEZE)
	Impact.shake(CRITICAL_SHAKE)


static func _show(kind: Dictionary, enemy: Enemy, place: Vector2) -> FoeEffect:
	var effect := FoeEffect.play(kind, enemy.get_parent(), Vector2.ZERO)
	effect.global_position = place
	effect.z_index = EFFECT_Z
	# In the level: the sound outlives the drawing.
	var sound := AudioStreamPlayer2D.new()
	sound.stream = kind.sound
	sound.bus = &"SFX"
	sound.pitch_scale = randf_range(1.0 - PITCH_VARIATION, 1.0 + PITCH_VARIATION)
	sound.position = effect.position
	sound.autoplay = true
	sound.finished.connect(sound.queue_free)
	enemy.get_parent().add_child.call_deferred(sound)
	return effect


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
