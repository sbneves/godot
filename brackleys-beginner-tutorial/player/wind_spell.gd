class_name WindSpell
extends Spell
## Wind: a cone blown from the knight, all at once, that throws everything in it
## without hurting. Not a projectile: it has no flight and no burst. Charging
## makes it longer, wider and stronger. Walls and ground stop it, so nothing
## behind them is touched, and both the aim preview and the drawing (WindCone)
## are cut there.
##
## What throws the knight himself is only the ground or a wall: if the middle of
## the cone meets one (see find_surface()), he goes the opposite way he shot, at
## the same speed from any distance. Enemies never throw him back, and neither
## does empty air, unless `air_recoil` is set.

## Shape without charge and fully charged. The angle is from the middle to
## either side.
@export var length := 36.0
@export var charged_length := 96.0
@export var half_angle := 24.0
@export var charged_half_angle := 32.0
## Push on enemies: sideways (x), to the side of him they are on, and up (y,
## negative). At the far end of the cone only `edge_strength` of the sideways
## push is left.
@export var enemy_push := Vector2(210.0, -160.0)
@export var charged_enemy_push := Vector2(480.0, -230.0)
@export_range(0.0, 1.0) var edge_strength := 0.8
## Speed the knight is thrown at. Without charge, shooting at the ground is as
## high as a jump (the way up on touch, where there is no jump button).
@export var player_push := 335.0
@export var charged_player_push := 460.0
## The part of that speed he gets when the cone meets no ground or wall: 0 =
## none, 1 = the same, so he can fly without end.
@export_range(0.0, 1.0) var air_recoil := 0.0
## The frames of the cone (see wind_cone.gd) and of the air that spreads over
## the ground or wall that throws him (see wind_splash.gd).
@export var cone_sheet: Texture2D
@export var splash_sheet: Texture2D

## An enemy is caught when this circle around its middle touches the cone.
const ENEMY_SIZE := 6.0
## Half the width of what looks for ground under him: with his feet on the very
## edge of a platform it still finds it, and a wall he is leaning on doesn't count.
const SURFACE_HALF_WIDTH := 4.5
## Only grazing the ground (aiming at an enemy a little downward) doesn't throw
## him: the shot has to be at least this many degrees into the surface.
const GRAZING_ANGLE := 25.0
## Slices of the cone, each one cut where its ray meets the level.
const SLICES := 32


func _ready() -> void:
	_play_sound(cast_sound)


func _physics_process(_delta: float) -> void:
	if _done:
		return
	_done = true
	_blow()
	queue_free()


func cone_length(at_charge: float) -> float:
	return lerpf(length, charged_length, at_charge)


func cone_half_angle(at_charge: float) -> float:
	return deg_to_rad(lerpf(half_angle, charged_half_angle, at_charge))


func aim(world: World2D, from: Vector2, way: Vector2, at_charge: float) -> Dictionary:
	var reach := cone_length(at_charge)
	var surface := find_surface(world, from, way, reach)
	var strength := 1.0 if surface else air_recoil
	return {
		position = surface.position if surface else from + way * reach,
		hit = not surface.is_empty(),
		area = cone(world, from, way, at_charge),
		recoil = -way * strength * lerpf(player_push, charged_player_push, at_charge),
	}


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
## middle line) and `normal`, or empty.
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
			nearest = {position = from + way * found, normal = hit.normal}
	return nearest


func _blow() -> void:
	var world := get_world_2d()
	var origin := global_position
	var reach := cone_length(charge)
	var half := cone_half_angle(charge)

	var hits := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead:
			continue
		var offset := enemy.global_position + ENEMY_MIDDLE - origin
		if _touches_cone(offset, reach, half) and ray(world, origin, origin + offset).is_empty():
			hits += 1
			_affect_enemy(enemy, signf(offset.x), clampf(offset.length() / reach, 0.0, 1.0))

	var surface := find_surface(world, origin, direction, reach)
	Debug.event("spell", "cone at %s length %.0f charge %.2f hit %d %s" % [
		origin.round(), reach, charge, hits, "on the level" if surface else "in the air"])
	var strength := 1.0 if surface else air_recoil
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and strength > 0.0:
		_affect_player(player, -direction * strength)

	_draw_cone(world, origin, reach, half)
	if surface:
		_draw_splash(surface)
	if surface or hits:
		_play_sound(burst_sound)


func _touches_cone(offset: Vector2, reach: float, half: float) -> bool:
	var distance := offset.length()
	if distance <= ENEMY_SIZE:
		return true
	return distance <= reach + ENEMY_SIZE \
		and absf(direction.angle_to(offset)) <= half + asin(ENEMY_SIZE / distance)


func _draw_cone(world: World2D, origin: Vector2, reach: float, half: float) -> void:
	var drawing := WindCone.new()
	drawing.sheet = cone_sheet
	drawing.setup(cone(world, origin, direction, charge), direction, reach, half)
	drawing.position = origin
	drawing.z_index = z_index
	get_parent().add_child(drawing)


func _draw_splash(surface: Dictionary) -> void:
	var splash := WindSplash.new()
	splash.sheet = splash_sheet
	splash.charge = charge
	splash.position = surface.position
	splash.rotation = Vector2.UP.angle_to(surface.normal)
	splash.z_index = z_index
	get_parent().add_child(splash)


func _affect_enemy(enemy: Enemy, side: float, distance: float) -> void:
	var push := enemy_push.lerp(charged_enemy_push, charge)
	push.x *= side * lerpf(1.0, edge_strength, distance)
	enemy.take_hit(0, self, push)


func _affect_player(player: Player, away: Vector2) -> void:
	player.push(away * lerpf(player_push, charged_player_push, charge))
