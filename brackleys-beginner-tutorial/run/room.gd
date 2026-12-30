class_name Room
extends Node2D
## A room of a run: builds itself inside the scene of its biome (Biomes.ALL) that game.gd has just loaded, by putting
## blocks one after the other, each beginning at the height where the last one ended. The doors are in the last block,
## which has nothing else but the prize before them, and only rock after it.
## - An open room: he can run to the doors.
## - A locked one: the last block before the doors closes when he is inside, and its enemies only come then.
## - The final challenge of the biome is one big block, with waves, and the flag comes after them.

const TILE := Biomes.TILE
const FLOOR_Y := Biomes.FLOOR_Y
const SOLID := Vector2i(6, 1)  # any solid tile of world_tiles.tres: it isn't seen
const DEPTH := 26  # rows of ground under each block, as in its picture
const LEDGE := 30.0
const COIN_HEIGHT := 10.0
## He has to be this far past the bars, in tiles, for them to close. They are at GATE_IN from each end of the block, or at its `gates`.
const LOCK_AT := 2.1
const GATE_IN := 1.5
const INSIDE := 14.0  # px from the bars, and from where the doors begin
const COUNTS := &"counts"
const GROW_TIME := 0.4
const WAVE_PAUSE := 0.9
const AMBUSH_PAUSE := 0.7
## An enemy doesn't appear this near him, unless he stays there for so long.
const SPAWN_DISTANCE := 64.0
const SPAWN_PATIENCE := 2.0
const VIEW_BELOW := 112.0  # what is seen under the lowest place where a block begins...
const VIEW_UNDER_PIT := 64.0  # ...and under the deepest hole
const VIEW_ABOVE := 330.0
const COIN := preload("res://objects/aether.tscn")
const CHEST := preload("res://objects/chest.tscn")
const LEDGE_SCENE := preload("res://objects/one_way_platform.tscn")
const THORNS := preload("res://objects/thorns.tscn")
const GOAL := preload("res://objects/goal.tscn")
const FOES := {
	s = preload("res://enemies/slime/slime.tscn"),
	m = preload("res://enemies/maw/maw.tscn"),
	b = preload("res://enemies/bones/bones.tscn"),
	t = preload("res://enemies/tar/tar.tscn"),
	w = preload("res://enemies/wraith/wraith.tscn"),
}

## Every enemy that he has to kill is dead, or there are none.
var is_clear := false
var is_locked := false
## What it is made of, in order: {id, data, x (tile where it begins), height}.
var pieces: Array[Dictionary] = []
var _plan: Dictionary
var _waves: Array = []
var _alive := 0
var _gates: Array[RoomGate] = []
## The chest before the doors, or the shop: both have unlock(), is_open and `opened`.
var _prize: Node2D
var _doors: Array[RoomDoor] = []


## Before the level is in the tree. `plan`: see Run.state.
static func build(level: Level, plan: Dictionary) -> Room:
	var room := Room.new()
	room.name = "Room"
	room._plan = plan
	var biome: Dictionary = Biomes.ALL[plan.biome]
	var ids: Array = [biome.finale] if plan.is_finale else [Biomes.START] + plan.blocks + [Biomes.DOORS]
	var x := 0
	var height := 0
	var ground: TileMapLayer = level.get_node("Ground")
	var lowest := 0.0
	var highest := 0
	for id: String in ids:
		var data: Dictionary = biome.blocks[id]
		var piece := {id = id, data = data, x = x, height = height}
		room.pieces.append(piece)
		room._lay(piece, ground, biome.pictures % id, biome.blocks_top)
		for stretch: Array in data.ground:
			lowest = maxf(lowest, FLOOR_Y - (height + stretch[2]) * TILE + VIEW_UNDER_PIT)
		lowest = maxf(lowest, FLOOR_Y - height * TILE + VIEW_BELOW)
		highest = maxi(highest, height)
		x += data.width
		height += data.rise
	level.get_node("PlayerSpawn").position = room.spots("spawn")[0]
	level.camera_limit_left = 0
	level.camera_limit_right = int(x * TILE)
	level.camera_limit_bottom = int(lowest)
	level.camera_limit_top = int(FLOOR_Y - highest * TILE - VIEW_ABOVE)
	level.add_child(room)
	return room


## A place in tiles inside a piece, in the level.
static func place(piece: Dictionary, tile: float, height: float) -> Vector2:
	return Vector2((piece.x + tile) * TILE, FLOOR_Y - (piece.height + height) * TILE)


## Where `key` (spawn, prize, doors, goal) is, in the only piece that has it.
func spots(key: String) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for piece in pieces:
		if piece.data.has(key):
			var there: Array = piece.data[key]
			for spot: Array in there if there[0] is Array else [there]:
				found.append(place(piece, spot[0], spot[1]))
	return found


## The block that locks him in, or empty.
func trap() -> Dictionary:
	return pieces[-2] if _plan.locked else {}


# --- putting it together -----------------------------------------------------

func _lay(piece: Dictionary, ground: TileMapLayer, picture: String, top: float) -> void:
	var data: Dictionary = piece.data
	var row: int = 2 - piece.height
	for stretch: Array in data.ground:
		_fill(ground, piece.x + stretch[0], piece.x + stretch[1], row - stretch[2], row + DEPTH - 2)
	for slab: Array in data.get("slabs", []):
		_fill(ground, piece.x + slab[0], piece.x + slab[1], row - slab[2], row - slab[2] + slab[3])
	var sprite := Sprite2D.new()
	sprite.name = "Picture_" + piece.id
	sprite.texture = load(picture)
	sprite.centered = false
	sprite.position = Vector2(piece.x * TILE, top - piece.height * TILE)
	add_child(sprite)


func _fill(ground: TileMapLayer, from: int, to: int, top: int, bottom: int) -> void:
	for x in range(from, to):
		for y in range(top, bottom):
			ground.set_cell(Vector2i(x, y), 0, SOLID)


func _ready() -> void:
	add_to_group("room")
	var last: Dictionary = pieces[-1]
	_add_end(0.0, Vector2.RIGHT)
	_add_end((last.x + last.data.width) * TILE, Vector2.LEFT)
	for piece in pieces:
		_furnish(piece)
	if _plan.is_finale:
		_waves = pieces[0].data.waves.duplicate(true)
		is_locked = true
		_next_wave(false)
		return
	if Run.state.prize == "shop":
		_prize = RoomShop.new()
	else:
		_prize = CHEST.instantiate()
		_prize.contents = Run.chest_of(Run.state.prize, Run.RISKY_COINS if _plan.risky else 0)
		_prize.is_locked = true
	_prize.name = "Prize"
	_prize.position = spots("prize")[0]
	_prize.opened.connect(_open_doors)
	add_child(_prize)
	var places := spots("doors")
	for i in Run.state.doors.size():
		var door := RoomDoor.new()
		door.leads_to = Run.state.doors[i]
		# A single one, to the final challenge, is in the middle.
		door.position = places[1] if Run.state.doors.size() == 1 else places[i]
		add_child(door)
		_doors.append(door)
	if _plan.locked:
		for tile: float in trap().data.get("gates", [GATE_IN, trap().data.width - GATE_IN]):
			var gate := RoomGate.new()
			gate.position = place(trap(), tile, trap().data.ground.filter(func(stretch): return tile < stretch[1])[0][2])
			add_child(gate)
			_gates.append(gate)
	else:
		_clear()


func _furnish(piece: Dictionary) -> void:
	var data: Dictionary = piece.data
	for ledge: Array in data.get("ledges", []):
		for i: int in ledge[2]:
			_put(LEDGE_SCENE, place(piece, ledge[0], ledge[1]) + Vector2(LEDGE * (i + 0.5), 4.0))
	for thorn: Array in data.get("thorns", []):
		_put(THORNS, place(piece, thorn[0] + thorn[1] / 2.0, thorn[2])).scale.x = thorn[1]
	for coin: Array in data.get("coins", []) + data.get("extra", []):
		_put_coin(place(piece, coin[0], coin[1]))
	if data.has("treasure"):
		var at := place(piece, data.treasure[0], data.treasure[1])
		if _plan.treasure.get("block") == piece.id:
			var treasure: Chest = CHEST.instantiate()
			treasure.name = "Treasure"
			treasure.contents = Run.treasure_of(_plan.treasure.prize)
			treasure.position = at
			add_child(treasure)
		else:
			_put_coin(at)
	if _plan.locked and piece == trap():
		return  # They come later.
	for foe: Array in data.get("foes", []):
		if foe[3] <= _plan.difficulty:
			_put_foe(foe, place(piece, foe[1], foe[2]), false)


## Nobody gets out of the room over the rock at its ends.
func _add_end(x: float, inwards: Vector2) -> void:
	var end := StaticBody2D.new()
	var line := WorldBoundaryShape2D.new()
	line.normal = inwards
	var shape := CollisionShape2D.new()
	shape.shape = line
	end.position.x = x
	end.add_child(shape)
	add_child(end)


func _put(scene: PackedScene, at: Vector2) -> Node2D:
	var node: Node2D = scene.instantiate()
	node.position = at
	add_child(node, true)
	return node


func _put_coin(floor_spot: Vector2) -> void:
	_put(COIN, floor_spot - Vector2(0, COIN_HEIGHT))


# --- the fight ---------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if is_locked and not is_clear and _gates:
		_keep_in()
	if _gates.is_empty() or is_locked or is_clear:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player and player.can_act():
		var x := player.global_position.x
		if x > _gates[0].global_position.x + LOCK_AT * TILE and x < _gates[1].global_position.x - LOCK_AT * TILE:
			_lock()


## The bars only open when all of them are dead, so none may get past the bars.
func _keep_in() -> void:
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_meta(COUNTS) and not enemy.is_dead:
			enemy.global_position.x = clampf(enemy.global_position.x, _gates[0].global_position.x + INSIDE, _gates[1].global_position.x - INSIDE)


func _lock() -> void:
	is_locked = true
	Debug.event("run", "locked in %s" % trap().id)
	for gate in _gates:
		gate.close()
	get_tree().call_group("run_hud", "announce", "Emboscada!")
	for wave: Array in trap().data.ambush:
		_waves.append(wave.filter(func(foe): return foe[3] <= _plan.difficulty))
	await get_tree().create_timer(AMBUSH_PAUSE, false).timeout
	_next_wave(true)


func _next_wave(growing: bool) -> void:
	var wave: Array = _waves.pop_front()
	var piece: Dictionary = pieces[0] if _plan.is_finale else trap()
	_alive += wave.size()
	for foe: Array in wave:
		_put_foe(foe, place(piece, foe[1], foe[2]), growing, true)


## `counts`: the way out waits for it to die.
func _put_foe(foe: Array, at: Vector2, growing: bool, counts := false) -> void:
	var enemy: Enemy = FOES[foe[0]].instantiate()
	enemy.position = at
	if not _plan.is_finale:
		enemy.end_x = pieces[-1].x * TILE - INSIDE
	if counts:
		enemy.set_meta(COUNTS, true)
	enemy.died.connect(_on_enemy_died.bind(counts))
	if growing:
		_grow(enemy)
	else:
		add_child(enemy, true)


## Not on top of the knight: it waits a little for him to leave.
func _grow(enemy: Enemy) -> void:
	var patience := SPAWN_PATIENCE
	var player := get_tree().get_first_node_in_group("player") as Player
	while patience > 0.0 and is_instance_valid(player) and player.global_position.distance_to(to_global(enemy.position)) < SPAWN_DISTANCE:
		await get_tree().physics_frame
		if not is_inside_tree():
			enemy.free()
			return
		patience -= get_physics_process_delta_time()
	add_child(enemy, true)
	enemy.scale = Vector2.ONE * 0.1
	enemy.create_tween().tween_property(enemy, "scale", Vector2.ONE, GROW_TIME)


func _on_enemy_died(_enemy: Enemy, counts: bool) -> void:
	Run.count_kill()
	if not counts:
		return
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
	if is_locked:
		get_tree().call_group("run_hud", "announce", "Caminho livre!")
	for gate in _gates:
		gate.open()
	if _prize:
		_prize.unlock()
	else:
		var goal := GOAL.instantiate()
		goal.position = spots("goal")[0]
		add_child.call_deferred(goal)


func _open_doors() -> void:
	for door in _doors:
		door.unlock()
