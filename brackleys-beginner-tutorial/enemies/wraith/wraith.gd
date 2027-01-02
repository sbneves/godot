extends Hunter
## Flies: hovers beside and above the knight, and dives at him in a straight line. Walls and
## the ground stop it, one-way platforms don't. Thrown by a spell, it floats back to the height it was at.
## It has no goo: it comes apart in smoke where it is hit.

## Where it hovers, from the knight, on the side it is.
@export var perch := Vector2(62.0, -58.0)
@export var acceleration := 190.0
## The dive goes to where he was, or ATTACK_RANGE at most.
@export var dive_speed := 215.0
## It dives when it is this near its perch.
@export var perch_reach := 22.0
const OVERSHOOT := 30.0  # past where he was
const HOVER := 5.0  # up and down
const HOME_RANGE := 48.0
const CLIMB := 24.0  # how high above the ground it goes when it is born on it
const SIZE := 8.0  # how near a wall its middle gets
const MIDDLE := Vector2(0.0, -11.0)

var velocity := Vector2.ZERO
var _home := Vector2.ZERO
var _age := 0.0
var _dive := Vector2.ZERO
var _dive_time := 0.0


func _ready() -> void:
	super()
	_home = global_position
	if _hits_world(_home, _home + Vector2(0.0, CLIMB)):
		_home.y -= CLIMB
	_age = randf() * TAU


## It flies through one-way platforms.
func _hides(from: Vector2, to: Vector2) -> bool:
	return _hits_solid(from, to)


func _roam(delta: float) -> void:
	_age += delta
	var player := _knight()
	if not _sees(player):
		if absf(global_position.x - _home.x) > HOME_RANGE:
			direction = 1 if global_position.x < _home.x else -1
		if not _steer(Vector2(global_position.x + direction * 30.0, _home.y), speed, delta) and phase_time > 0.5:
			direction = -direction
			phase_time = 0.0
		return
	var away := _to(player)
	_face(away.x)
	var side := -1.0 if away.x > 0.0 else 1.0
	var target := player.global_position + Vector2(perch.x * side, perch.y)
	_steer(target, chase_speed, delta)
	if not _can_attack(player):
		return
	# High enough to dive, or on its way for a while, from wherever it is.
	if global_position.distance_to(target) < perch_reach or phase_time > 2.5:
		set_phase(Phase.WINDUP)


func _steer(target: Vector2, pace: float, delta: float) -> bool:
	target.y += HOVER * sin(_age * 3.0)
	velocity = velocity.move_toward(((target - global_position) * 3.0).limit_length(pace), acceleration * delta)
	return _fly(delta)


## False if something is in the way.
func _fly(delta: float) -> bool:
	var is_free := true
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var step := velocity * axis * delta
		var middle := global_position + MIDDLE
		if step.x > 0.0 and middle.x + step.x > end_x or step != Vector2.ZERO and _hits_solid(middle, middle + step + step.normalized() * SIZE):
			velocity -= velocity * axis
			is_free = false
		else:
			global_position += step
	return is_free


func _windup(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, acceleration * 2.0 * delta)
	_fly(delta)
	var player := _knight()
	if player:
		_face(_to(player).x)


func _begin_attack() -> void:
	var player := _knight()
	var way := _to(player) if player else Vector2(direction * 60.0, 40.0)
	_dive = way.normalized() * dive_speed
	_dive_time = minf(way.length() + OVERSHOOT, ATTACK_RANGE) / dive_speed
	direction = 1 if way.x > 0.0 else -1
	Debug.event(debug_category, "%s dives %s" % [name, _dive.round()])


func _attack(delta: float) -> void:
	velocity = _dive
	if not _fly(delta) or phase_time >= _dive_time:
		set_phase(Phase.RECOVER)


## The dive itself knows when.
func _is_attack_over() -> bool:
	return false


func _blow_in(player: Player) -> float:
	if phase == Phase.ATTACK and _dive.dot(_to(player)) < 0.0 and _to(player).length() > TOUCH:
		return INF  # it went past him
	return _time_to(player, dive_speed)


func _blow_at(player: Player, ahead: float, since: float) -> Rect2:
	var dive := _dive if phase == Phase.ATTACK else _to(player).normalized() * dive_speed
	if phase == Phase.ATTACK and since > _dive_time:
		return Rect2()
	return _hurt_area($HitBox, global_position + dive * ahead)


## Slows down and rises again.
func _recover(delta: float) -> void:
	_age += delta
	velocity = velocity.move_toward(Vector2(0.0, -chase_speed), acceleration * 1.6 * delta)
	_fly(delta)


func _knock_back(source: Node, push: Vector2, strength := 1.0) -> void:
	super(source, push, strength)
	velocity = Vector2.ZERO


func take_light_hit(dmg: int, source: Node, side: float, strength := 1.0, breaks := false) -> void:
	super(dmg, source, side, strength, breaks)
	if not is_attacking():
		velocity = Vector2.ZERO


func _on_death() -> void:
	hit_sound.pitch_scale = DEATH_HIT_PITCH
	FoeEffect.play(FoeEffect.WRAITH_FADE, get_parent(), position + MIDDLE, direction < 0)
	for sound: AudioStreamPlayer2D in [hit_sound, death_sound]:
		sound.reparent(get_parent())
		sound.finished.connect(sound.queue_free)
		sound.play()
	queue_free()
