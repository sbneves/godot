extends TouchScreenButton
## A magic button: one for fire (Aim) and one for wind (Jump, which is no longer
## a jump button but keeps the name because saved layouts use it).
## - Quick tap: casts a small spell when the finger lifts: fire straight ahead (or
##   to the nearest enemy, with auto-aim on),
##   wind down at the ground.
## - Hold: charges it; the rim of the button lights up meanwhile, and a ring beats around it at the end.
##   The spell drawn in the middle only moves under the finger, and grows with the charge; the button is a little
##   sunk meanwhile.
## - Drag out of the button, quickly or while charging: aims from the button's
##   center to the finger (actions <aim_prefix>_*); lifting the finger casts
##   there. Dragging back onto the button goes back to casting without aim.
##   Meanwhile a see-through disc shows around the button, with a small
##   crosshair where the finger points (kept inside the disc).
## - After a cast, a shade over the button drains away until it can cast again (fire).
## The charge, the line and the cast are in spell_caster.gd.
## The images are pixel art in the size of the game's pixels, drawn by
## tools/spell_fx/magic_buttons.mjs; texture_normal is the disc, and its size is the button's.
## The touch is tracked here because TouchScreenButton doesn't report drags.

## Which SpellCaster this button aims (the one with the same prefix).
@export var aim_prefix := "aim"
## The spell and its lit rim: rows of button_<element>.png.
@export var sheet: Texture2D
## Its row in the images that both buttons share: 0 = fire, 1 = wind. These two and the disc change with the
## element of the caster, when the hands are swapped.
@export var element := 0

const SHEETS: Array[Texture2D] = [preload("res://assets/sprites/button_fire.png"), preload("res://assets/sprites/button_wind.png")]
const DISCS: Array[Texture2D] = [preload("res://assets/sprites/button_fire_base.png"), preload("res://assets/sprites/button_wind_base.png")]
const WAIT := preload("res://assets/sprites/button_wait.png")
const AIM := preload("res://assets/sprites/button_aim.png")
const CROSSHAIR := preload("res://assets/sprites/button_crosshair.png")
const CHARGE := preload("res://assets/sprites/button_charge.png")
## As in magic_buttons.mjs. A pixel of the images is PIXEL units, as in the game (its camera zooms 4x).
const PIXEL := 4.0
const CELL := 48
const WAIT_CELL := 36
const AIM_CELL := 80
const CHARGE_CELL := 8
const COLUMNS := 12
const FPS := 15.0
const BEAT_ROW := 1
const LIT_ROW := 2
const ICON_ROW := 4
const LEVELS := 5
## Column of the drawing at rest, for each element: the movement begins there.
const STILL: Array[int] = [3, 0]
const STEPS := 24

## While aiming, the finger must come this far back in (share of the radius) to
## drop the aim, so a finger resting on the edge doesn't flicker.
const RETURN_RATIO := 0.7
## Slack for a press that starts on a corner, outside the drawn circle.
const CORNER_SLACK := 12.0
## How far the crosshair goes, in unscaled pixels (the button's radius is 72).
const RING_RADIUS := 156.0
const CHARGES_RADIUS := 92.0
## The button fades a little while aiming, so the disc stands out.
const AIMING_ALPHA := 0.6

@onready var ring: Node2D = $Ring  # Drawn behind the button.
@onready var crosshair: Node2D = $Crosshair

var _finger := -1
var _time := 0.0
## What is drawn now: how charged the spell is (0 to LEVELS - 1; -1 = not pressed), its frame, steps of the lit rim
## and of the cooldown, charges.
var _drawn: Array = []
## Charges left and the part of the next one (-1 = not used).
var _charges_drawn := -1.0
var _cooldown_drawn := 0.0
var _aiming := false
var _direction := Vector2.ZERO
## Distance from the center at which the finger counts as out of the button.
var _exit_radius := 0.0


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	for part in [ring, crosshair]:
		part.position = _middle()
		part.hide()
	ring.draw.connect(_draw_ring)
	crosshair.draw.connect(_draw_crosshair)


func _exit_tree() -> void:
	_reset()


func _process(delta: float) -> void:
	var caster := _caster()
	if caster and caster.element != element:
		element = caster.element
		sheet = SHEETS[element]
		texture_normal = DISCS[element]
		_drawn = []
		ring.queue_redraw()
	_time = fmod(_time + delta, COLUMNS / FPS) if _finger != -1 else STILL[element] / FPS
	_charges_drawn = caster.charges + caster.charge_progress() if caster and caster.uses_charges() else -1.0
	_cooldown_drawn = caster.cooldown_left() if caster else 0.0
	var charge: float = caster.charge() if caster and _finger != -1 else 0.0
	var now := [floori(charge * (LEVELS - 1)) if _finger != -1 else -1, int(_time * FPS + 0.01) % COLUMNS, ceili(charge * STEPS),
		ceili(_cooldown_drawn * STEPS), snappedf(_charges_drawn, 0.25)]
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _draw() -> void:
	# With no touchscreen the button itself hides texture_normal (visibility_mode), but not this.
	if _drawn.is_empty() or not DisplayServer.is_touchscreen_available():
		return
	var level: int = _drawn[0]
	_draw_cell(self, sheet, CELL, Vector2i(int(level >= 0), 0), _middle())
	var lit: int = _drawn[2]
	if lit > 0:
		@warning_ignore("integer_division")
		_draw_cell(self, sheet, CELL, Vector2i((lit - 1) % COLUMNS, LIT_ROW + (lit - 1) / COLUMNS), _middle())
	if level >= 0:
		_draw_cell(self, sheet, CELL, Vector2i(_drawn[1], ICON_ROW + level), _middle())
	if level == LEVELS - 1:
		_draw_cell(self, sheet, CELL, Vector2i(_drawn[1], BEAT_ROW), _middle())
	# The part still to wait, like the hand of a clock.
	if _drawn[3] > 0:
		_draw_cell(self, WAIT, WAIT_CELL, Vector2i(_drawn[3] - 1, 0), _middle())
	if _charges_drawn >= 0.0:
		_draw_charges(_caster())


## A dot for each charge, over the button; the next one to come back fills up.
func _draw_charges(caster: Node) -> void:
	for i: int in caster.max_charges():
		var angle: float = -PI / 2.0 + (i - (caster.max_charges() - 1) / 2.0) * 0.42
		var full := clampf(_drawn[4] - i, 0.0, 1.0)
		_draw_cell(self, CHARGE, CHARGE_CELL, Vector2i(int(full * 4.0), element),
			_middle() + (Vector2.from_angle(angle) * CHARGES_RADIUS).snapped(Vector2.ONE * PIXEL))


## Draws a square cell of an image with its middle at `at`, in the size of the game's pixels.
func _draw_cell(on: CanvasItem, image: Texture2D, cell: int, which: Vector2i, at: Vector2) -> void:
	var size := Vector2.ONE * cell
	on.draw_texture_rect_region(image, Rect2(at - size * PIXEL / 2.0, size * PIXEL), Rect2(Vector2(which) * cell, size))


func _middle() -> Vector2:
	return texture_normal.get_size() / 2.0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _finger == -1 and is_visible_in_tree() and _rect().has_point(event.position):
				_finger = event.index
				_exit_radius = maxf(_radius(), _from_center(event.position).length() + CORNER_SLACK)
				Debug.event("touch", "%s button pressed" % aim_prefix)
				var caster := _caster()
				if caster:
					caster.press()
		elif event.index == _finger:
			if event.canceled:
				_reset()
			else:
				_release()
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag(_from_center(event.position))


func _drag(offset: Vector2) -> void:
	if offset.length() > (_radius() * RETURN_RATIO if _aiming else _exit_radius):
		_aiming = true
		_direction = offset.normalized()
		_press_aim(_direction)
		_show_aim(true)
		# The parts are children, so they already scale with the button.
		crosshair.position = ring.position + (offset / scale).limit_length(RING_RADIUS)
	elif _aiming:
		_stop_aiming()
		_exit_radius = _radius()


func _release() -> void:
	var direction := _direction if _aiming else Vector2.ZERO
	_finger = -1
	_stop_aiming()
	queue_redraw()
	var caster := _caster()
	if caster:
		caster.release(direction)


## Forgets the current touch without casting.
func _reset() -> void:
	if _finger == -1:
		return
	_finger = -1
	_stop_aiming()
	queue_redraw()
	var caster := _caster()
	if caster:
		caster.drop_button()


func _stop_aiming() -> void:
	if _aiming:
		_aiming = false
		_show_aim(false)
		_press_aim(Vector2.ZERO)


func _press_aim(direction: Vector2) -> void:
	for a in [["_left", -direction.x], ["_right", direction.x],
			["_up", -direction.y], ["_down", direction.y]]:
		if a[1] > 0.0:
			Input.action_press(aim_prefix + a[0], a[1])
		else:
			Input.action_release(aim_prefix + a[0])


func _show_aim(on: bool) -> void:
	ring.visible = on
	crosshair.visible = on
	self_modulate.a = AIMING_ALPHA if on else 1.0


func _draw_ring() -> void:
	_draw_cell(ring, AIM, AIM_CELL, Vector2i(0, element), Vector2.ZERO)


func _draw_crosshair() -> void:
	_draw_cell(crosshair, CROSSHAIR, CROSSHAIR.get_width(), Vector2i.ZERO, Vector2.ZERO)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_reset()


func _caster() -> Node:
	for caster in get_tree().get_nodes_in_group("spell_caster"):
		if caster.aim_prefix == aim_prefix:
			return caster
	return null


func _rect() -> Rect2:
	return Rect2(global_position, texture_normal.get_size() * scale)


func _radius() -> float:
	return _rect().size.x / 2.0


func _from_center(point: Vector2) -> Vector2:
	return point - _rect().get_center()
