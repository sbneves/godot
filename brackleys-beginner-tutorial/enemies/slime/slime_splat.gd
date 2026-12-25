extends Node2D
## An enemy of goo that pops (see goo_enemy.gd): it bursts into a crown of goo, and its face falls
## back and sinks in the puddle, which bubbles and dries up. The drops that fly off are
## in slime_drops.gd. Only a visual; it frees itself. Its origin is on the ground.
## The sheets (Goo.SHEETS) are made by tools/spell_fx/render.mjs, which has the same cells, origins and FPS.

const BURST_CELL := Vector2(72.0, 42.0)
const MELT_CELL := Vector2(40.0, 34.0)
## Height of the origin in both cells, from the bottom. Sideways it is in the middle.
const BELOW := 1.0
const FPS := 30.0
## The puddle doesn't hang over a ledge, but there is always room for the eye.
const EYE_HALF := 6.0
const WORLD_MASK := 1

## Whose goo it is, one of Goo.SHEETS. The burst has one row per variation.
var goo := &"slime"
## Drawn facing left, like the slime was.
var mirrored := false
## The moving platform it is on, if any.
var ride: Node2D
var _ride_offset := Vector2.ZERO
var _burst: Texture2D
var _melt: Texture2D
var _age := 0.0
var _variation := 0
## How far there is ground to each side.
var _left := 0.0
var _right := 0.0
## The parts of the burst that are not inside a wall.
var _open: Array[Rect2] = []


func _ready() -> void:
	_burst = Goo.SHEETS[goo].burst
	_melt = Goo.SHEETS[goo].melt
	z_index = 1  # in front of the ground
	material = ShaderMaterial.new()
	material.shader = Enemy.FLASH_SHADER
	if Level.current_light:
		Level.current_light.apply(material)
	if ride:
		_ride_offset = global_position - ride.global_position
	_variation = randi() % int(_burst.get_height() / BURST_CELL.y)
	_left = _ground(-1.0)
	_right = _ground(1.0)
	if _left + _right > 0.0:
		_left = maxf(_left, EYE_HALF)
		_right = maxf(_right, EYE_HALF)
	var left := _wall(-1.0)
	var right := _wall(1.0)
	var top := BELOW - BURST_CELL.y
	_open = [
		Rect2(-left.x, top, left.x + right.x, BURST_CELL.y),
		Rect2(-BURST_CELL.x / 2.0, top, BURST_CELL.x / 2.0 - left.x, -left.y - top),
		Rect2(right.x, top, BURST_CELL.x / 2.0 - right.x, -right.y - top),
	]


func _physics_process(_delta: float) -> void:
	if is_instance_valid(ride):
		global_position = ride.global_position + _ride_offset


func _process(delta: float) -> void:
	_age += delta
	if frame() >= _melt.get_width() / MELT_CELL.x:
		queue_free()
	if Level.current_light:
		Lamp.light(self, material)  # the lights can move and go out
	queue_redraw()


func frame() -> int:
	return int(_age * FPS)


func _draw() -> void:
	if _left + _right > 0.0:
		_draw_part(_melt, MELT_CELL, Vector2(frame(), 0.0),
			Rect2(-_left, BELOW - MELT_CELL.y, _left + _right, MELT_CELL.y))
	if frame() < _burst.get_width() / BURST_CELL.x:
		for part in _open:
			_draw_part(_burst, BURST_CELL, Vector2(frame(), _variation), part)


## Draws the `part` (from the origin) of the image in a cell of a sheet.
func _draw_part(sheet: Texture2D, cell: Vector2, place: Vector2, part: Rect2) -> void:
	if part.size.x <= 0.0 or part.size.y <= 0.0:
		return
	var from := part.position
	var to := part.size
	if mirrored:
		from.x = -part.end.x
		to.x = -to.x  # a negative width mirrors the image in place
	draw_texture_rect_region(sheet, Rect2(part.position, to),
		Rect2(place * cell + Vector2(cell.x / 2.0, cell.y - BELOW) + from, part.size))


## Distance to the wall on a side, and how high the wall is.
func _wall(side: float) -> Vector2:
	var reach := BURST_CELL.x / 2.0
	var hit := _touch(Vector2(0.0, -3.0), Vector2(side * reach, -3.0))
	if hit.is_empty():
		return Vector2(reach, 0.0)
	var distance := absf(hit.position.x - global_position.x)
	var height := 3.0
	while height < BURST_CELL.y and _hits(Vector2(0.0, -height), Vector2(side * (distance + 2.0), -height)):
		height += 2.0
	return Vector2(distance, height)


## Up to where there is ground, and no wall, on a side.
func _ground(side: float) -> float:
	var reach := 0.0
	while reach < MELT_CELL.x / 2.0:
		var next := reach + 2.0
		if _hits(Vector2(side * reach, -3.0), Vector2(side * next, -3.0)) \
				or not _hits(Vector2(side * next, -3.0), Vector2(side * next, 3.0)):
			break
		reach = next
	return reach


func _hits(from: Vector2, to: Vector2) -> bool:
	return not _touch(from, to).is_empty()


func _touch(from: Vector2, to: Vector2) -> Dictionary:
	return get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(to_global(from), to_global(to), WORLD_MASK))
