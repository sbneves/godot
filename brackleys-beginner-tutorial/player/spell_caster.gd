extends Node2D
## Lets the knight cast one kind of spell. Lives as a child of the Player; it
## only asks the player `can_act()`. The Player has one per element: FireCaster
## and WindCaster, each with its own spell and actions.
## Both work the same way:
## - A quick press and release casts a small spell to where it goes without
##   aiming: straight ahead (away from the wall he slides down), or `default_direction` (the wind goes down, or at a wall
##   next to him in the air: see WindSpell.unaimed_direction()).
## - Holding charges it (a ball of energy grows between his hands, see hero.gd), aiming or not:
##   released, it has a bigger area and a stronger effect (see Spell.charge).
## - Aiming (actions <aim_prefix>_left/right/up/down) sends it in that direction.
## - With `can_auto_aim` and the option on (Settings.fire_auto_aim), a spell that is
##   not aimed goes to the nearest enemy on the screen that it can hit.
## - After a parry (parry.gd), a spell that hurts and is not aimed goes to the parried enemy.
## - Aiming or charging shows a dotted line with the path and the area it affects:
##   the circle of the burst where the fire ends on something, the cone of the
##   wind. When it will throw him, yellow dots show his
##   whole flight and a ring where he lands. A quick press shows nothing.
## Input: `cast_action` and the aim actions, press()/release() from the
## element's button on touch (ui/magic_button.gd), or `mouse_button` on desktop:
## pressing it is like pressing the touch button, dragging the mouse away from
## where it was pressed aims (as dragging out of the button does), letting go
## casts. A click without dragging casts without aiming, or, with
## `quick_click_at_cursor`, a quick click casts toward the cursor.
## With the hands swapped, a test (Settings.hands_swapped()), each element moves to the other button
## and becomes another spell: `swapped_spell_scene`. The mouse buttons stay with their elements.
## No aiming or casting while hurt or dead, nor casting before the spell's `cooldown` is over.

## Cast, with that charge (hero.gd shows it).
signal casted(direction: Vector2, charge: float)

## The spell to cast: a scene whose script extends Spell.
@export var spell_scene: PackedScene
## Its element, a row in the sheets: 0 = fire, 1 = wind.
@export var element := 0
@export var aim_prefix := "aim"
@export var cast_action := "attack"
## Where it goes without aiming, quick or charged. Zero = the way he faces.
@export var default_direction := Vector2.ZERO
## Trajectory line.
@export var line_color := Color(1.0, 0.7, 0.35, 0.9)
## The mouse button that works like this element's touch button (none = no mouse).
@export var mouse_button := MOUSE_BUTTON_NONE
## A quick mouse click (no drag, no charge) casts from the knight toward the
## cursor instead of the default direction.
@export var quick_click_at_cursor := false
## Whether the player's auto-aim option (Settings.fire_auto_aim) works on it.
@export var can_auto_aim := false
## Optional sound while charging, a loop: pitch and volume rise with the charge.
@export var charge_sound: AudioStream
## With the hands swapped: the spell, and the values of the properties with these names.
@export var swapped_spell_scene: PackedScene
@export var swapped := {}

## How strong the aim_* input must be (0..1) to count as aiming.
const AIM_THRESHOLD := 0.5
## The ball of energy and the line start this far ahead of the knight.
const MUZZLE := 8.0
## Trajectory line: dots every DOT_GAP px up to the bolt's range or a wall.
const DOT_GAP := 6.0
const DOT_RADIUS := 1.0
## His predicted flight: a dot every so many physics frames, in a color that
## stands out from the wind.
const FLIGHT_DOT_FRAMES := 3
const FLIGHT_COLOR := Color(1.0, 0.88, 0.35)
const BODY_MIDDLE := Vector2(0.0, -6.0)

## Mouse: how far (viewport pixels) it must be dragged from where it was pressed
## to aim, and how close it must come back to stop aiming.
const MOUSE_AIM_START := 40.0
const MOUSE_AIM_RETURN := 28.0

## Auto-aim: from an enemy's middle to its head, tried when the edge of the platform
## it stands on covers the middle.
const AUTO_AIM_HEAD := Vector2(0.0, -5.0)

## Held for less than this is a quick cast; the charge is full after the spell's
## `charge_time` more.
const CHARGE_DELAY := 0.25
## Less than this doesn't use a charge, and counts as a quick cast.
const MIN_CHARGE := 0.2

## Pitch and volume of the charge sound when it starts and when it is full.
const CHARGE_PITCH := Vector2(0.7, 1.5)
const CHARGE_VOLUME_DB := Vector2(-24.0, -7.0)
## Fade when it stops, so it doesn't click.
const CHARGE_FADE := 0.08

var _is_swapped := false
var _cooldown := 0.0
var _holding := false
var _hold_time := 0.0
var _button_held := false  # by the touch button
var _aiming := false
var _aim_dir := Vector2.RIGHT
var _line_dir := Vector2.RIGHT
## Where the line ends, in local coordinates (range end, first wall or enemy).
var _line_end := Vector2.ZERO
var _line_hits := false
## Outline of a cone, in local coordinates (empty = a circle at the line's end),
## the speed it would throw him at (see Spell.aim()) and his flight then.
var _line_area := PackedVector2Array()
var _line_strip := PackedVector2Array()
var _line_recoil := Vector2.ZERO
var _flight := PackedVector2Array()
## Seconds that the spell carries him (FireFlight), at the speed `_line_recoil`.
var _flight_time := 0.0
## Mouse: held on the game (not on a menu), where it went down (viewport
## coordinates), where it is now and the aim it gives (zero = not aimed).
var _mouse_held := false
var _mouse_origin := Vector2.ZERO
var _mouse_pos := Vector2.ZERO
var _mouse_aim := Vector2.ZERO
var _charge_player: AudioStreamPlayer
## With FireSpell.uses_charges: the ones left, and the hits towards the next one.
var charges := 0
var _hits := 0
## The second shot of the upgrade "twin_fire": when and where to.
var _twin_left := 0.0
var _twin_dir := Vector2.ZERO
var _charge_fade: Tween
## Never cast, only to read the values: the spell as it is now (range, burst
## radius...) and as it is in its scene, without the Developer menu's changes.
@onready var player: Player = get_parent()
@onready var _probe: Spell = _new_spell()
@onready var base_spell: Spell = spell_scene.instantiate()
## The same of `swapped_spell_scene`.
@onready var base_swapped_spell: Spell = swapped_spell_scene.instantiate()
## The values that `swapped` replaces.
@onready var _usual := {}
@onready var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
@onready var hero: Hero = sprite.get_node("Hero")


func _ready() -> void:
	add_to_group("spell_caster")
	z_index = 10
	Settings.tuning_changed.connect(_on_tuning_changed)
	Run.upgrades_changed.connect(_on_tuning_changed)
	_usual = _values_of(swapped)
	_place_in_hand()
	charges = max_charges()
	if charge_sound:
		_charge_player = AudioStreamPlayer.new()
		_charge_player.name = "ChargeSound"
		_charge_player.stream = charge_sound
		_charge_player.bus = &"SFX"
		add_child(_charge_player)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _probe:
			_probe.free()
		if base_spell:
			base_spell.free()
		if base_swapped_spell:
			base_swapped_spell.free()
	elif what == NOTIFICATION_PAUSED and _mouse_held:
		# Let go on the pause menu or not: nothing is cast.
		_drop_mouse()
		drop_button()


func _unhandled_input(event: InputEvent) -> void:
	# Touches also arrive as emulated mouse events: those are the touch
	# buttons' business.
	if mouse_button == MOUSE_BUTTON_NONE or not event is InputEventMouse \
			or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var click := event as InputEventMouseButton
	if click and click.button_index == mouse_button:
		if click.pressed and not _mouse_held and player.can_act():
			_mouse_held = true
			_mouse_origin = click.position
			_mouse_pos = click.position
			_mouse_aim = Vector2.ZERO
			Debug.event("input", "%s mouse pressed" % name)
			press()
			get_viewport().set_input_as_handled()
		elif not click.pressed and _mouse_held:
			_release_mouse()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_held:
		_mouse_pos = event.position
		var offset := _mouse_pos - _mouse_origin
		if offset.length() > (MOUSE_AIM_RETURN if _mouse_aim else MOUSE_AIM_START):
			_mouse_aim = offset.normalized()
		else:
			_mouse_aim = Vector2.ZERO
		queue_redraw()


func _release_mouse() -> void:
	var direction := _mouse_aim
	if direction == Vector2.ZERO:
		direction = _auto_aim_dir()
	if direction == Vector2.ZERO and quick_click_at_cursor and _holding and charge() == 0.0:
		var to_cursor := get_global_mouse_position() - global_position
		if to_cursor.length() > 1.0:
			direction = to_cursor.normalized()
	_drop_mouse()
	release(direction)


func _drop_mouse() -> void:
	_mouse_held = false
	_mouse_aim = Vector2.ZERO
	queue_redraw()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not player.can_act():
		cancel()
		_twin_left = 0.0
		return
	if _twin_left > 0.0:
		_twin_left -= delta
		if _twin_left <= 0.0:
			_throw(_twin_dir, 0.0)

	if _mouse_held and not Input.is_mouse_button_pressed(mouse_button):
		_release_mouse()  # let go where no event reached the game
		return
	var aim := _mouse_aim if _mouse_aim else Input.get_vector(
		aim_prefix + "_left", aim_prefix + "_right", aim_prefix + "_up", aim_prefix + "_down")
	var held := _button_held or Input.is_action_pressed(cast_action)
	if aim.length() >= AIM_THRESHOLD:
		held = true
		_aim_dir = aim.normalized()
		if not _aiming:
			_set_aiming(true)
	elif aim == Vector2.ZERO and held and _aiming:
		_set_aiming(false)  # back onto the button: keeps charging, not aimed

	if not _holding and (held or Input.is_action_just_pressed(cast_action)):
		_start_hold()
	elif _holding and not held:
		_finish(cast_direction())
	elif _holding:
		_charge(delta)
	if _aiming:
		_face(_aim_dir)
	if shows_line():
		_update_line()


## The touch button went down.
func press() -> void:
	_button_held = true
	if player.can_act() and not _holding:
		_start_hold()


## The touch button went up: casts toward `direction` (zero = not aimed).
## Works even if no physics frame saw the press or the aim.
func release(direction: Vector2) -> void:
	_button_held = false
	if _holding and Input.is_action_pressed(cast_action):
		return  # its key is still held (Space and the left click together): cast when it goes up
	if _holding:
		_finish(direction.normalized() if direction else _default_dir())


## The touch was lost (paused, hidden...): nothing is cast.
func drop_button() -> void:
	_button_held = false
	cancel()


## Drops the charge and the aim without casting.
func cancel() -> void:
	if _aiming:
		_set_aiming(false)
	if _holding:
		_holding = false
		_stop_charge_sound()
		Debug.event("spell", "canceled")
		queue_redraw()


## 0 = quick cast, 1 = full.
func charge() -> float:
	if not _holding or uses_charges() and charges == 0:
		return 0.0
	return clampf((_hold_time - CHARGE_DELAY) / _probe.charge_time, 0.0, 1.0)


## Whether charged casts are paid with charges (the test in the Developer menu; only the fire).
func uses_charges() -> bool:
	return _probe is FireSpell and _probe.uses_charges


func max_charges() -> int:
	return _probe.max_charges if _probe is FireSpell else 0


## Of the next charge, 0 to 1.
func charge_progress() -> float:
	return float(_hits) / _probe.hits_per_charge if uses_charges() and charges < max_charges() else 0.0


## Enemies hit by a quick cast, or hurt by what the wind threw them at.
func count_hits(hits: int) -> void:
	if not uses_charges() or charges >= max_charges():
		return
	_hits += hits
	while _hits >= _probe.hits_per_charge and charges < max_charges():
		_hits -= int(_probe.hits_per_charge)
		charges += 1
		Debug.event("spell", "charge back, %d" % charges)
	if charges == max_charges():
		_hits = 0


## What is left of the wait for the next cast, 1 to 0. Only of a spell whose charge waits for it.
func cooldown_left() -> float:
	if not _probe.can_cast():
		return 1.0
	return clampf(_cooldown / _probe.cooldown, 0.0, 1.0) if _probe.charge_waits and _probe.cooldown > 0.0 else 0.0


## Seconds since it was pressed (or, if its charge waits, since the cooldown was over).
func hold_time() -> float:
	return _hold_time


func cast(direction: Vector2, with_charge := 0.0) -> bool:
	if _cooldown > 0.0 or direction == Vector2.ZERO or not _probe.can_cast():
		return false
	_cooldown = _probe.cooldown
	if uses_charges() and with_charge > 0.0:
		if with_charge < MIN_CHARGE:
			with_charge = 0.0
		else:
			charges -= 1
			Debug.event("spell", "charge used, %d left" % charges)
	_face(direction)
	casted.emit(direction, with_charge)
	var parried := _parry_dir()
	var homes_on := player.parry.target() if parried and direction.is_equal_approx(parried) else null
	_throw(direction, with_charge, homes_on)
	if _probe.is_attack():
		player.parry.on_attack(homes_on)
	if with_charge == 0.0 and _probe is FireSpell and Run.has(&"twin_fire"):
		_twin_left = Upgrades.TWIN_DELAY
		_twin_dir = direction
	return true


func _throw(direction: Vector2, with_charge: float, homes_on: Enemy = null) -> void:
	var spell := _new_spell()
	spell.homes_on = homes_on
	spell.direction = direction
	spell.charge = with_charge
	spell.off_floor_time = player.off_floor_time()
	spell.can_air_push = player.can_air_push()
	# Traced from inside the knight, so it never starts inside or beyond a wall.
	spell.global_position = Spell.trace(
		get_world_2d(), global_position, direction, spell.muzzle, spell.hit_radius).position
	spell.from_hand = hero.cast_hand(spell.global_position) - spell.global_position
	# In the level, not under the knight, so it doesn't follow him.
	player.get_parent().add_child(spell, true)
	Debug.event("spell", "cast dir (%.2f, %.2f) %s charge %.2f from %s" % [
		direction.x, direction.y, spell.name, with_charge, spell.global_position.round()])


## The spell with the values in use now.
func current_spell() -> Spell:
	return _probe


func _new_spell() -> Spell:
	var spell: Spell = (swapped_spell_scene if _is_swapped else spell_scene).instantiate()
	spell.knight = player
	spell.apply_tuning()
	return spell


func _values_of(names: Dictionary) -> Dictionary:
	var values := {}
	for property: String in names:
		values[property] = get(property)
	return values


## Changes buttons and spells if the hands were swapped, or back.
func _place_in_hand() -> void:
	if _is_swapped == Settings.hands_swapped():
		return
	drop_button()
	_drop_mouse()
	_is_swapped = not _is_swapped
	var values := swapped if _is_swapped else _usual
	for property: String in values:
		set(property, values[property])
	_cooldown = 0.0
	_probe.free()
	_probe = _new_spell()


func _on_tuning_changed() -> void:
	_place_in_hand()
	var had := uses_charges()
	_probe.free()
	_probe = _new_spell()
	charges = mini(charges, max_charges()) if had and uses_charges() else max_charges()


func is_aiming() -> bool:
	return _aiming


## The line shows while aiming, and while charging without aiming (so not on
## a quick press).
func shows_line() -> bool:
	return _aiming or charge() > 0.0


## Where it goes if released now.
func cast_direction() -> Vector2:
	return _aim_dir if _aiming else _default_dir()


func _default_dir() -> Vector2:
	var to_enemy := _auto_aim_dir()
	if to_enemy:
		return to_enemy
	_probe.off_floor_time = player.off_floor_time()
	var by_spell := _probe.unaimed_direction(get_world_2d(), global_position)
	if by_spell:
		return by_spell
	return default_direction.normalized() if default_direction else _facing()


## Toward the nearest enemy on the screen that a shot from here would hit, with
## nothing in the way. Zero if there is none or auto-aim is off.
func _auto_aim_dir() -> Vector2:
	var parried := _parry_dir()
	if parried:
		return parried
	if not can_auto_aim or not Settings.fire_auto_aim:
		return Vector2.ZERO
	var screen := get_viewport_rect()
	var best := Vector2.ZERO
	var best_distance := INF
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var middle := enemy.global_position + Spell.ENEMY_MIDDLE
		var offset := middle - global_position
		if enemy.is_dead or not enemy.auto_aim_target or offset.length() >= best_distance \
				or not screen.has_point(get_canvas_transform() * middle):
			continue
		for point: Vector2 in [Vector2.ZERO, AUTO_AIM_HEAD]:
			var way := (offset + point).normalized()
			if way and _probe.aim(get_world_2d(), global_position, way, 0.0).target == enemy:
				best = way
				best_distance = offset.length()
				break
	return best


## Toward the enemy left helpless by a parry, if this spell can hurt it. Zero = none.
func _parry_dir() -> Vector2:
	var enemy := player.parry.target() if _probe.is_attack() else null
	return global_position.direction_to(enemy.global_position + Spell.ENEMY_MIDDLE) if enemy else Vector2.ZERO


## Ready to attack at once.
func on_parry() -> void:
	if _probe.is_attack():
		_cooldown = 0.0


func _start_hold() -> void:
	_holding = true
	_hold_time = 0.0


func _charge(delta: float) -> void:
	if _probe.charge_waits and _cooldown > 0.0:
		return
	var before := charge()
	_hold_time += delta
	if charge() == 1.0 and before < 1.0:
		Debug.event("spell", "%s fully charged" % name)
	_update_charge_sound()
	queue_redraw()


func _update_charge_sound() -> void:
	if _charge_player == null or charge() == 0.0:
		return
	if _charge_fade:
		_charge_fade.kill()
		_charge_fade = null
	_charge_player.pitch_scale = lerpf(CHARGE_PITCH.x, CHARGE_PITCH.y, charge())
	_charge_player.volume_db = lerpf(CHARGE_VOLUME_DB.x, CHARGE_VOLUME_DB.y, sqrt(charge()))
	if not _charge_player.playing:
		_charge_player.play()


func _stop_charge_sound() -> void:
	if _charge_player == null or not _charge_player.playing:
		return
	_charge_fade = create_tween()
	_charge_fade.tween_property(_charge_player, "volume_db", -60.0, CHARGE_FADE)
	_charge_fade.tween_callback(_charge_player.stop)


func _finish(direction: Vector2) -> void:
	var with_charge := charge()
	_holding = false
	_stop_charge_sound()
	if _aiming:
		_set_aiming(false)
	queue_redraw()
	cast(direction, with_charge)


func _set_aiming(on: bool) -> void:
	_aiming = on
	Debug.event("input", "%s %s" % [aim_prefix, "started" if on else "released"])
	queue_redraw()


func _update_line() -> void:
	# The same steps as the spell itself (see cast()), so it ends right there
	# unless something moves in the meantime.
	_line_dir = cast_direction()
	_probe.off_floor_time = player.off_floor_time()
	_probe.can_air_push = player.can_air_push()
	var path := _probe.aim(get_world_2d(), global_position, _line_dir, charge())
	_line_hits = path.hit
	_line_end = to_local(path.position)
	_line_area = global_transform.affine_inverse() * (path.area as PackedVector2Array)
	_line_strip = global_transform.affine_inverse() * (path.strip as PackedVector2Array)
	_line_recoil = path.recoil
	_flight_time = path.get("flight_time", 0.0)
	_flight.clear()
	if _line_recoil:
		# From his feet to the middle of his body.
		_flight = global_transform.affine_inverse().translated(BODY_MIDDLE) * player.predict_flight(_line_recoil, _flight_time)
	queue_redraw()


func _draw() -> void:
	if shows_line():
		_draw_line()
	if _mouse_aim:
		_draw_mouse_aim()


## Mouse aim: a faint ring where the button went down and a small crosshair at
## the cursor, like the touch button's disc.
func _draw_mouse_aim() -> void:
	var to_local_xform := get_global_transform_with_canvas().affine_inverse()
	var px := to_local_xform.get_scale().x  # one viewport pixel, here
	var origin := to_local_xform * _mouse_origin
	var cursor := to_local_xform * _mouse_pos
	draw_arc(origin, MOUSE_AIM_START * px, 0.0, TAU, 32, Color(line_color, 0.35), px)
	draw_line(origin, cursor, Color(line_color, 0.25), px)
	draw_arc(cursor, 6.0 * px, 0.0, TAU, 16, line_color, 1.5 * px)


func _draw_line() -> void:
	if _flight_time > 0.0:
		_draw_flight()
		return
	var start := _line_dir * MUZZLE
	var length := _line_end.length() - MUZZLE
	var d := 0.0
	while d <= length:
		var t := d / maxf(length, 1.0)
		draw_circle(start + _line_dir * d, DOT_RADIUS, Color(line_color, line_color.a * (1.0 - 0.6 * t)))
		d += DOT_GAP
	_draw_flight()
	if _line_area:
		for outline: PackedVector2Array in [_line_area, _line_strip]:
			if outline:
				WindCone.draw_fan(self, outline, Color(line_color, 0.14))
				draw_polyline(outline + PackedVector2Array([outline[0]]), Color(line_color, 0.5), 1.0)
		return
	draw_arc(_line_end, _probe.hit_radius, 0.0, TAU, 12, line_color, 1.0)
	if _line_hits:
		# The area it affects, growing with the charge.
		var area := _probe.blast_radius(charge())
		draw_circle(_line_end, area, Color(line_color, 0.08))
		draw_arc(_line_end, area, 0.0, TAU, 40, Color(line_color, 0.4), 1.0)


## His flight, from where he is to where he lands: a dot at even times, so they
## are closer together where he is slow, and a ring of his size at the end.
func _draw_flight() -> void:
	if _flight.size() < FLIGHT_DOT_FRAMES:
		return
	for i in range(FLIGHT_DOT_FRAMES, _flight.size(), FLIGHT_DOT_FRAMES):
		var t := float(i) / _flight.size()
		draw_circle(_flight[i], 1.2, Color(FLIGHT_COLOR, 1.0 - 0.5 * t))
	draw_arc(_flight[-1], 6.0, 0.0, TAU, 20, FLIGHT_COLOR, 1.0)


func _face(direction: Vector2) -> void:
	# Sliding down a wall he keeps his back to it.
	if absf(direction.x) > 0.1 and not player.slide_side():
		sprite.flip_h = direction.x < 0


func _facing() -> Vector2:
	if player.slide_side():
		return Vector2(-player.slide_side(), 0.0)
	return Vector2.LEFT if sprite.flip_h else Vector2.RIGHT

