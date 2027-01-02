class_name ThinDrop
extends RefCounted
## Lets a body (the knight, or the ghost that shows his flight) down through the thin platforms, the ones
## that he can jump through from below: when he holds the stick down on one, or flies down in flames.

## How far below his feet he lets go, and how far he falls before thin platforms hold him again, px.
const DEPTH := 10.0
## How far around his feet, and above them, the pieces of the platform are let go of.
const REACH := 32.0
const HEIGHT := 12.0

var body: CharacterBody2D
## The pieces he is falling through now, and where he let go.
var _pieces: Array[RID] = []
var _from := 0.0


func _init(falling: CharacterBody2D) -> void:
	body = falling


## Makes everything thin around his feet stop holding him, until end(). False, and
## nothing changes, if solid ground holds him. With the middle of his body over the platform and
## only a side of it over solid ground, or the top of a wall, he is moved clear of that.
## All the pieces around at once: a one-way shape lets go only of who is deep enough inside it,
## and his body is round, so where two pieces meet the corner of the other one would catch him.
func let_go() -> bool:
	var area := RectangleShape2D.new()
	area.size = Vector2(REACH * 2.0, HEIGHT + DEPTH)
	var found: Array[RID] = []
	for hit in _touching(area, Vector2(0.0, (DEPTH - HEIGHT) / 2.0)):
		if hit.rid not in _pieces and hit.rid not in found and _is_thin(hit):
			found.append(hit.rid)
			PhysicsServer2D.body_add_collision_exception(body.get_rid(), hit.rid)
	if found.is_empty():
		return false
	for distance in int(Player.BODY_RADIUS) + 1:
		for side: float in [1.0, -1.0]:
			var shift := Vector2(distance * side, 0.0)
			if not body.test_move(body.global_transform.translated(shift), Vector2(0.0, DEPTH)) \
					and not (distance and body.test_move(body.global_transform, shift)):
				body.global_position += shift
				_pieces.append_array(found)
				_from = body.global_position.y
				return true
	for piece in found:
		PhysicsServer2D.body_remove_collision_exception(body.get_rid(), piece)
	return false


## Call it after each move: he is through.
func update() -> void:
	if _pieces and (body.is_on_floor() or absf(body.global_position.y - _from) > DEPTH):
		end()


## His flight is over: what he is inside of still lets him fall, and what is under him holds him.
func end_flight() -> void:
	if _pieces.is_empty():
		return
	_from = body.global_position.y
	var circle := CircleShape2D.new()
	circle.radius = Player.BODY_RADIUS
	for hit in _touching(circle, Player.BODY_MIDDLE):
		if hit.rid in _pieces:
			return
	end()


func end() -> void:
	for piece in _pieces:
		PhysicsServer2D.body_remove_collision_exception(body.get_rid(), piece)
	_pieces.clear()


func _touching(shape: Shape2D, middle: Vector2) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, body.global_position + middle)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return body.get_world_2d().direct_space_state.intersect_shape(query)


## Several tiles share a body, so a tile layer is thin only if every tile under his feet is:
## keep solid tiles and one-way ones in separate layers.
func _is_thin(hit: Dictionary) -> bool:
	if hit.collider is TileMapLayer:
		var tiles: TileMapLayer = hit.collider
		var found := false
		for x: float in [-Player.BODY_RADIUS, 0.0, Player.BODY_RADIUS]:
			for y: float in [2.0, DEPTH]:
				var tile := tiles.get_cell_tile_data(tiles.local_to_map(tiles.to_local(body.global_position + Vector2(x, y))))
				if tile == null or tile.get_collision_polygons_count(0) == 0:
					continue
				if not tile.is_collision_polygon_one_way(0, 0):
					return false
				found = true
		return found
	var platform: CollisionObject2D = hit.collider
	return platform.is_shape_owner_one_way_collision_enabled(platform.shape_find_owner(hit.shape))
