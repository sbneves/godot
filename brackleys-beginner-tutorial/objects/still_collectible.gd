class_name StillCollectible
extends Collectible
## What stays where it is until the hero comes for it: soul embers, taken at a touch, and runes, when he stands still
## on them for a moment, as in front of the doors of a run (run/room_door.gd). They only come out of chests (chest.gd). The node is on the floor,
## and the drawing floats just over it, at the height of his body.

const HOLD := preload("res://assets/sprites/collect_hold.png")
const HOLD_CELL := Vector2(32, 32)
const HOLD_STEPS := 24
const HOLD_TIME := 0.7
const AREA := Vector2(9.0, 8.0)
## How near is a touch, from his feet: a little more than the drawing.
const TOUCH := Vector2(12.0, 20.0)
const STILL := 12.0  # px/s
const PALE := 0.45
## Out of a chest: up, and then it falls to its place.
const OUT_TIME := 0.6
const OUT_ARC := 22.0
const SOUND := preload("res://assets/sounds/power_up.wav")
const SOUND_DB := -6.0

## Where the drawing floats, from the floor.
var rest := Vector2.ZERO
## Taken at a touch, with no wait.
var by_touch := false
## The row of the ring in HOLD, and where its middle is from the drawing's origin.
var hold_row := 0
var hold_at := Vector2.ZERO
var _held := 0.0
var _is_taken := false
## Coming out of a chest: 0 to 1. `_from`: where from, as `offset`.
var _out := 1.0
var _from := Vector2.ZERO


func _ready() -> void:
	super()
	offset = rest
	if GameState.was_done(get_path()):
		queue_free()


## Out of the mouth of a chest, `from` this node.
func come_out(from: Vector2) -> void:
	_from = from
	_out = 0.0
	offset = from


func _physics_process(delta: float) -> void:
	if _is_taken:
		return
	if _out < 1.0:
		_out = minf(_out + delta / OUT_TIME, 1.0)
		offset = (_from.lerp(rest, _out) - Vector2(0.0, 4.0 * OUT_ARC * _out * (1.0 - _out))).round()
		return
	var hero := _hero()
	var can := hero != null and _can_take(hero)
	modulate.a = 1.0 if can else PALE
	var away := (hero.global_position - global_position).abs() if hero else Vector2.INF
	if by_touch:
		if can and away.x <= TOUCH.x and away.y <= TOUCH.y:
			_held = HOLD_TIME
	elif can and away.x <= AREA.x and away.y <= AREA.y and hero.can_act() and hero.is_on_floor() and absf(hero.velocity.x) < STILL:
		_held += delta
	else:
		_held = maxf(_held - 3.0 * delta, 0.0)
	if _held >= HOLD_TIME:
		_is_taken = true
		_held = 0.0
		GameState.mark_done(get_path())
		Debug.event("collect", "%s taken" % name)
		var sound := AudioStreamPlayer.new()
		sound.stream = SOUND
		sound.bus = &"SFX"
		sound.volume_db = SOUND_DB
		sound.finished.connect(sound.queue_free)
		get_parent().add_child(sound)
		sound.play()
		_take(hero)


func _draw() -> void:
	super()
	if _held > 0.0:
		draw_cell(HOLD, HOLD_CELL, HOLD_CELL / 2.0, mini(int(_held / HOLD_TIME * HOLD_STEPS), HOLD_STEPS - 1), hold_row, hold_at)


## Overridden: whether it is of any use to him now. It is pale when it isn't.
func _can_take(_player: Player) -> bool:
	return true


## Overridden: what it does. It has to free itself.
func _take(_player: Player) -> void:
	queue_free()
