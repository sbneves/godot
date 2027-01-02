extends Hunter
## Leaps at the knight: flattens on the ground and jumps in an arc to where he is, also up
## and down to other platforms, if they are not too high.

## How far it leaps, and how much higher than its target the arc goes, at least.
@export var leap_range := ATTACK_RANGE
@export var leap_clearance := 26.0
## A long leap goes higher instead of faster than this, if there is room above.
@export var leap_speed := 250.0
## The top of the highest leap, px above the ground it leaves: it climbs one shelf at a time.
@export var leap_height := 60.0
const LANDING_ROOM := 10.0  # a platform nearer the top of the leap than this is out of reach
## It only goes where there is ground this far below, at most.
const MAX_DROP := 90.0
const LANDING := Vector2(1.35, 0.6)
const LANDING_TIME := 0.18
const LANDING_DROPS := 3


func _roam(delta: float) -> void:
	var player := _knight()
	if not _sees(player):
		_patrol(delta)
		return
	_face(_to(player).x)
	if phase_time > 0.25 and _can_attack(player) and _reaches(player) and _leap_to(player) != Vector2.ZERO:
		set_phase(Phase.WINDUP)
	elif absf(_to(player).x) > 12.0:
		_walk(direction, chase_speed, delta)


## It leaps up through one-way platforms, so they don't hide him.
func _hides(from: Vector2, to: Vector2) -> bool:
	return _hits_solid(from, to)


func _reaches(player: Player) -> bool:
	return -_to(player).y <= leap_height - LANDING_ROOM


## The speed of a leap that lands on him, or zero if it is not worth it. If he went too high
## during the warning, it leaps as high as it can and falls short.
func _leap_to(player: Player) -> Vector2:
	var offset := _to(player)
	offset.x = clampf(offset.x, -leap_range, leap_range)
	offset.y = maxf(offset.y, -leap_height)
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var at := global_position + offset
	if not _hits_world(at + Vector2(0.0, -4.0), at + Vector2(0.0, MAX_DROP)):
		return Vector2.ZERO
	var rise := minf(maxf(-offset.y, 0.0) + leap_clearance, leap_height)
	var long_time := absf(offset.x) / leap_speed
	var long_rise := minf(gravity * long_time * long_time / 8.0, leap_height)
	if long_rise > rise and _has_room_above(offset.x / 2.0, long_rise):
		rise = long_rise
	var up := sqrt(2.0 * gravity * rise)
	var time := (up + sqrt(maxf(up * up + 2.0 * gravity * offset.y, 0.0))) / gravity
	# The flight of an enemy loses speed on the way.
	return Vector2(offset.x / time + signf(offset.x) * knockback_drag * time / 2.0, -up)


## Whether it can go this high, here and `middle` px to the side, without hitting a ceiling.
func _has_room_above(middle: float, height: float) -> bool:
	var top := Vector2(0.0, -height - BODY_SIZE.y)
	for x: float in [0.0, middle]:
		var from := global_position + Vector2(x, -BODY_SIZE.y)
		if _hits_solid(from, global_position + Vector2(x, 0.0) + top):
			return false
	return true


func _windup(_delta: float) -> void:
	var player := _knight()
	if player:
		direction = 1 if _to(player).x > 0.0 else -1


## The flight is the one of the base class, which stops at walls and lands on anything.
func _begin_attack() -> void:
	var player := _knight()
	var leap := _leap_to(player) if player else Vector2.ZERO
	if leap == Vector2.ZERO:
		set_phase(Phase.RECOVER)
		return
	_ground_y = global_position.y
	_has_ground = true
	_ride = null
	_knocked = true
	_knock_velocity = leap
	Debug.event(debug_category, "%s leaps %s" % [name, leap.round()])


## Until it comes down on him.
func _blow_in(player: Player) -> float:
	var speed := _knock_velocity if phase == Phase.ATTACK else _leap_to(player)
	if speed == Vector2.ZERO:
		return INF
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var fall := speed.y * speed.y + 2.0 * gravity * _to(player).y
	var lands := (speed.y * -1.0 + sqrt(maxf(fall, 0.0))) / gravity
	return minf(lands, _time_to(player, speed.length()))


func _blow_at(player: Player, ahead: float, _since: float) -> Rect2:
	var leap := _knock_velocity if phase == Phase.ATTACK else _leap_to(player)
	if leap == Vector2.ZERO:
		return Rect2()
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	return _hurt_area($HitBox, global_position + leap * ahead + Vector2(0.0, gravity * ahead * ahead / 2.0))


func _on_landed() -> void:
	super()
	if is_dead or phase != Phase.ATTACK:
		return
	set_phase(Phase.RECOVER)
	var tween := create_tween()
	animated_sprite.scale = LANDING
	animated_sprite.position.y = -CELL.y / 2.0 * LANDING.y
	tween.set_parallel()
	tween.tween_property(animated_sprite, "scale", Vector2.ONE, LANDING_TIME)
	tween.tween_property(animated_sprite, "position:y", -CELL.y / 2.0, LANDING_TIME)
	var drops := SlimeDrops.new()
	drops.goo = goo
	get_parent().add_child(drops)
	for i in LANDING_DROPS:
		drops.throw(global_position + Vector2(0.0, -3.0),
			Vector2.from_angle(randf_range(-PI * 0.9, -PI * 0.1)) * randf_range(50.0, 90.0))
	drops.finish()
