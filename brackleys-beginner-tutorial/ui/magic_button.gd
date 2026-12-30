extends TouchScreenButton
## A magic button: one for fire (Aim) and one for wind (Jump, which is no longer
## a jump button but keeps the name because saved layouts use it).
## - Quick tap: casts a small spell when the finger lifts: fire straight ahead (or
##   to the nearest enemy, with auto-aim on),
##   wind down at the ground.
## - Hold: charges it; an arc around the button fills up meanwhile.
## - Drag out of the button, quickly or while charging: aims from the button's
##   center to the finger (actions <aim_prefix>_*); lifting the finger casts
##   there. Dragging back onto the button goes back to casting without aim.
##   Meanwhile a see-through disc shows around the button, with a small
##   crosshair where the finger points (kept inside the disc).
## - After a cast, a shade over the button drains away until it can cast again (fire).
## The charge, the line and the cast are in spell_caster.gd.
## The touch is tracked here because TouchScreenButton doesn't report drags.

## Which SpellCaster this button aims (the one with the same prefix).
@export var aim_prefix := "aim"
## Aim disc; matches the spell's trajectory line.
@export var aim_color := Color(1.0, 0.7, 0.35)

## While aiming, the finger must come this far back in (share of the radius) to
## drop the aim, so a finger resting on the edge doesn't flicker.
const RETURN_RATIO := 0.7
## Slack for a press that starts on a corner, outside the drawn circle.
const CORNER_SLACK := 12.0
## Aim disc and crosshair, in unscaled pixels (the button's radius is 72).
const RING_RADIUS := 156.0
const RING_WIDTH := 4.0
const CROSSHAIR_RADIUS := 17.0
## The arc that fills up with the charge, just inside the button's border.
const CHARGE_RADIUS := 64.0
const CHARGE_WIDTH := 8.0
## The shade of the cooldown.
const COOLDOWN_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const CHARGES_RADIUS := 92.0
## The button fades a little while aiming, so the disc stands out.
const AIMING_ALPHA := 0.6

@onready var ring: Node2D = $Ring  # Drawn behind the button.
@onready var crosshair: Node2D = $Crosshair

var _finger := -1
## Charges left and the part of the next one, as last drawn (-1 = not used).
var _charges_drawn := -1.0
var _cooldown_drawn := 0.0
var _aiming := false
var _direction := Vector2.ZERO
## Distance from the center at which the finger counts as out of the button.
var _exit_radius := 0.0


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	for part in [ring, crosshair]:
		part.position = texture_normal.get_size() / 2.0
		part.hide()
	ring.draw.connect(_draw_ring)
	crosshair.draw.connect(_draw_crosshair)


func _exit_tree() -> void:
	_reset()


func _process(_delta: float) -> void:
	var caster := _caster()
	var charges: float = caster.charges + caster.charge_progress() if caster and caster.uses_charges() else -1.0
	var cooldown: float = caster.cooldown_left() if caster else 0.0
	if _finger != -1 or charges != _charges_drawn or cooldown != _cooldown_drawn:
		_cooldown_drawn = cooldown
		_charges_drawn = charges
		queue_redraw()


func _draw() -> void:
	if _cooldown_drawn > 0.0:
		_draw_cooldown()
	if _charges_drawn >= 0.0:
		_draw_charges(_caster())
	var caster := _caster() if _finger != -1 else null
	if caster == null or caster.charge() == 0.0:
		return
	var amount: float = caster.charge()
	draw_arc(texture_normal.get_size() / 2.0, CHARGE_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * amount, 64,
		Color.WHITE if amount == 1.0 else aim_color, CHARGE_WIDTH, true)


## The part still to wait, like the hand of a clock.
func _draw_cooldown() -> void:
	var radius := texture_normal.get_width() / 2.0
	# An arc as thick as the radius: a slice of the disc.
	draw_arc(texture_normal.get_size() / 2.0, radius / 2.0, -PI / 2.0 - TAU * _cooldown_drawn, -PI / 2.0, 48,
		COOLDOWN_COLOR, radius)


## A dot for each charge, over the button; the next one to come back fills up.
func _draw_charges(caster: Node) -> void:
	var middle := texture_normal.get_size() / 2.0
	for i: int in caster.max_charges():
		var angle: float = -PI / 2.0 + (i - (caster.max_charges() - 1) / 2.0) * 0.36
		var at := middle + Vector2.from_angle(angle) * CHARGES_RADIUS
		draw_circle(at, 11.0, Color(0.0, 0.0, 0.0, 0.6), true, -1.0, true)
		var full := clampf(_charges_drawn - i, 0.0, 1.0)
		if full > 0.0:
			draw_circle(at, 8.0 * sqrt(full), aim_color if full == 1.0 else Color(aim_color, 0.5), true, -1.0, true)
		draw_arc(at, 10.0, 0.0, TAU, 24, Color(aim_color, 0.8), 2.0, true)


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
	ring.draw_circle(Vector2.ZERO, RING_RADIUS, Color(aim_color, 0.22), true, -1.0, true)
	ring.draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 96, Color(aim_color, 0.9), RING_WIDTH, true)


func _draw_crosshair() -> void:
	crosshair.draw_circle(Vector2.ZERO, CROSSHAIR_RADIUS, Color(0, 0, 0, 0.35), true, -1.0, true)
	crosshair.draw_arc(Vector2.ZERO, CROSSHAIR_RADIUS, 0.0, TAU, 32, Color.WHITE, 3.0, true)
	crosshair.draw_circle(Vector2.ZERO, 3.5, Color.WHITE, true, -1.0, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		crosshair.draw_line(d * (CROSSHAIR_RADIUS - 6.0), d * (CROSSHAIR_RADIUS + 8.0), Color.WHITE, 3.0, true)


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
