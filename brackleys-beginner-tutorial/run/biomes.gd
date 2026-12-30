class_name Biomes
extends RefCounted
## The biomes of a run, in order. Each has ROOMS rooms made of BLOCKS blocks each, dealt from its list, and then
## its final challenge. Only the first one is done; to add one: its blocks (tools/scenery/blocks.py), a scene with its
## background and light in run/, and a line in ALL.

const ROOMS := 3
const BLOCKS := 5
## The rooms go up and down with their blocks: never farther than this from where they begin, in tiles.
const MAX_DRIFT := 8
## Blocks with an optional way that each room has, at least.
const MIN_OPTIONAL := 2
const Moonlight := preload("res://run/blocks_moonlight.gd")

const ALL := [
	{name = "Luar", scene = "res://run/moonlight.tscn", blocks = Moonlight.ALL, blocks_top = Moonlight.TOP, pictures = "res://assets/scenery/moonlight/blocks/%s.png", finale = "patio"},
]
## The blocks that aren't dealt: every room begins and ends with these.
const START := "start"
const DOORS := "doors"
const TILE := 16.0
## The height 0 of the first block is at this y, as in the levels.
const FLOOR_Y := 32.0


## The blocks that can be dealt.
static func deck(biome: int) -> Array:
	return ALL[biome].blocks.keys().filter(func(id): return id not in [START, DOORS, ALL[biome].finale])


## The blocks of each room of a biome. None comes twice. The last one of each room can lock him in.
static func deal(biome: int) -> Array:
	var ids := deck(biome)
	var rooms := []
	for attempt in 5000:
		ids.shuffle()
		rooms = range(ROOMS).map(func(i: int): return ids.slice(i * BLOCKS, (i + 1) * BLOCKS))
		if range(ROOMS).all(func(i: int): return is_good_room(biome, rooms[i], i)):
			return rooms
	push_error("no good deal of blocks")
	return rooms


static func is_good_room(biome: int, ids: Array, index: int) -> bool:
	var height := 0
	var optional := 0
	for id: String in ids:
		var block: Dictionary = ALL[biome].blocks[id]
		height += block.rise
		optional += int(block.has("extra"))
		if absi(height) > MAX_DRIFT or index == 0 and block.has("late"):
			return false
	return optional >= MIN_OPTIONAL and ALL[biome].blocks[ids[-1]].has("ambush")


static func rooms_in_biome() -> int:
	return ROOMS + 1


## In a whole run.
static func total_rooms() -> int:
	return ALL.size() * rooms_in_biome()
