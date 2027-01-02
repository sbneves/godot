extends Hunter
## Attacks up close: chases the knight along the ground, crouches with its mouth open and throws itself
## forward to bite. It never leaves its platform.

## It crouches when he is this near.
@export var bite_range := 50.0
@export var lunge_speed := 190.0
## From the start of the attack: when the jaws shut, and for how long they hurt.
const SNAP_AT := 0.2
const SNAP_TIME := 0.12
const SAME_FLOOR := 22.0  # he is not worth a bite higher or lower than this
const LUNGE_STEP := 4.0  # px, to see where the lunge will stop
const JAWS := Vector2(6.0, -7.0)

var _snapped := false

@onready var _bite: HitBox = $Bite


func _roam(delta: float) -> void:
	var player := _knight()
	if not _sees(player) or absf(_to(player).y) > SAME_FLOOR:
		_patrol(delta)
		return
	var away := _to(player).x
	_face(away)
	if absf(away) <= bite_range and signf(away) == direction and _can_attack(player):
		set_phase(Phase.WINDUP)
	elif absf(away) > bite_range / 2.0:
		_walk(direction, chase_speed, delta)


func _begin_attack() -> void:
	_snapped = false


func _attack(delta: float) -> void:
	if phase_time < SNAP_AT:
		_walk(direction, lunge_speed, delta)
		return
	if not _snapped:
		_snapped = true
		_bite.position.x = absf(_bite.position.x) * direction
		_bite.monitoring = true
		FoeEffect.play(FoeEffect.MAW_BITE, self, Vector2(JAWS.x * direction, JAWS.y), direction < 0)
		Debug.event(debug_category, "%s bites at x=%.0f" % [name, position.x])
	elif phase_time > SNAP_AT + SNAP_TIME:
		_bite.monitoring = false


## It hurts from the lunge, which runs into him, until the jaws have shut.
func _blow_in(player: Player) -> float:
	var time := phase_time if phase == Phase.ATTACK else 0.0
	if time > SNAP_AT + SNAP_TIME or signf(_to(player).x) != direction:
		return INF
	return minf(maxf(SNAP_AT - time, 0.0), _time_to(player, lunge_speed))


func _blow_at(_player: Player, ahead: float, since: float) -> Rect2:
	if since > SNAP_AT + SNAP_TIME:
		return Rect2()
	var at := global_position
	var left := (minf(since, SNAP_AT) - minf(since - ahead, SNAP_AT)) * lunge_speed
	while left > 0.0 and _is_clear(direction, at):
		at.x += minf(left, LUNGE_STEP) * direction
		left -= LUNGE_STEP
	var area := _hurt_area($HitBox, at)
	if since >= SNAP_AT:
		var jaws := _hurt_area(_bite, at)
		jaws.position.x += (absf(_bite.position.x) * direction) - _bite.position.x
		area = area.merge(jaws)
	return area


func _end_attack() -> void:
	# It can be broken from inside a physics callback.
	_bite.set_deferred("monitoring", false)
