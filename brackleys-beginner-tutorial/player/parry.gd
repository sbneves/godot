class_name Parry
extends Node
## Parrying with the moving hand (asked for by the owner, a test): the wind or, with the hands swapped, the
## flames of his flight, cast just before an enemy's blow lands (Spell.parry_window, Enemy.strike_in()), don't
## throw or burn the enemy. They leave it helpless, and the
## game goes into slow motion for a while, for him to attack: a spell of the attacking hand, not aimed, goes to
## that enemy whatever is in between, and is a critical hit (Enemy.take_critical()).
## Each element has its own critical hit (asked for by the owner): the fire flies there; the wind takes
## him there, to slash it (WindSlash).
## Several parried at once: he gets an attack for each one. The slow motion stays, its time starting over,
## and each attack goes to one that has none on its way yet (asked for by the owner).
## A projectile parried goes back to who threw it, a critical hit, and there is no slow motion (asked for
## by the owner): BoneShot.parried().
## Child of the Player. The numbers are in Spell and Enemy, all in Pause > Developer.

const SHAKE := 1.5
## The drawings, from tools/spell_fx/parry_fx.mjs (cells and origins also in render.mjs, PARRY_FX): the blow
## stopped, the shot that answers it (a loop, drawn by FireSpell) and where that shot lands.
const BURST := {sheet = preload("res://assets/sprites/parry_burst.png"), cell = Vector2(72, 72), origin = Vector2(36, 36), real_time = true,
	sound = preload("res://assets/sounds/parry.wav")}
const BOLT := {sheet = preload("res://assets/sprites/parry_bolt.png"), cell = Vector2(36, 18), origin = Vector2(29, 9)}
const CRITICAL := {sheet = preload("res://assets/sprites/parry_critical.png"), cell = Vector2(96, 80), origin = Vector2(40, 40), real_time = true,
	sound = preload("res://assets/sounds/parry_critical.wav")}
## The same with the other element: the blow stopped by the fire, and the critical hit of the wind.
const FIRE_BURST := {sheet = preload("res://assets/sprites/parry_burst_fire.png"), cell = Vector2(72, 72), origin = Vector2(36, 36), real_time = true,
	sound = preload("res://assets/sounds/parry.wav")}
const WIND_CRITICAL := {sheet = preload("res://assets/sprites/parry_critical_wind.png"), cell = Vector2(96, 80), origin = Vector2(40, 40), real_time = true,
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
## lands_on(): seconds between two looks, and px that a blow may miss him by.
const STEP := 1.0 / 60.0
const NEAR := 3.0

var _enemies: Array[Enemy] = []
var _slow_left := 0.0  # real seconds
var _hit_left := 0.0
var _slow_time := 0.0
var _attacks_left := 0
var _attacked := {}  # instance ids of the ones an attack is flying to

@onready var player: Player = get_parent()


## `enemy` was about to strike and `spell` stopped it.
func start(enemy: Enemy, spell: Spell) -> void:
	if enemy.is_dead or enemy.is_helpless():
		return
	Debug.event("parry", "%s parried" % enemy.name)
	enemy.be_parried()
	_enemies.append(enemy)
	var place := enemy.global_position + Spell.ENEMY_MIDDLE
	place = place.move_toward(player.global_position + Player.BODY_MIDDLE, MEETING)
	_show(spell.parry_look(), enemy, place)
	_slow_time = spell.slow_time
	_slow_left = _slow_time
	_attacks_left += 1
	_hit_left = 0.0
	Impact.shake(SHAKE)
	Impact.slow_motion(spell.slow_speed)
	_ready_casters()


## A projectile was sent back to who threw it.
static func show_return(shot: Node2D, look: Dictionary) -> void:
	Debug.event("parry", "%s parried" % shot.name)
	_show(look, shot, shot.global_position)
	Impact.shake(SHAKE)


## Whether a blow lands on a point of `path`, places of the knight, in the next `within` seconds.
## `blow_at`: where it hurts that many seconds from now (Rect2, empty = nowhere). `is_blocked`: whether
## something between two places stops it.
static func lands_on(path: PackedVector2Array, within: float, blow_at: Callable, is_blocked: Callable) -> bool:
	var last := Vector2.INF
	for i in int(within / STEP + 0.001) + 1:
		var blow: Rect2 = blow_at.call(i * STEP)
		if not blow.has_area():
			continue
		var middle := blow.get_center()
		if last.is_finite() and is_blocked.call(last, middle):
			return false
		last = middle
		blow = blow.grow(Player.BODY_RADIUS + NEAR)
		for place in path:
			if blow.has_point(place + Player.BODY_MIDDLE):
				return true
	return false


## In slow motion the wait for the next shot would be a long one.
func _ready_casters() -> void:
	for caster in get_tree().get_nodes_in_group("spell_caster"):
		caster.on_parry()


## The attack lands on `enemy`, flying toward `way`.
static func show_critical(enemy: Enemy, way: Vector2, look := CRITICAL) -> void:
	_show(look, enemy, enemy.global_position + Spell.ENEMY_MIDDLE).rotation = way.angle()
	Impact.freeze(CRITICAL_FREEZE)
	Impact.shake(CRITICAL_SHAKE)


static func _show(kind: Dictionary, beside: Node2D, place: Vector2) -> FoeEffect:
	var effect := FoeEffect.play(kind, beside.get_parent(), Vector2.ZERO)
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
	beside.get_parent().add_child.call_deferred(sound)
	return effect


## The enemy that his attack goes to, the nearest one with none on its way, or null.
func target() -> Enemy:
	var best: Enemy = null
	for enemy in _waiting():
		if best == null or _distance(enemy) < _distance(best):
			best = enemy
	return best


## He attacked, `enemy` if it was a parried one. Back to normal speed, unless there are others to attack.
func on_attack(enemy: Enemy) -> void:
	if enemy:
		_attacked[enemy.get_instance_id()] = true
	if _slow_left > 0.0:
		_attacks_left -= 1
		if _attacks_left > 0 and _waiting():
			_slow_left = _slow_time
			_ready_casters()
			return
		_slow_left = 0.0
		_hit_left = HIT_TIME
		Impact.slow_motion(1.0)


func _process(delta: float) -> void:
	if _enemies.is_empty():
		return
	if _slow_left > 0.0:
		# The time to choose the next one, so not while an attack is on its way. It runs during the
		# rest of his flight too (asked for by the owner).
		if _helpless().size() == _waiting().size():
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
	_attacked.clear()
	_attacks_left = 0
	_slow_left = 0.0
	_hit_left = 0.0
	Impact.slow_motion(1.0)
	Debug.event("parry", "over")


func _helpless() -> Array:
	return _enemies.filter(func(enemy): return is_instance_valid(enemy) and enemy.is_helpless())


func _waiting() -> Array:
	return _helpless().filter(func(enemy): return not _attacked.has(enemy.get_instance_id()))


func _distance(enemy: Enemy) -> float:
	return enemy.global_position.distance_to(player.global_position)
