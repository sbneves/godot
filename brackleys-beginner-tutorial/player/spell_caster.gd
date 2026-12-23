extends Node2D
## Lets the knight cast one kind of spell. Lives as a child of the Player; it
## only asks the player `can_act()`. The Player has one per element: FireCaster
## and WindCaster, each with its own spell, actions and cooldown.
## - Touch (ui/magic_button.gd): dragging out of the element's button (actions
##   <aim_prefix>_left/right/up/down) aims: only a dotted line shows the
##   bolt's path. Lift the finger to cast in that direction.
## - `cast_action` (keyboard, or a tap on the element's button) casts straight ahead.
## No aiming or casting while hurt or dead.

## The projectile to cast: a scene whose script extends Spell.
@export var spell_scene: PackedScene
@export var cooldown := 0.25
@export var aim_prefix := "aim"
@export var cast_action := "attack"
## Trajectory line.
@export var line_color := Color(1.0, 0.7, 0.35, 0.9)

## How strong the aim_* input must be (0..1) to count as aiming.
const AIM_THRESHOLD := 0.5
## The bolt starts this far ahead of the knight.
const MUZZLE := 8.0
## Trajectory line: dots every DOT_GAP px up to the bolt's range or a wall.
const DOT_GAP := 6.0
const DOT_RADIUS := 1.0

var _cooldown := 0.0
var _aiming := false
var _aim_dir := Vector2.RIGHT
## Where the line ends, in local coordinates (range end or first wall).
var _line_end := Vector2.ZERO
## How far a bolt flies before it fizzles (read from spell_scene).
var _spell_range := 0.0
## Area the spell affects where it hits (0 = only what it touches).
var _blast_radius := 0.0
var _line_hits := false

@onready var player: Player = get_parent()
@onready var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")


func _ready() -> void:
	add_to_group("spell_caster")
	z_index = 10
	var probe: Spell = spell_scene.instantiate()
	_spell_range = probe.speed * probe.lifetime
	if "blast_radius" in probe:
		_blast_radius = probe.blast_radius
	probe.free()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not player.can_act():
		if _aiming:
			_set_aiming(false)
			Debug.event("spell", "aim canceled")
		return

	var aim := Input.get_vector(
		aim_prefix + "_left", aim_prefix + "_right", aim_prefix + "_up", aim_prefix + "_down")
	if aim.length() >= AIM_THRESHOLD:
		_aim_dir = aim.normalized()
		if not _aiming:
			_set_aiming(true)
		_update_line()
		_face(_aim_dir)
	elif _aiming and aim == Vector2.ZERO:
		# The finger was lifted: cast where it was pointing.
		_set_aiming(false)
		cast(_aim_dir)
	elif Input.is_action_just_pressed(cast_action):
		cast(_facing())


## Casts for a drag and release so fast that no physics frame saw the aim.
func cast_flick(direction: Vector2) -> void:
	if player.can_act() and not _aiming:
		cast(direction.normalized())


func cast(direction: Vector2) -> bool:
	if _cooldown > 0.0 or direction == Vector2.ZERO:
		return false
	_cooldown = cooldown
	_face(direction)
	var spell: Spell = spell_scene.instantiate()
	spell.direction = direction
	spell.global_position = global_position + direction * MUZZLE
	# In the level, not under the knight, so it doesn't follow him.
	player.get_parent().add_child(spell, true)
	Debug.event("spell", "cast dir (%.2f, %.2f) %s from %s" % [
		direction.x, direction.y, spell.name, spell.global_position.round()])
	return true


## Stops aiming without casting.
func cancel_aim() -> void:
	if _aiming:
		_set_aiming(false)


func is_aiming() -> bool:
	return _aiming


func _set_aiming(on: bool) -> void:
	_aiming = on
	Debug.event("input", "%s %s" % [aim_prefix, "started" if on else "released"])
	queue_redraw()


func _update_line() -> void:
	var from := global_position + _aim_dir * MUZZLE
	var to := from + _aim_dir * _spell_range
	# Stop the line at the first wall or floor, where the bolt would fizzle.
	var query := PhysicsRayQueryParameters2D.create(from, to, 1, [player.get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	_line_hits = not hit.is_empty()
	if hit:
		to = hit.position
	_line_end = to_local(to)
	queue_redraw()


func _draw() -> void:
	if not _aiming:
		return
	var start := _aim_dir * MUZZLE
	var length := start.distance_to(_line_end)
	var d := 0.0
	while d <= length:
		var t := d / maxf(length, 1.0)
		draw_circle(start + _aim_dir * d, DOT_RADIUS, Color(line_color, line_color.a * (1.0 - 0.6 * t)))
		d += DOT_GAP
	draw_arc(_line_end, 2.5, 0.0, TAU, 12, line_color, 1.0)
	if _blast_radius > 0.0 and _line_hits:
		draw_circle(_line_end, _blast_radius, Color(line_color, 0.08))
		draw_arc(_line_end, _blast_radius, 0.0, TAU, 40, Color(line_color, 0.4), 1.0)


func _face(direction: Vector2) -> void:
	if absf(direction.x) > 0.1:
		sprite.flip_h = direction.x < 0


func _facing() -> Vector2:
	return Vector2.LEFT if sprite.flip_h else Vector2.RIGHT

