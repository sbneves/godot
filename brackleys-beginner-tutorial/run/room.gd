class_name Room
extends Node2D
## A room of a run (see rooms.gd): cuts its stretch out of a level that game.gd has just loaded. It takes away the
## checkpoints, the flag, the enemies and whatever is outside, closes both ends, and puts in the enemies of the
## room, its prize and the two doors.

## What shows past each end: enough for him not to be under the touch stick, or under the buttons.
const MARGIN_LEFT := 5
const MARGIN_RIGHT := 4
const TILE := 16.0
const ABOVE := -60  # the row where the walls begin
const BELOW := 20
## The stone of the walls: the end wall that every level has. Level -> x and row of its face; FACE rows of it are used.
const FACES := {1: [238, -7], 2: [198, -25], 3: [226, -20], 4: [226, -19], 5: [216, -23]}
const FACE_ROWS := 7
const GROW_TIME := 0.4
const WAVE_PAUSE := 0.9
## A wave doesn't appear this near him, unless he stays there for so long.
const SPAWN_DISTANCE := 64.0
const SPAWN_PATIENCE := 2.0
const GOAL := preload("res://objects/goal.tscn")

var id: String
var is_clear := false
var _data: Dictionary
var _waves: Array = []
var _alive := 0
var _prize: RoomPrize
var _doors: Array[RoomDoor] = []


## Before the level is in the tree.
static func cut(level: Level, room_id: String) -> Room:
	var room := Room.new()
	room.name = "Room"
	room.id = room_id
	room._data = Rooms.ALL[room_id]
	var from: int = room._data.from
	var to: int = room._data.to
	for part: String in ["Checkpoints", "Goal", "Enemies", "LeftWall"]:
		var node := level.get_node_or_null(part)
		if node:
			level.remove_child(node)
			node.free()
	for coin: Node2D in level.get_node("Coins").get_children():
		var at := coin.position / TILE
		if at.x < from or at.x > to or at.y < room._data.get("top", -99):
			coin.free()
	level.get_node("PlayerSpawn").position = Vector2(room._data.start[0], room._data.start[1]) * TILE
	level.camera_limit_left = int((from - MARGIN_LEFT) * TILE)
	level.camera_limit_right = int((to + MARGIN_RIGHT) * TILE)
	level.add_child(room)
	return room


func _ready() -> void:
	add_to_group("room")
	_add_wall(_data.from, -1.0)
	_add_wall(_data.to, 1.0)
	if Run.state.foes >= 0:
		_waves = _data.foes[Run.state.foes].slice(1)
	var spots := Rooms.exit_spots(id)
	if not Run.is_last_room():
		_prize = RoomPrize.new()
		_prize.kind = Run.state.prize
		_prize.position = spots[0]
		_prize.taken.connect(_open_doors)
		add_child(_prize)
		for i in Run.state.doors.size():
			var door := RoomDoor.new()
			door.leads_to = Run.state.doors[i]
			door.position = spots[i + 1]
			add_child(door)
			_doors.append(door)
	if _waves:
		_next_wave(false)
	if _data.kind != Rooms.Kind.COMBAT:
		_clear()


# --- the fight ---------------------------------------------------------------

func _next_wave(growing: bool) -> void:
	for foe: Array in _waves.pop_front():
		var enemy: Enemy = Rooms.KINDS[foe[0]].instantiate()
		enemy.position = Vector2(foe[1], foe[2]) * TILE
		_alive += 1
		enemy.died.connect(_on_enemy_died)
		if growing:
			_grow(enemy)
		else:
			add_child(enemy, true)


## Not on top of the knight: it waits a little for him to leave.
func _grow(enemy: Enemy) -> void:
	var patience := SPAWN_PATIENCE
	var player := get_tree().get_first_node_in_group("player") as Player
	while patience > 0.0 and player and player.global_position.distance_to(to_global(enemy.position)) < SPAWN_DISTANCE:
		await get_tree().physics_frame
		if not is_inside_tree():
			enemy.free()
			return
		patience -= get_physics_process_delta_time()
	add_child(enemy, true)
	enemy.scale = Vector2.ONE * 0.1
	enemy.create_tween().tween_property(enemy, "scale", Vector2.ONE, GROW_TIME)


func _on_enemy_died(_enemy: Enemy) -> void:
	Run.count_kill()
	_alive -= 1
	if _alive > 0:
		return
	if _waves:
		Debug.event("run", "next wave")
		await get_tree().create_timer(WAVE_PAUSE, false).timeout
		_next_wave(true)
	elif not is_clear:
		_clear()


func _clear() -> void:
	is_clear = true
	Debug.event("run", "room clear")
	if _data.kind == Rooms.Kind.COMBAT:
		get_tree().call_group("run_hud", "announce", "Sala limpa!")
	if _prize:
		_prize.unlock()
	else:
		var goal := GOAL.instantiate()
		goal.position = Rooms.exit_spots(id)[1]
		add_child.call_deferred(goal)


func _open_doors() -> void:
	for door in _doors:
		door.unlock()


# --- the walls ---------------------------------------------------------------

## Closes the end at the tile `x`; `side`: where the outside is. The stone of the level where it is open, black behind it.
func _add_wall(x: int, side: float) -> void:
	var wall := StaticBody2D.new()
	wall.name = "WallLeft" if side < 0.0 else "WallRight"
	wall.position.x = x * TILE
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4.0, BELOW - ABOVE) * TILE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = Vector2(side * shape.size.x / 2.0, (ABOVE + BELOW) / 2.0 * TILE)
	wall.add_child(collision)
	add_child(wall)

	var level: Level = get_parent()
	var ground: TileMapLayer = level.get_node("Ground")
	var picture: Sprite2D = level.get_node("GroundPicture")
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.size = Vector2(60.0, BELOW - ABOVE) * TILE
	dark.position = Vector2(0.0 if side > 0.0 else -dark.size.x, ABOVE * TILE)
	wall.add_child(dark)
	var face: Array = FACES[_data.level]
	var inside := x if side < 0.0 else x - 1
	for row in range(ABOVE, BELOW):
		if ground.get_cell_source_id(Vector2i(inside, row)) != -1:
			continue
		var stone := Sprite2D.new()
		stone.texture = picture.texture
		stone.material = picture.material
		stone.centered = false
		stone.region_enabled = true
		stone.region_rect = Rect2(Vector2(face[0], face[1] + posmod(row, FACE_ROWS)) * TILE - picture.position, Vector2(2.0, 1.0) * TILE)
		stone.flip_h = side < 0.0
		stone.position = Vector2(0.0 if side > 0.0 else -2.0 * TILE, row * TILE)
		wall.add_child(stone)
