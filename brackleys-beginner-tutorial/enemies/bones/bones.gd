extends Hunter
## Attacks from afar: throws a bone in an arc at where the knight is, also up or down to other
## platforms, and backs away when he comes near.

const BoneShot := preload("res://enemies/bones/bone_shot.gd")
const HURRIES: Array[float] = [1.0, 0.8, 0.65, 0.5]
const ARC_STEPS := 8
const HAND := Vector2(9.0, -17.0)  # where the bone leaves from

## It backs away when he is nearer than this, at `chase_speed`.
@export var comfort := 55.0
## The arc: how fast the bone goes sideways (faster at someone far away, up to ATTACK_RANGE) and what
## pulls it down.
@export var shot_speed := 135.0
@export var shot_gravity := 420.0


func _roam(delta: float) -> void:
	var player := _knight()
	if not _sees(player) or not _can_attack(player):
		_patrol(delta)
		return
	var away := _to(player).x
	# The first moments after an attack: makes room, if there is any.
	if absf(away) < comfort and phase_time < 0.7 and _walk(-1 if away > 0.0 else 1, chase_speed, delta):
		direction = 1 if away > 0.0 else -1
		return
	direction = 1 if away > 0.0 else -1
	set_phase(Phase.WINDUP)


func _windup(_delta: float) -> void:
	var player := _knight()
	if player:
		direction = 1 if _to(player).x > 0.0 else -1


func _begin_attack() -> void:
	var hand := global_position + Vector2(HAND.x * direction, HAND.y)
	if _hits_world(global_position + EYES, hand):
		hand.x = global_position.x  # right next to a wall
	var player := _knight()
	var offset := Vector2(direction * 80.0, 10.0)
	if player:
		offset = (player.global_position + PLAYER_MIDDLE - hand).limit_length(ATTACK_RANGE)
	var time := clampf(offset.length() / shot_speed, 0.45, 1.1)
	var throw := Vector2.ZERO
	# Under a ceiling or a shelf, a faster and flatter throw.
	for hurry: float in HURRIES:
		var flight := time * hurry
		throw = Vector2(offset.x / flight, offset.y / flight - shot_gravity * flight / 2.0)
		if _is_arc_clear(hand, throw, flight):
			break
	var shot := BoneShot.new()
	shot.gravity = shot_gravity
	shot.velocity = throw
	shot.name = &"Bone"
	shot.shooter = self
	get_parent().add_child(shot, true)
	shot.global_position = hand
	Debug.event(debug_category, "%s throws a bone %s" % [name, shot.velocity.round()])


## Its own body strikes no blow: what is parried is the bone (BoneShot.parried()).
func _blow_in(_player: Player) -> float:
	return INF


func strikes(_path: PackedVector2Array) -> bool:
	return false


## Up to a little before the end, which is the knight.
func _is_arc_clear(from: Vector2, throw: Vector2, time: float) -> bool:
	var last := from
	for i in range(1, ARC_STEPS):
		var t := time * i / ARC_STEPS
		var next := from + throw * t + Vector2(0.0, shot_gravity * t * t / 2.0)
		# The top of the bone.
		if _hits_world(last - Vector2(0.0, BoneShot.RADIUS), next - Vector2(0.0, BoneShot.RADIUS)):
			return false
		last = next
	return true
