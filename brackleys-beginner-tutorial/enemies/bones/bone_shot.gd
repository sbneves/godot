class_name BoneShot
extends Node2D
## A bone thrown by enemies/bones/bones.gd. It flies in an arc and breaks on the knight, whom it
## hurts, or on the level. The wind sends it back (deflect()): then it flies straight, no longer
## hurts him and hurts the first enemy it meets. Sent back just in time, a parry (parried()): it goes
## to who threw it, through anything, and is a critical hit.
## The sheet comes from tools/spell_fx/render.mjs: one column per turn.

const SHEET := preload("res://assets/sprites/bone_shot.png")
const BREAK_SOUND := preload("res://assets/sounds/bone_break.wav")
const CELL := Vector2(16.0, 16.0)
const TURNS := 16
const SPIN := 22.0  # drawings per second
const RADIUS := 4.0
const LIFETIME := 3.0
const WORLD_MASK := 1
const PLAYER_MASK := 2
const DEFLECT_SPEED := 300.0
const DEFLECT_DAMAGE := 67
const DEFLECT_PUSH := Vector2(150.0, -160.0)

var velocity := Vector2.ZERO
var gravity := 420.0
## Who threw it. It may be gone.
var shooter: Enemy
var is_deflected := false
## Where it goes: an enemy hit by it is thrown that way.
var direction := Vector2.RIGHT
var _home: Enemy  # after a parry
var _age := 0.0
var _hitbox: HitBox


func _ready() -> void:
	add_to_group("enemy_projectiles")
	z_index = 1
	material = ShaderMaterial.new()
	material.shader = Enemy.FLASH_SHADER
	if Level.current_light:
		Level.current_light.apply(material)
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	_hitbox = HitBox.new()
	_hitbox.name = "HitBox"
	if is_instance_valid(shooter):
		_hitbox.damage = shooter.attack_damage
	_hitbox.collision_layer = 0  # spells fly through it
	_hitbox.collision_mask = PLAYER_MASK
	_hitbox.repeat_while_touching = false
	_hitbox.debug_category = "bone"
	_hitbox.add_child(shape)
	add_child(_hitbox)
	# After the HitBox's own handler, which hurts him.
	_hitbox.body_entered.connect(func(_body): shatter())


## Seconds until it gets to the knight, for the parry.
func strike_in() -> float:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or is_deflected:
		return INF
	var offset := player.global_position + Player.BODY_MIDDLE - global_position
	return maxf(offset.length() - RADIUS - Player.BODY_RADIUS, 0.0) / maxf(velocity.length(), 1.0) if velocity.dot(offset) > 0.0 else INF


## Whether it gets to a point of `path`, places of the knight, in the next `within` seconds (Enemy.strikes()).
func strikes(path: PackedVector2Array, within: float) -> bool:
	if is_deflected:
		return false
	var size := Vector2.ONE * RADIUS * 2.0
	var blow_at := func(time: float) -> Rect2:
		return Rect2(global_position + velocity * time + Vector2(0.0, gravity * time * time / 2.0) - size / 2.0, size)
	return Parry.lands_on(path, within, blow_at, func(from, to): return not Spell.ray(get_world_2d(), from, to).is_empty())


## Called by the wind when its front gets here. `way`: a unit vector.
func deflect(way: Vector2) -> void:
	is_deflected = true
	velocity = way * DEFLECT_SPEED
	gravity = 0.0
	_age = 0.0
	_hitbox.set_deferred("monitoring", false)
	Debug.event("bone", "deflected to %s" % way)


## Called by the wind instead of deflect() when it met it just in time. False if who threw it is gone.
func parried() -> bool:
	if not is_instance_valid(shooter) or shooter.is_dead:
		return false
	_home = shooter
	deflect(global_position.direction_to(_home.global_position + Spell.ENEMY_MIDDLE))
	return true


## Asked by its HitBox.
func can_hurt() -> bool:
	return not is_deflected and not is_queued_for_deletion()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	velocity.y += gravity * delta
	direction = velocity.normalized()
	var step := velocity.length() * delta
	if is_instance_valid(_home) and not _home.is_dead:
		_fly_home(step)
	elif is_deflected:
		var path := Spell.trace(get_world_2d(), global_position, direction, step, RADIUS)
		global_position = path.position
		if path.target:
			var side := signf(direction.x) if absf(direction.x) > 0.1 else 0.0
			path.target.take_hit(_deflect_damage(), self, Vector2(DEFLECT_PUSH.x * side, DEFLECT_PUSH.y))
		if path.hit:
			shatter()
	else:
		var hit := Spell.ray(get_world_2d(), global_position, global_position + direction * (step + RADIUS))
		if hit:
			global_position = hit.position - direction * RADIUS
			shatter()
		else:
			global_position += direction * step
	if Level.current_light:
		Lamp.light(self, material)
	queue_redraw()


func _deflect_damage() -> int:
	return DEFLECT_DAMAGE * (Upgrades.PAYBACK if Run.has(&"payback") else 1)


func _fly_home(step: float) -> void:
	var offset := _home.global_position + Spell.ENEMY_MIDDLE - global_position
	global_position += offset.limit_length(step)
	if offset.length() > step + RADIUS:
		velocity = offset.normalized() * DEFLECT_SPEED
		return
	Parry.show_critical(_home, direction)
	_home.take_critical(_deflect_damage(), self, -1.0 if direction.x < 0.0 else 1.0)
	shatter()


func shatter() -> void:
	if is_queued_for_deletion():
		return
	Debug.event("bone", "broke at %s" % global_position.round())
	var effect := FoeEffect.play(FoeEffect.BONE_SHATTER, get_parent(), position)
	var sound := AudioStreamPlayer2D.new()
	sound.stream = BREAK_SOUND
	sound.bus = &"SFX"
	sound.position = position
	sound.pitch_scale = randf_range(0.9, 1.15)
	sound.autoplay = true
	sound.finished.connect(sound.queue_free)
	effect.get_parent().add_child.call_deferred(sound)
	queue_free()


func _draw() -> void:
	var turn := posmod(int(_age * SPIN) * (1 if velocity.x >= 0.0 else -1), TURNS)
	draw_texture_rect_region(SHEET, Rect2(-CELL / 2.0, CELL), Rect2(Vector2(turn * CELL.x, 0.0), CELL))
