class_name FireFlight
extends Spell
## The fire in the moving hand, a test (Settings.hands_swapped()): the knight catches fire and flies
## straight in one direction for a moment (Player.fly()), burning the enemies he goes through.
## Nothing hurts him meanwhile (asked for by the owner), unless `untouchable` is off.
## Parry, a perfect dodge (asked for by the owner): a blow that lands, up to `parry_window` after he starts, on
## any point of his way, the place he left too, whatever the direction he flies in, or that his flames meet, is
## stopped (parry.gd), or a projectile sent back to who threw it. He flies on, and nothing hurts him in that flight,
## `untouchable` or not (asked for by the owner).
## Charging makes the flight longer and the burn stronger. Once until he lands or gets to another
## wall (Player.can_fly()). This node goes along with him: the flames and the burning.
## Not aimed: up, leaning to the side he runs to; on a wall, up and away from it.

## Seconds in flight, at `speed`: a quick cast is as high as a jump.
@export var flight_time := 0.25
@export var charged_flight_time := 0.45
## To each enemy he touches, once per flight. 0 = none.
@export var damage := 12
@export var charged_damage := 25
## Whether nothing hurts him while he flies, and for SAFE_AFTER seconds more, to get out of an enemy.
@export var untouchable := true

const SAFE_AFTER := 0.15
## Not aimed, from the horizontal, while he runs or holds on to a wall.
const LEAN := 50.0
## Distance between the middle of his body and the one of an enemy that burns.
const TOUCH := 15.0
## The same for the blow that the flames stop: as far as they are drawn.
const PARRY_TOUCH := 26.0
## The numbers of the parry are the ones of the wind, in the Developer menu too.
const PARRY_KEYS: Array[String] = ["parry", "parry_window", "slow_time", "slow_speed"]
## What they feel, compared to the touch of the fire.
const KNOCKBACK := 1.3
## The drawings, from tools/spell_fx/fire_flight.mjs (cells also in render.mjs, FLIGHT_FX). The
## rows of SHEET: behind him and in front of him.
const SHEET := preload("res://assets/sprites/fire_flight.png")
const CELL := Vector2(64, 44)
const ORIGIN := Vector2(44, 22)
## The middle of his drawing, taller than the circle that collides.
const DRAWN_MIDDLE := Vector2(0, -11)
const FPS := 30.0
const PUFF := {sheet = preload("res://assets/sprites/fire_flight_puff.png"), cell = Vector2(24, 28), origin = Vector2(12, 18)}
const PUFF_STRIDE := 9.0  # px flown between two puffs

var _path := PackedVector2Array()  # his way, from where he starts
var _burned := {}  # instance ids of the enemies
var _puff_at := Vector2.INF
var _layers: Array[Node2D] = []


func _ready() -> void:
	for z in [4, 6]:  # he is 5
		var layer := Node2D.new()
		layer.z_as_relative = false
		layer.z_index = z
		layer.draw.connect(_draw_layer.bind(layer, _layers.size()))
		_layers.append(layer)
		add_child(layer)
	_play_sound(cast_sound)
	if light_reach > 0.0:
		shed_light(self, light_reach)
	_path = knight.predict_flight(direction * speed, flight(charge))
	_path = _path.slice(0, ceili(flight(charge) * Engine.physics_ticks_per_second) + 1)  # what comes after isn't flight
	knight.fly(direction * speed, flight(charge), SAFE_AFTER if untouchable else -1.0)
	_follow()


func apply_tuning() -> void:
	for key in PARRY_KEYS:
		if Settings.tuning.has("wind/" + key):
			var value: float = Settings.tuning["wind/" + key]
			set(key, value > 0.0 if get(key) is bool else value)
	super()


func parry_look() -> Dictionary:
	return Parry.FIRE_BURST


func _physics_process(delta: float) -> void:
	_age += delta
	_follow()
	_meet_blows()
	if not knight.is_flying():
		Debug.event("spell", "flight over at %s, burned %d" % [global_position.round(), _burned.size()])
		if burst_light_reach > 0.0:
			shed_light(get_parent(), burst_light_reach, BURST_LIGHT_TIME, position)
		queue_free()
		return
	if global_position.distance_to(_puff_at) >= PUFF_STRIDE:
		_puff_at = global_position
		FoeEffect.play(PUFF, get_parent(), knight.position + DRAWN_MIDDLE)
	var dealt := roundi(lerpf(damage, charged_damage, charge))
	if dealt <= 0:
		return
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead or enemy.is_helpless() or enemy.get_instance_id() in _burned \
				or enemy.global_position.distance_to(global_position - ENEMY_MIDDLE) > TOUCH:
			continue
		_burned[enemy.get_instance_id()] = true
		_play_sound(burst_sound)
		enemy.take_light_hit(dealt, self, signf(direction.x), KNOCKBACK)
		if Run.has(&"wildfire"):
			enemy.ignite()


## The blows that land on his way, or that the flames reach, just in time.
func _meet_blows() -> void:
	if not parry or _age > parry_window or not knight.can_act():
		return
	for shot: Node2D in get_tree().get_nodes_in_group("enemy_projectiles"):
		if shot.has_method("parried") and _is_met(shot, shot.global_position) and shot.parried():
			Parry.show_return(shot, parry_look())
			knight.protect_flight(SAFE_AFTER)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead or enemy.is_helpless() or not _is_met(enemy, enemy.global_position + ENEMY_MIDDLE):
			continue
		_parry(enemy)
		knight.protect_flight(SAFE_AFTER)


## `foe`: an enemy or a projectile, with its middle at `middle`.
func _is_met(foe: Node2D, middle: Vector2) -> bool:
	return foe.strikes(_path, parry_window - _age) \
		or _is_parry(foe.strike_in(), _age) and middle.distance_to(global_position) <= PARRY_TOUCH


func _process(_delta: float) -> void:
	_follow()
	for layer in _layers:
		layer.visible = knight.is_flying()
		layer.queue_redraw()


func _follow() -> void:
	global_position = knight.global_position + Player.BODY_MIDDLE
	if knight.velocity:
		rotation = knight.velocity.angle()  # along a wall or the floor, if he hits one
	for layer in _layers:
		layer.global_position = knight.global_position + DRAWN_MIDDLE


func _draw_layer(layer: Node2D, row: int) -> void:
	var columns := int(SHEET.get_width() / CELL.x)
	layer.draw_texture_rect_region(SHEET, Rect2(-ORIGIN, CELL), Rect2(Vector2(int(_age * FPS) % columns, row) * CELL, CELL))


func flight(at_charge: float) -> float:
	return lerpf(flight_time, charged_flight_time, at_charge)


func is_attack() -> bool:
	return false


func can_cast() -> bool:
	return knight.can_fly()


func aim(_world: World2D, from: Vector2, way: Vector2, at_charge: float) -> Dictionary:
	return {position = from, hit = false, target = null, area = PackedVector2Array(), strip = PackedVector2Array(),
		recoil = way * speed if can_cast() else Vector2.ZERO, flight_time = flight(at_charge)}


func unaimed_direction(_world: World2D, _from: Vector2) -> Vector2:
	var side := -knight.slide_side() if knight.slide_side() else knight.steering()
	return Vector2(side * cos(deg_to_rad(LEAN)), -sin(deg_to_rad(LEAN))) if side else Vector2.UP
