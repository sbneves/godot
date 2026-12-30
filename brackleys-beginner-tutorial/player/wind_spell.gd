class_name WindSpell
extends Spell
## Wind: a cone blown from the knight that throws everything in it without
## hurting: what hurts is what they are thrown against, walls or other enemies. Not a projectile: it stays where it was cast, and its front runs to
## the far end in a fifth of a second, throwing each enemy as it gets there. The
## drawings run at the same pace (WindCone.front(), WindSplash.front()). Charging
## makes it longer, wider and stronger. Walls and ground stop it, so nothing
## behind them is touched, and both the aim preview and the drawing (WindCone)
## are cut there.
##
## What throws the knight himself is only the ground or a wall: if the middle of
## the cone meets one (see find_surface()) and it is close to his body
## (`push_distance`), he goes the opposite way he shot, always at the same speed.
## Standing, enemies, empty air and farther surfaces never throw him back. In the
## air any shot does, with `air_recoil` of that speed, once until he lands.
## The exception is the coyote time: for `coyote_time` after walking off a ledge,
## shooting down throws him as if the floor were still under his feet.
##
## Once the front gets to the surface, near or far, the air spreads along it to
## both sides (see spread()) and throws the enemies in that strip too: jumping
## with the wind clears the ground around him.

## Shape without charge and fully charged. The angle is from the middle to
## either side.
@export var length := 36.0
@export var charged_length := 96.0
@export var half_angle := 24.0
@export var charged_half_angle := 32.0
## Push on enemies, which each kind feels more or less (Enemy.wind_push): sideways (x), to the side of him they are on, and up (y,
## negative). At the far end of the cone only `edge_strength` of the sideways
## push is left.
@export var enemy_push := Vector2(250.0, -130.0)
@export var charged_enemy_push := Vector2(480.0, -200.0)
@export_range(0.0, 1.0) var edge_strength := 0.8
## What it does to the enemies it throws, by itself or into each other (Enemy.arm_slam()):
## the wind doesn't hurt, what they hit does. How much is up to each enemy
## (Enemy.slam_damage...). Slower than `slam_min_speed` nothing hurts.
@export var slam_min_speed := 110.0
## The part of its speed that an enemy passes on to the one it bumps into.
@export_range(0.0, 1.5) var bump_transfer := 0.8
## How far the air spreads to each side on the ground or wall it meets.
@export var spread_reach := 18.0
@export var charged_spread_reach := 52.0
## Whether the aim preview outlines that strip: for debugging, set in the
## Developer menu.
@export var show_spread := false
## Speed the knight is thrown at. Without charge, shooting at the ground is as
## high as a jump (the way up on touch, where there is no jump button).
@export var player_push := 335.0
@export var charged_player_push := 460.0
## The ground or wall has to be this near to throw him: the gap between it and
## his body when he shoots. Standing on the floor or leaning on a wall is 0.
@export var push_distance := 12.0
## Shooting down still throws him this long after walking off a ledge. Longer than
## the one of the jump (PlayerStats), because the wind leaves when the button is
## let go, not when it is pressed.
@export var coyote_time := 0.15
## The part of that speed he gets in the air, with no ground or wall that near: 0 =
## none, 1 = the same. Only once until he lands. Standing on the floor he never gets it, so shooting at an
## enemy doesn't throw him back.
@export_range(0.0, 1.0) var air_recoil := 0.0
## Not aimed, in the air and with a wall near enough to throw him, it goes at that
## wall, `wall_aim_angle` degrees down, instead of straight down: tapping the button
## is enough to climb from one wall to another. Steeper than 65 it only grazes the
## wall (GRAZING_ANGLE), which doesn't throw him.
@export var wall_aim := true
@export_range(0.0, 65.0) var wall_aim_angle := 60.0
## Parry, a test (parry.gd): an enemy whose blow would land this many seconds after the wind was cast, or
## sooner, is left helpless instead of thrown.
@export var parry := true
@export var parry_window := 0.25
## The slow motion that follows: how long it lasts, in real seconds, and the speed of the game.
@export var slow_time := 1.5
@export var slow_speed := 0.25
## Whether sending back a projectile in time also parries the enemy that shot it.
@export var parry_projectiles := false
## The frames of the cone (see wind_cone.gd) and of the air that spreads over
## the ground or wall that throws him (see wind_splash.gd).
@export var cone_sheet: Texture2D
@export var splash_sheet: Texture2D

## An enemy is caught when this circle around its middle touches the cone.
const ENEMY_SIZE := 6.0
## His body, a circle: its middle from where the wind starts, and its radius.
const PLAYER_MIDDLE := Vector2(0.0, 4.0)
const PLAYER_RADIUS := 6.0
## Half the width of what looks for ground under him: with his feet on the very
## edge of a platform it still finds it, and a wall he is leaning on doesn't count.
const SURFACE_HALF_WIDTH := 4.5
## Only grazing the ground (aiming at an enemy a little downward) doesn't throw
## him: the shot has to be at least this many degrees into the surface.
const GRAZING_ANGLE := 25.0
## Slices of the cone, each one cut where its ray meets the level.
const SLICES := 32
## How far from the surface the strip is looked for: over the seams of the tiles,
## under anything he could stand on.
const SPREAD_CLEARANCE := 3.0

var _surface := {}  # see find_surface()
var _strip := {}  # see spread()
var _spread_age := -1.0  # since the front met the surface, negative before
var _caught := {}  # instance ids of the enemies already thrown, once each
var _burst_played := false


func _ready() -> void:
	_play_sound(cast_sound)


func _physics_process(delta: float) -> void:
	if _age == 0.0:
		_start()
	_age += delta
	_advance(delta)
	if WindCone.front(_age) >= 1.0 and (_strip.is_empty() or WindSplash.front(_spread_age) >= 1.0):
		Debug.event("spell", "wind over, threw %d" % _caught.size())
		queue_free()


func cone_length(at_charge: float) -> float:
	return lerpf(length, charged_length, at_charge)


func cone_half_angle(at_charge: float) -> float:
	return deg_to_rad(lerpf(half_angle, charged_half_angle, at_charge))


func aim(world: World2D, from: Vector2, way: Vector2, at_charge: float) -> Dictionary:
	var reach := cone_length(at_charge)
	var surface := find_surface(world, from, way, reach)
	var strip := spread(world, surface, at_charge) if surface and show_spread else {}
	return {
		position = surface.position if surface else from + way * reach,
		hit = not surface.is_empty(),
		area = cone(world, from, way, at_charge),
		strip = strip.transform * PackedVector2Array([
			Vector2(-strip.left, 0), Vector2(-strip.left, -strip.height),
			Vector2(strip.right, -strip.height), Vector2(strip.right, 0)]) if strip else PackedVector2Array(),
		target = null,
		recoil = _recoil(surface, from, way, at_charge),
	}


## At the nearest wall that would throw him, on either side (see `wall_aim`). Not when
## the ground would: near it, or in the coyote time, straight down is the way up.
func unaimed_direction(world: World2D, from: Vector2) -> Vector2:
	if not wall_aim or off_floor_time == 0.0:
		return Vector2.ZERO
	var reach := cone_length(0.0)
	if _has_support(find_surface(world, from, Vector2.DOWN, reach), from, Vector2.DOWN):
		return Vector2.ZERO
	var best := Vector2.ZERO
	var distance := INF
	for side: float in [-1.0, 1.0]:
		var way := Vector2(side, 0.0).rotated(deg_to_rad(wall_aim_angle) * side)
		var surface := find_surface(world, from, way, reach)
		if surface.is_empty() or absf(surface.normal.x) < 0.7 or not _has_support(surface, from, way):
			continue
		var found := absf(surface.contact.x - from.x)
		if found < distance:
			distance = found
			best = way
	return best


## The outline of the cone, cut by the level: `from` and then SLICES + 1 points
## from one side to the other.
func cone(world: World2D, from: Vector2, way: Vector2, at_charge: float) -> PackedVector2Array:
	var reach := cone_length(at_charge)
	var half := cone_half_angle(at_charge)
	var points := PackedVector2Array([from])
	for i in SLICES + 1:
		var to := from + way.rotated(lerpf(-half, half, float(i) / SLICES)) * reach
		var hit := ray(world, from, to)
		points.append(hit.position if hit else to)
	return points


## The ground or wall that the middle of the cone meets, as `position` (on the
## middle line), `contact` (on the surface) and `normal`, or empty.
func find_surface(world: World2D, from: Vector2, way: Vector2, reach: float) -> Dictionary:
	var nearest := {}
	var distance := INF
	for side: float in [0.0, -SURFACE_HALF_WIDTH, SURFACE_HALF_WIDTH]:
		var start := from + way.orthogonal() * side
		var hit := ray(world, start, start + way * reach)
		if hit.is_empty() or -way.dot(hit.normal) < sin(deg_to_rad(GRAZING_ANGLE)):
			continue
		var found := start.distance_to(hit.position)
		if found < distance:
			distance = found
			nearest = {position = from + way * found, contact = hit.position, normal = hit.normal}
	return nearest


## The strip that the air covers on a surface: how far to the `left` and to the
## `right` it gets (a wall stops it; past a ledge it goes on straight), its `height`, its full `reach`
## and its `transform` (origin where the wind hits, up is away from the surface).
## Empty if it doesn't spread.
func spread(world: World2D, surface: Dictionary, at_charge: float) -> Dictionary:
	var reach := lerpf(spread_reach, charged_spread_reach, at_charge)
	if reach <= 0.0:
		return {}
	var place := Transform2D(Vector2.UP.angle_to(surface.normal), surface.contact)
	var sides := {}
	for side: float in [-1.0, 1.0]:
		var start := place * Vector2(0.0, -SPREAD_CLEARANCE)
		var wall := ray(world, start, place * Vector2(side * reach, -SPREAD_CLEARANCE))
		sides[side] = start.distance_to(wall.position) if wall else reach
	return {left = sides[-1.0], right = sides[1.0], height = reach * WindSplash.HEIGHT, reach = reach, transform = place}


## The knight is thrown at once: what throws him is right next to him.
func _start() -> void:
	var world := get_world_2d()
	var reach := cone_length(charge)
	_surface = find_surface(world, global_position, direction, reach)
	_strip = spread(world, _surface, charge) if _surface else {}
	Debug.event("spell", "cone at %s length %.0f charge %.2f %s" % [
		global_position.round(), reach, charge, "on the level" if _surface else "in the air"])
	var recoil := _recoil(_surface, global_position, direction, charge)
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and recoil:
		player.push(recoil, not _has_support(_surface, global_position, direction))
	_draw_cone(world, global_position, reach, cone_half_angle(charge))


## Throws the enemies that the wind has got to by now.
func _advance(delta: float) -> void:
	var world := get_world_2d()
	var origin := global_position
	var reach := cone_length(charge)
	var half := cone_half_angle(charge)
	var front := reach * WindCone.front(_age)
	if _spread_age >= 0.0:
		_spread_age += delta
	elif _surface and front >= origin.distance_to(_surface.position):
		_spread_age = delta
		_play_burst()
		if _strip:
			_draw_splash(_strip)
	# The part of the strip that the air covers so far.
	var strip := {}
	if _strip and _spread_age >= 0.0:
		var spread_front: float = _strip.reach * WindSplash.front(_spread_age)
		strip = _strip.duplicate()
		strip.left = minf(_strip.left, spread_front)
		strip.right = minf(_strip.right, spread_front)

	_deflect_shots(world, front, half, strip)
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead or enemy.get_instance_id() in _caught:
			continue
		var middle := enemy.global_position + ENEMY_MIDDLE
		var offset := middle - origin
		if _touches_cone(offset, front, half) and ray(world, origin, middle).is_empty():
			_catch(enemy, signf(offset.x), offset.length() / reach)
		elif strip and _touches_strip(world, strip, middle):
			var from_contact: Vector2 = middle - _surface.contact
			# On a wall, away from it.
			var side := signf(from_contact.x if absf(_surface.normal.y) > 0.5 else _surface.normal.x)
			_catch(enemy, side, from_contact.length() / strip.reach)


## Whether an enemy is where the wind is or will get to.
func will_catch(enemy: Enemy) -> bool:
	if enemy.get_instance_id() in _caught:
		return true
	var world := get_world_2d()
	var middle := enemy.global_position + ENEMY_MIDDLE
	return _touches_cone(middle - global_position, cone_length(charge), cone_half_angle(charge)) \
			and ray(world, global_position, middle).is_empty() \
		or not _strip.is_empty() and _touches_strip(world, _strip, middle)


## Sends back what the enemies shoot: the way he aimed or, blowing down at the ground, to
## the side it is on. A projectile is in the group "enemy_projectiles" and has
## deflect(way), which turns it against the enemies.
func _deflect_shots(world: World2D, front: float, half: float, strip: Dictionary) -> void:
	for shot: Node2D in get_tree().get_nodes_in_group("enemy_projectiles"):
		if shot.get_instance_id() in _caught:
			continue
		var offset := shot.global_position - global_position
		if not (_touches_cone(offset, front, half) and ray(world, global_position, shot.global_position).is_empty()) \
				and not (strip and _touches_strip(world, strip, shot.global_position)):
			continue
		_caught[shot.get_instance_id()] = true
		var way := direction
		if direction.y > 0.5:
			way = Vector2(-1.0 if offset.x < 0.0 else 1.0, -0.2).normalized()
		Debug.event("spell", "wind deflected %s to %s" % [shot.name, way.snapped(Vector2.ONE * 0.01)])
		if parry_projectiles and shot is BoneShot and is_instance_valid(shot.shooter) and _is_parry(shot.strike_in()):
			_parry(shot.shooter)
		shot.deflect(way)
		_play_burst()


func _catch(enemy: Enemy, side: float, distance: float) -> void:
	_caught[enemy.get_instance_id()] = true
	_affect_enemy(enemy, side, clampf(distance, 0.0, 1.0))
	_play_burst()


## Once, when it first meets something.
func _play_burst() -> void:
	if not _burst_played:
		_burst_played = true
		_play_sound(burst_sound)


## The speed he is thrown at, or zero.
func _recoil(surface: Dictionary, from: Vector2, way: Vector2, at_charge: float) -> Vector2:
	var strength := 0.0
	if _has_support(surface, from, way):
		strength = 1.0
	elif can_air_push:
		strength = air_recoil
	return -way * strength * lerpf(player_push, charged_player_push, at_charge)


## Whether there is something to push him: ground or a wall right next to him, or
## the floor he has just walked off (`coyote_time`).
func _has_support(surface: Dictionary, from: Vector2, way: Vector2) -> bool:
	if off_floor_time <= coyote_time and way.y >= sin(deg_to_rad(GRAZING_ANGLE)):
		return true
	if surface.is_empty():
		return false
	var middle: Vector2 = from + PLAYER_MIDDLE - surface.contact
	return middle.dot(surface.normal) - PLAYER_RADIUS <= push_distance


func _touches_cone(offset: Vector2, reach: float, half: float) -> bool:
	var distance := offset.length()
	if distance <= ENEMY_SIZE:
		return true
	return distance <= reach + ENEMY_SIZE \
		and absf(direction.angle_to(offset)) <= half + asin(ENEMY_SIZE / distance)


func _touches_strip(world: World2D, strip: Dictionary, middle: Vector2) -> bool:
	var place: Transform2D = strip.transform
	var local := place.affine_inverse() * middle
	var nearest := local.clamp(Vector2(-strip.left, -strip.height), Vector2(strip.right, 0.0))
	return local.distance_to(nearest) <= ENEMY_SIZE \
		and ray(world, place * Vector2(0.0, -SPREAD_CLEARANCE), middle).is_empty()


func _draw_cone(world: World2D, origin: Vector2, reach: float, half: float) -> void:
	var drawing := WindCone.new()
	drawing.sheet = cone_sheet
	drawing.setup(cone(world, origin, direction, charge), direction, reach, half)
	drawing.position = origin
	drawing.z_index = z_index
	get_parent().add_child(drawing)


func _draw_splash(strip: Dictionary) -> void:
	var splash := WindSplash.new()
	splash.sheet = splash_sheet
	splash.reach = strip.reach
	splash.left = strip.left
	splash.right = strip.right
	splash.transform = strip.transform
	splash.z_index = z_index
	get_parent().add_child(splash)


## Whether a blow that lands in `strike_in` seconds was met in time.
func _is_parry(strike_in: float) -> bool:
	return parry and _age + strike_in <= parry_window


func _parry(enemy: Enemy) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and player.can_act():
		player.parry.start(enemy, self)


func is_attack() -> bool:
	return false


func _affect_enemy(enemy: Enemy, side: float, distance: float) -> void:
	if _is_parry(enemy.strike_in()):
		_parry(enemy)
		return
	enemy.spread_fire()
	var push := enemy_push.lerp(charged_enemy_push, charge)
	push.x *= side * lerpf(1.0, edge_strength, distance)
	enemy.take_hit(0, self, enemy.pushed(push))
	enemy.arm_slam({
		gust = get_instance_id(),
		charge = charge,
		min_speed = slam_min_speed,
		transfer = bump_transfer,
	})
