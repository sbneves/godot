class_name GameCamera
extends Camera2D
## The camera, a child of the knight. It shows more of what is ahead of him than behind him, and
## looks up or down while he stands still and holds the stick that way.
## - Ahead: `look_ahead` px towards the side he faces, as in Cave Story or Hyper Light Drifter.
##   It only changes sides once the turn is for real (_update_side()): a quick turn, or climbing
##   from wall to wall, must not swing the screen.
## - Up and down: on the ground, not running, with the stick held for `look_delay` s, as in
##   Hollow Knight. Moving, leaving the ground or being hurt brings it back.
## Everything here moves `position`; `offset` belongs to the shake (autoload Impact), and the
## limits of the level still hold. The values change live in Pause > Developer (tab Movement).

## The exported values that the Developer menu changes, saved as "camera/<property>".
const TUNING_PREFIX := "camera/"
const TUNABLE: Array[String] = ["look_ahead", "look_ahead_speed", "turn_delay", "turn_distance",
	"look_up_down", "look_delay"]
## How far up or down the stick has to be held.
const STICK_MIN := 0.5
## Slower than this he stands still, px/s.
const STILL_SPEED := 5.0

@export var look_ahead := 50.0
## How fast it gets there, sideways and up or down: higher = sooner.
@export var look_ahead_speed := 4.0
## Before it follows a turn: seconds on the ground, or px flown that way in the air.
@export var turn_delay := 0.15
@export var turn_distance := 48.0
@export var look_up_down := 50.0
@export var look_delay := 0.3

## The side it shows more of: -1 left, 1 right.
var side := 1.0
## Where it looks now: -1 up, 1 down, 0 none.
var look := 0.0
## How far from him it is, without the speed that `_physics_process()` adds.
var _lead := Vector2.ZERO
var _turn_time := 0.0
var _turn_from := 0.0
var _look_way := 0.0
var _look_time := 0.0
var _defaults := {}

@onready var player: Player = get_parent()
@onready var _rest := position


func _ready() -> void:
	for property in TUNABLE:
		_defaults[property] = get(property)
	Settings.tuning_changed.connect(_apply_tuning)
	_apply_tuning()


## Goes to its place at once: at the start of a level, or when he is moved.
func snap() -> void:
	side = _facing()
	look = 0.0
	_look_time = 0.0
	_lead = Vector2(side * look_ahead, 0.0)
	position = _rest + _lead
	reset_smoothing()


## The value of a TUNABLE without the changes of the Developer menu.
func default_value(property: String) -> float:
	return _defaults[property]


func _apply_tuning() -> void:
	for property in TUNABLE:
		set(property, Settings.tuning.get(TUNING_PREFIX + property, _defaults[property]))


func _physics_process(delta: float) -> void:
	_update_side(delta)
	_update_look(delta)
	_lead = _lead.lerp(Vector2(side * look_ahead, look * look_up_down), 1.0 - exp(-look_ahead_speed * delta))
	# The smoothing leaves the camera behind whoever runs, and he would see less ahead the faster
	# he goes: this makes up for it. Not for a throw, which is faster than his run.
	var run := clampf(player.velocity.x * side, 0.0, player.stats.speed) * side if look_ahead > 0.0 else 0.0
	position = _rest + _lead + Vector2(run / position_smoothing_speed, 0.0)


func _update_side(delta: float) -> void:
	var facing := _facing()
	# Sliding down a wall he has his back to it, and a hit turns him: neither is his choice.
	if facing == side or player.slide_side() != 0.0 or not player.can_act():
		_turn_time = 0.0
		_turn_from = player.global_position.x
		return
	_turn_time = _turn_time + delta if player.is_on_floor() else 0.0
	if _turn_time >= turn_delay and player.is_on_floor() \
			or (player.global_position.x - _turn_from) * facing >= turn_distance:
		side = facing
		Debug.event("camera", "ahead to the %s" % ("left" if side < 0.0 else "right"))


func _update_look(delta: float) -> void:
	var stick := Input.get_axis("move_up", "move_down")
	var way := signf(stick) if absf(stick) >= STICK_MIN else 0.0
	if not player.can_act() or not player.is_on_floor() or player.steering() != 0.0 \
			or absf(player.velocity.x) > STILL_SPEED:
		way = 0.0
	if way != _look_way:
		_look_way = way
		_look_time = 0.0
	_look_time += delta
	var now := way if _look_time >= look_delay else 0.0
	if now != look:
		look = now
		Debug.event("camera", "looks %s" % ("up" if look < 0.0 else "down" if look > 0.0 else "ahead"))


## Where he goes, or the side he is turned to when he stands: aiming back while he runs
## doesn't count.
func _facing() -> float:
	var way := player.steering()
	if way != 0.0:
		return way
	return -1.0 if player.animated_sprite.flip_h else 1.0
