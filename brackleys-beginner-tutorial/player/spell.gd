class_name Spell
extends Node2D
## Base for every spell the knight casts (see spell_caster.gd). As it is here, it
## is a projectile (the fire); the wind overrides that (wind_spell.gd). It flies
## straight and bursts on the first thing it touches: an enemy (the parent of an
## area, with take_hit()), a wall, the ground or a platform. The burst affects everything around the point of impact, the
## knight included. Out of range it fizzles without a burst.
## Holding the button charges the spell (`charge`, 0 to 1): the drawing of the
## projectile, the area and the effect grow, but never what it can bump into
## (`hit_radius`).
## Both the flight and the aim line of spell_caster.gd use trace(), so the line
## shows exactly where the spell will burst.
## A new spell extends this script and overrides the functions at the end, with
## a scene that has the Trail and Burst particles (see fire_spell.gd/.tscn).

const WORLD_MASK := 1
## From an enemy's origin (its feet) to its middle.
const ENEMY_MIDDLE := Vector2(0.0, -6.0)
## Drawn size of the projectile without charge and fully charged.
const SMALL_SCALE := 0.8
const CHARGED_SCALE := 1.6
## Pitch and volume of the sounds, without charge and fully charged. The pitch
## also varies a little at random, so repeated casts don't sound the same.
const SOUND_PITCH := Vector2(1.25, 0.85)
const SOUND_VOLUME_DB := Vector2(-7.0, 0.0)
const SOUND_PITCH_VARIATION := 0.06
const BURST_LIGHT_TIME := 1.1
## The projectile of a quick cast is drawn leaving the hand that throws it,
## and joins its real way in this many seconds.
const FROM_HAND_TIME := 0.1

## It starts this far ahead of the knight.
@export var muzzle := 8.0
@export var speed := 220.0
## How far from the knight it goes before it fades, px.
@export var max_distance := 260.0
## Size of the projectile for walls and enemies, the same with any charge.
@export var hit_radius := 3.0
## Radius of the burst: a quick cast gets one or two enemies, a charged one a
## whole group.
@export var radius := 18.0
@export var charged_radius := 52.0
## Seconds to charge it in full (after SpellCaster's CHARGE_DELAY).
@export var charge_time := 0.8
## Seconds from one cast to the next.
@export var cooldown := 0.25
## Whether holding the button only starts to charge it after the cooldown, so a charged cast
## waits for it too. The button shows the wait (ui/magic_button.gd).
@export var charge_waits := false
## Its name in the Developer menu's changes ("fire" -> "fire/radius"...).
@export var tuning_name := ""
## The frames of the burst (see spell_blast.gd).
@export var blast_sheet: Texture2D

## Parry, a test (parry.gd), only for the spells of the moving hand: an enemy whose blow would land this many
## seconds after the cast, or sooner, is left helpless by it.
@export var parry := false
@export var parry_window := 0.15
## The slow motion that follows: how long it lasts, in real seconds, and the speed of the game.
@export var slow_time := 1.5
@export var slow_speed := 0.25

## How far it shines in a dark level: the projectile, and what it leaves where it ends.
@export var light_reach := 0.0
@export var burst_light_reach := 0.0

## Optional sounds of the cast and of the burst. Charged, they are lower and
## louder.
@export var cast_sound: AudioStream
@export var burst_sound: AudioStream

var direction := Vector2.RIGHT
var charge := 0.0
## Player.off_floor_time() when it was cast, set by the caster.
var off_floor_time := INF
## Player.can_air_push() when it was cast, set by the caster.
var can_air_push := false
## From where it starts to the hand that threw it (zero = no such hand), set by the caster. Only for the drawing.
var from_hand := Vector2.ZERO
## The enemy left helpless by a parry: it flies there, through anything. Set by the caster.
var homes_on: Enemy
## Who casts it. Set by the caster, also in the spell that it never casts.
var knight: Player
var _age := 0.0
var _done := false

@onready var trail: CPUParticles2D = get_node_or_null("Trail")
@onready var burst: CPUParticles2D = get_node_or_null("Burst")


func _ready() -> void:
	scale = Vector2.ONE * lerpf(SMALL_SCALE, CHARGED_SCALE, charge)
	_place_drawing()
	_play_sound(cast_sound)
	if light_reach > 0.0:
		shed_light(self, light_reach)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if _is_homing():
		return
	var path := trace(get_world_2d(), global_position, direction, speed * delta, hit_radius)
	global_position = path.position
	if path.hit:
		var target: Node = path.target
		_burst_at(global_position, target)
		_fizzle("hit %s" % (target.name if target else &"the level"), false)
		return
	_age += delta
	if _age >= (max_distance - muzzle) / speed:
		_fizzle("out of range")


func _is_homing() -> bool:
	return is_instance_valid(homes_on) and homes_on.is_helpless()


func _fly_home(step: float) -> void:
	var offset := homes_on.global_position + ENEMY_MIDDLE - global_position
	if offset.length() > step + hit_radius:
		direction = offset.normalized()
		global_position += direction * step
		return
	global_position += offset.limit_length(step)
	_burst_at(global_position, homes_on)
	_fizzle("hit %s, parried" % homes_on.name, false)


func _process(delta: float) -> void:
	if not _done and _is_homing():
		# As fast as ever if it is still slow motion, with others to attack; here, because then
		# there are few physics frames.
		delta /= Impact.speed()
		_age += delta
		_fly_home(speed * delta)
	_place_drawing()
	queue_redraw()


## Moves the trail and the projectile, not the spell, from the hand to the real way.
func _place_drawing() -> void:
	if trail:
		trail.position = _drawn_at()


func _drawn_at() -> Vector2:
	return from_hand * maxf(0.0, 1.0 - _age / FROM_HAND_TIME) / scale


func _draw() -> void:
	if _done:
		return
	# Drawn as if flying to the right.
	draw_set_transform(_drawn_at(), direction.angle())
	_draw_bolt()


## Slides a circle of `size` along the way of a spell and stops it at the first
## wall or living enemy. Returns `position` (where it stops), `hit` (false = got
## to the end) and `target` (the enemy hit, or null for the level).
static func trace(world: World2D, from: Vector2, way: Vector2, distance: float, size: float) -> Dictionary:
	var space := world.direct_space_state
	var motion := way * distance
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = size
	query.shape = circle
	query.collision_mask = WORLD_MASK
	query.collide_with_areas = true
	var ignored: Array[RID] = []
	# Each round finds one obstacle, or adds things that spells fly through
	# (coins, killzone, dead enemies) to `ignored` and looks again.
	for i in 32:
		query.exclude = ignored
		query.transform = Transform2D(0.0, from)
		query.motion = Vector2.ZERO
		var stop := from
		var touched := space.intersect_shape(query)
		if touched.is_empty():
			query.motion = motion
			var reach := space.cast_motion(query)
			if reach[1] >= 1.0:
				break
			stop = from + motion * reach[0]
			# A hair further, to touch whatever stopped it.
			query.transform = Transform2D(0.0, from + motion * reach[1] + way * 0.1)
			query.motion = Vector2.ZERO
			touched = space.intersect_shape(query)
			if touched.is_empty():
				return {position = stop, hit = true, target = null}
		var hit_level := false
		for touch in touched:
			if touch.collider is Area2D:
				var target: Node = touch.collider.get_parent()
				if target.has_method("take_hit") and not target.get("is_dead"):
					return {position = stop, hit = true, target = target}
				ignored.append(touch.rid)
			else:
				hit_level = true
		if hit_level:
			return {position = stop, hit = true, target = null}
	return {position = from + motion, hit = false, target = null}


## Puts the Developer menu's changes (Settings.tuning) over the values of the
## scene.
func apply_tuning() -> void:
	for key: String in Settings.tuning:
		var property := key.trim_prefix(tuning_name + "/")
		if property == key or not property in self:
			continue
		var value: float = Settings.tuning[key]
		var current = get(property)
		if current is Vector2:
			# The number is the sideways part; the lift keeps the proportion.
			set(property, current * (value / current.x))
		elif current is bool:
			set(property, value > 0.0)
		else:
			set(property, value)
	Run.improve_spell(self)


## What the aim preview shows of a cast from `from` toward `way`:
## - `position` and `hit`: where it ends, and whether something stops it there.
## - `target`: the enemy it stops at, or null.
## - `area`: the outline of what it affects, a tip and its far side; empty = a
##   circle of blast_radius() around `position`.
## - `strip`: the outline of what it also affects along the surface it meets, if
##   any and if it is to be shown.
## - `recoil`: the speed it would throw the knight at (zero = it wouldn't).
func aim(world: World2D, from: Vector2, way: Vector2, _at_charge: float) -> Dictionary:
	var path := trace(world, from, way, max_distance, hit_radius)
	return {position = path.position, hit = path.hit, target = path.target, area = PackedVector2Array(),
		strip = PackedVector2Array(), recoil = Vector2.ZERO}


## Where it goes from `from` when the player doesn't aim, if what is around calls for
## a direction of its own. Zero = the usual one (SpellCaster.default_direction).
func unaimed_direction(_world: World2D, _from: Vector2) -> Vector2:
	return Vector2.ZERO


## Radius of the burst for a given charge.
func blast_radius(at_charge: float) -> float:
	return lerpf(radius, charged_radius, at_charge)


## `direct`: the enemy that was hit, if any. It is always affected in full, and
## thrown the way the spell was flying.
func _burst_at(center: Vector2, direct: Node) -> void:
	var size := blast_radius(charge)
	var blast := SpellBlast.new()
	blast.sheet = blast_sheet
	blast.radius = size
	blast.position = center
	blast.z_index = z_index
	if direct and direct == homes_on:
		blast.wait = Parry.BLAST_WAIT
	get_parent().add_child(blast)
	_play_sound(burst_sound)
	if burst_light_reach > 0.0:
		shed_light(blast.get_parent(), burst_light_reach + size, BURST_LIGHT_TIME, center)

	var hits := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead:
			continue
		var offset := enemy.global_position + ENEMY_MIDDLE - center
		if enemy == direct:
			hits += 1
			_affect_enemy(enemy, signf(direction.x), 0.0)
		elif _reaches(center, offset, size):
			hits += 1
			_affect_enemy(enemy, signf(offset.x), offset.length() / size)
	if charge == 0.0:
		get_tree().call_group("spell_caster", "count_hits", hits)
	Debug.event("spell", "burst at %s radius %.0f charge %.2f hit %d" % [
		center.round(), size, charge, hits])

	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		# Measured from where he casts, so shooting straight down throws him
		# straight up.
		var offset := player.cast_origin() - center
		if _reaches(center, offset, size):
			_affect_player(player, offset.normalized() if offset.length() > 1.0 else -direction)


## A light that goes with `parent`, or stays at `at` and goes out in `time`. Only in a dark
## level, where nothing else shows the way.
func shed_light(parent: Node, reach: float, time := 0.0, at := Vector2.ZERO) -> void:
	if Level.current_scenery_material == null:
		return
	var lamp := Lamp.new()
	lamp.reach = reach
	lamp.fade_time = time
	lamp.position = at
	parent.add_child(lamp)


## In the level, because the sound outlives the spell.
func _play_sound(stream: AudioStream) -> void:
	if stream == null:
		return
	var sound := AudioStreamPlayer2D.new()
	sound.stream = stream
	sound.bus = &"SFX"
	sound.pitch_scale = lerpf(SOUND_PITCH.x, SOUND_PITCH.y, charge) \
		* randf_range(1.0 - SOUND_PITCH_VARIATION, 1.0 + SOUND_PITCH_VARIATION)
	sound.volume_db = lerpf(SOUND_VOLUME_DB.x, SOUND_VOLUME_DB.y, charge)
	sound.position = position
	sound.autoplay = true
	sound.finished.connect(sound.queue_free)
	# Deferred: the level may still be adding the spell itself.
	get_parent().add_child.call_deferred(sound)


## Near enough, and with no wall in between.
func _reaches(center: Vector2, offset: Vector2, size: float) -> bool:
	return offset.length() <= size and ray(get_world_2d(), center, center + offset).is_empty()


## Where the level stops a straight line, or empty.
static func ray(world: World2D, from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, WORLD_MASK)
	return world.direct_space_state.intersect_ray(query)


## `sparks`: the loose sparks of a spell that ends without a burst. A burst has its
## own, which stay inside the area.
func _fizzle(reason: String, sparks := true) -> void:
	if _done:
		return
	_done = true
	if reason:
		Debug.event("spell", "fizzled (%s) at %s" % [reason, global_position.round()])
	queue_redraw()
	trail.emitting = false
	burst.emitting = sparks
	# Let the trail and the sparks finish before freeing the node.
	get_tree().create_timer(burst.lifetime, false).timeout.connect(queue_free)


## Whether a blow that lands in `strike_in` seconds, `age` seconds after the cast, was met in time.
func _is_parry(strike_in: float, age: float) -> bool:
	return parry and age + strike_in <= parry_window


func _parry(enemy: Enemy) -> void:
	if knight.can_act():
		knight.parry.start(enemy, self)


# --- for subclasses ----------------------------------------------------------

## Whether it hurts: only then it can be the attack that follows a parry (parry.gd).
func is_attack() -> bool:
	return true


## The drawing and sound of a parry with this element.
func parry_look() -> Dictionary:
	return Parry.BURST


## Whether he can cast it now, besides the cooldown.
func can_cast() -> bool:
	return true


## Draws the projectile around the origin, pointing right. Called every frame.
func _draw_bolt() -> void:
	pass


## An enemy caught in the burst. `side`: -1/1, the way it is thrown (0 =
## straight up). `distance`: 0 at the center of the burst, 1 at its edge.
func _affect_enemy(_enemy: Enemy, _side: float, _distance: float) -> void:
	pass


## The knight caught in his own burst. `away`: direction from it to him.
func _affect_player(_player: Player, _away: Vector2) -> void:
	pass
