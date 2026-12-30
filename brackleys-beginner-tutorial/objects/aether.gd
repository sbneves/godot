class_name Aether
extends Collectible
## The coin of the game: aether, loose in the levels or out of a chest. Flies to the hero when he passes near, with
## nothing solid between them, and adds its `value` to the score (GameState, where it is still called coins).
## Loose, it goes 10 px above the floor.

const SHEET := preload("res://assets/sprites/aether.png")
const MOTE := {sheet = preload("res://assets/sprites/aether_mote.png"), cell = Vector2(8, 8), origin = Vector2(4, 4)}
const TAKE := {sheet = preload("res://assets/sprites/aether_take.png"), cell = Vector2(40, 40), origin = Vector2(20, 20)}
const BIG_VALUE := 5
## How near he has to pass, in px, and how it flies to him.
const REACH := 44.0
const START_SPEED := 30.0
const ACCELERATION := 700.0
const TOP_SPEED := 460.0
const TOUCH := 9.0
const CHEST := Vector2(0.0, -11.0)  # the middle of the hero, from his feet
const WALLS := 1
const MOTE_EVERY := 0.05
const SOUND_TIME := 1.0
## Of their light, out of a chest: several together would hide him in white.
const CROWD_LIGHT := 0.3
const POP_GRAVITY := 420.0

@export var is_big := false
var value: int:
	get: return BIG_VALUE if is_big else 1
var _speed := 0.0
var _is_drawn := false
var _is_taken := false
var _mote_in := 0.0
## Out of a chest: thrown for this long, and then it goes to him wherever he is.
var _pop_left := 0.0
var _pop := Vector2.ZERO


func _init() -> void:
	look = {sheet = SHEET, cell = Vector2(36, 40), origin = Vector2(18, 22), row = 0, light = Color(0.72, 0.5, 1.0, 0.3), reach = 32.0}


func _ready() -> void:
	look.row = int(is_big)
	if is_big:
		look.reach = 44.0
	super()
	add_to_group("coins")  # game.gd counts them
	if GameState.was_done(get_path()):
		queue_free()  # picked up before the checkpoint, still counted in the total


func pop(velocity: Vector2, time: float) -> void:
	_pop = velocity
	_pop_left = time
	look.light.a *= CROWD_LIGHT


func _physics_process(delta: float) -> void:
	if _is_taken:
		return
	if _pop_left > 0.0:
		_pop_left -= delta
		_pop.y += POP_GRAVITY * delta
		position += _pop * delta
		_is_drawn = _pop_left <= 0.0
		return
	var hero := _hero()
	if hero == null:
		_speed = 0.0
		return
	var to := hero.global_position + CHEST
	var distance := global_position.distance_to(to)
	if not _is_drawn and (distance > REACH or distance > TOUCH and _is_blocked(to)):
		return
	if not _is_drawn or _speed == 0.0:
		_is_drawn = true
		_speed = START_SPEED
	_speed = minf(_speed + ACCELERATION * delta, TOP_SPEED)
	global_position = global_position.move_toward(to, _speed * delta)
	_mote_in -= delta
	if _mote_in <= 0.0:
		_mote_in = MOTE_EVERY
		FoeEffect.play(MOTE, get_parent(), position)
	if global_position.distance_to(to) <= TOUCH:
		_take(hero)


func _is_blocked(to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position, to, WALLS)
	ray.hit_from_inside = true
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _take(hero: Player) -> void:
	_is_taken = true
	Debug.event("coin", "%s picked up by %s" % [name, hero.name])
	GameState.mark_done(get_path())
	GameState.add_coins(value)
	play_take(TAKE.merged({row = look.row}), hero, CHEST)
	$PickupSound.play()
	hide()
	set_process(false)
	await get_tree().create_timer(SOUND_TIME, false).timeout
	queue_free()
