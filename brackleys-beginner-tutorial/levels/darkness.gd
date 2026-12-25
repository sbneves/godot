class_name Darkness
extends Node2D
## Makes a level dark: its scenery (every sprite with `scenery`, which uses darkness.gdshader)
## only shows its colors near a light. The lights are all lamps (objects/lamp.gd): the candles
## of the level, the magic in the hero's hands, which this node carries for him, and the
## spells he casts (Spell.shed_light()).

## Has to be the `scenery_material` of the Level too, for its platforms.
@export var scenery: ShaderMaterial
## The hero's hands: how far their fire reaches, and how much farther with a full charge.
@export var hand_reach := 92.0
@export var charge_reach := 56.0

const MAX_LIGHTS := 12  # as in the shader
const FIRE_HAND := Vector2(8.0, -13.0)
const WIND_HAND := Vector2(-14.0, -10.0)
## Light of the element that each hand holds when nothing is being cast.
const FIRE_STRENGTH := 0.85
const WIND_STRENGTH := 0.6
const WIND_REACH := 0.6  # of the fire's
## How fast they change, per second (1 = from nothing to everything).
const CHANGE := 7.0

var _fire: Lamp
var _wind: Lamp


func _ready() -> void:
	process_priority = 90  # after the hero has moved
	_fire = _hand_lamp(Lamp.FIRE)
	_wind = _hand_lamp(Lamp.WIND)


func _process(delta: float) -> void:
	_follow_hero(delta)
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var lamps: Array[Lamp] = []
	for lamp: Lamp in get_tree().get_nodes_in_group("lamps"):
		if lamp.strength > 0.0 and view.grow(lamp.reach).has_point(lamp.global_position):
			lamps.append(lamp)
	var lights := PackedVector4Array()
	var time := Time.get_ticks_msec() * 0.001
	# The newest first: if there are too many, the oldest spells go out.
	lamps.reverse()
	for lamp in lamps.slice(0, MAX_LIGHTS):
		var side := -1.0 if lamp.is_wind else 1.0
		lights.append(Vector4(lamp.global_position.x, lamp.global_position.y,
			lamp.reach * _flicker(time, lamp.global_position.x), lamp.strength * side))
	scenery.set_shader_parameter("light_count", lights.size())
	if not lights.is_empty():
		lights.resize(MAX_LIGHTS)
		scenery.set_shader_parameter("lights", lights)


func _follow_hero(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	var hero: Hero = player.get_node("AnimatedSprite2D/Hero")
	_fire.carrier = hero
	_wind.carrier = hero
	var shine := hero.shine()
	var side := Vector2(hero.side(), 1.0)
	_fire.global_position = player.global_position + FIRE_HAND * side
	_wind.global_position = player.global_position + WIND_HAND * side
	var reach := (hand_reach + charge_reach * hero.charge())
	# With both hands on the wind it is the only light he has, so it reaches as far.
	var wind_reach := reach * lerpf(WIND_REACH, 1.0, clampf(shine.y - 1.0, 0.0, 1.0))
	_fire.reach = reach
	_wind.reach = lerpf(_wind.reach, wind_reach, minf(CHANGE * delta, 1.0))
	_fire.strength = move_toward(_fire.strength, FIRE_STRENGTH * minf(shine.x, 1.0), CHANGE * delta)
	_wind.strength = move_toward(_wind.strength, WIND_STRENGTH * lerpf(shine.y, 1.4, clampf(shine.y - 1.0, 0.0, 1.0)), CHANGE * delta)


## No two flames together: `at` is where it is.
static func _flicker(time: float, at: float) -> float:
	return 1.0 + 0.025 * sin(time * 17.0 + at * 0.01) + 0.015 * sin(time * 31.0 + at * 0.02)


func _hand_lamp(glow: Color) -> Lamp:
	var lamp := Lamp.new()
	lamp.glow = glow
	lamp.is_wind = glow == Lamp.WIND
	lamp.strength = 0.0
	add_child(lamp)
	return lamp
