extends Node2D
## The drops that a dying enemy of goo loses (see goo_enemy.gd): they fly, stick to the ground,
## walls and ceilings they touch, run down the walls and dry up. Only a visual; it frees
## itself after finish(), once they are gone.
## The sheets (Goo.SHEETS) are made by tools/spell_fx/render.mjs, which has the same cells,
## origins and FPS. They have one row per size. "drop" has one column per direction, and in "drip"
## the wall is on its left.

const DROP_CELL := Vector2(14.0, 14.0)
const SPLAT_CELL := Vector2(16.0, 8.0)
const DRIP_CELL := Vector2(8.0, 24.0)
const SURFACE := 7.0  # of the ground in "splat", and of the spot that was hit in "drip", from the top
const FPS := 30.0
const SIZES: Array[int] = [0, 0, 0, 1, 1, 2]  # rows, the smaller ones more often
const GRAVITY := 620.0
const FLIGHT_TIME := 1.5  # at most
const WORLD_MASK := 1

## Whose goo it is, one of Goo.SHEETS.
var goo := &"slime"
var _drop: Texture2D
var _splat: Texture2D
var _drip: Texture2D
var _drops: Array[Dictionary] = []
var _finished := false


func _ready() -> void:
	_drop = Goo.SHEETS[goo].drop
	_splat = Goo.SHEETS[goo].splat
	_drip = Goo.SHEETS[goo].drip
	top_level = true  # the drops are in the coordinates of the level
	z_index = 1  # in front of the ground they stick to
	material = ShaderMaterial.new()
	material.shader = Enemy.FLASH_SHADER
	if Level.current_light:
		Level.current_light.apply(material)


func throw(from: Vector2, velocity: Vector2) -> void:
	_drops.append({
		position = from, velocity = velocity, size = SIZES.pick_random(), age = 0.0,
		normal = Vector2.ZERO,  # of the surface it stuck to
		room = 0.0,  # to run down a wall, until the ground
		ride = null, offset = Vector2.ZERO,  # the moving platform it stuck to
	})


## No more drops will come.
func finish() -> void:
	_finished = true


func _physics_process(delta: float) -> void:
	var space := get_world_2d().direct_space_state
	for drop in _drops:
		drop.age += delta
		if drop.normal != Vector2.ZERO:
			if is_instance_valid(drop.ride):
				drop.position = drop.ride.global_position + drop.offset
			continue
		drop.velocity.y += GRAVITY * delta
		var next: Vector2 = drop.position + drop.velocity * delta
		var hit := space.intersect_ray(
			PhysicsRayQueryParameters2D.create(drop.position, next, WORLD_MASK))
		if hit.is_empty() or hit.normal == Vector2.ZERO:
			drop.position = next
			continue
		drop.position = hit.position
		drop.normal = hit.normal
		drop.age = 0.0
		if absf(hit.normal.x) > 0.7:
			drop.room = _room_below(hit.position + hit.normal)
		if hit.collider is AnimatableBody2D:
			drop.ride = hit.collider
			drop.offset = hit.position - hit.collider.global_position
	_drops = _drops.filter(_is_left)
	if _finished and _drops.is_empty():
		queue_free()
		return
	if Level.current_light and not _drops.is_empty():
		Lamp.light(self, material)
	queue_redraw()


func _room_below(from: Vector2) -> float:
	var most := DRIP_CELL.y - SURFACE
	var hit := get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, most), WORLD_MASK))
	return most if hit.is_empty() else hit.position.y - from.y


func _is_left(drop: Dictionary) -> bool:
	if drop.normal == Vector2.ZERO:
		return drop.age < FLIGHT_TIME
	return int(drop.age * FPS) < _splat.get_width() / SPLAT_CELL.x


# A negative size mirrors the image in place.
func _draw() -> void:
	for drop in _drops:
		var at: Vector2 = drop.position
		var frame := Vector2(int(drop.age * FPS), drop.size)
		if drop.normal == Vector2.ZERO:
			var directions := roundi(_drop.get_width() / DROP_CELL.x)
			frame.x = posmod(roundi(drop.velocity.angle() / TAU * directions), directions)
			draw_texture_rect_region(_drop, Rect2(at - DROP_CELL / 2.0, DROP_CELL), Rect2(frame * DROP_CELL, DROP_CELL))
		elif absf(drop.normal.x) > 0.7:
			var on_left: bool = drop.normal.x > 0.0
			var shown := Vector2(DRIP_CELL.x, SURFACE + drop.room)
			draw_texture_rect_region(_drip,
				Rect2(at - Vector2(0.0 if on_left else DRIP_CELL.x, SURFACE), shown * Vector2(1.0 if on_left else -1.0, 1.0)),
				Rect2(frame * DRIP_CELL, shown))
		else:
			var above: bool = drop.normal.y < 0.0
			draw_texture_rect_region(_splat,
				Rect2(at - Vector2(SPLAT_CELL.x / 2.0, SURFACE if above else SPLAT_CELL.y - SURFACE), SPLAT_CELL * Vector2(1.0, 1.0 if above else -1.0)),
				Rect2(frame * SPLAT_CELL, SPLAT_CELL))
