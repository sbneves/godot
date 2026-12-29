class_name Rooms
extends RefCounted
## The rooms of a run: stretches of the levels, cut out of them by room.gd. Nothing here is a scene:
## to change a room, change its line; to add one, add a line and run its test ("roguelite: ...").
## Everything is in tiles: x is the tile in the level and y the row whose top is the floor (as in the
## maps of tools/scenery, a ground of height h is at the row 2 - h).
## - `level`, `from`, `to`: the stretch. A wall closes it at each end.
## - `kind`: COMBAT opens its prize when every enemy is dead; the others, on getting to it.
## - `start`: where he arrives.
## - `exit`: where the prize and the doors are, in a row of EXIT_WIDTH tiles from there on. `mirrored`: to the left.
##   `exit_spots`: the three spots by hand, for where they don't fit in a row.
## - `foes`: groups to choose from, as [stage, wave, wave...]. The stage is the earliest part of the run
##   where the group comes (see Run.stage()); a wave is a list of [kind, x, y], with KINDS.
## - `top`: coins above this row are left out (out of reach in the room).

enum Kind { COMBAT, MIXED, MOVEMENT }

const KIND_NAMES := {Kind.COMBAT: "Combate", Kind.MIXED: "Mista", Kind.MOVEMENT: "Movimento"}
const KIND_COLORS := {
	Kind.COMBAT: Color(0.95, 0.35, 0.3), Kind.MIXED: Color(1.0, 0.72, 0.3), Kind.MOVEMENT: Color(0.45, 0.85, 0.95)}
const KINDS := {
	s = preload("res://enemies/slime/slime.tscn"),
	m = preload("res://enemies/maw/maw.tscn"),
	b = preload("res://enemies/bones/bones.tscn"),
	t = preload("res://enemies/tar/tar.tscn"),
	w = preload("res://enemies/wraith/wraith.tscn"),
}
const EXIT_WIDTH := 7.6
## The last room of every run.
const FINAL := "trono"

const ALL := {
	# --- combat
	"capela": {level = 1, from = 51, to = 80, kind = Kind.COMBAT, name = "Capela", start = [52.5, 1], exit = [72.2, -1], foes = [
		[0, [["s", 60, 1], ["s", 65, 1], ["s", 69, 1]]],
		[0, [["s", 60, 1], ["m", 67, 1]]],
		[1, [["m", 65, 1], ["b", 75, -1]]],
		[2, [["m", 61, 1], ["m", 68, 1]], [["b", 75, -1], ["s", 60, 1], ["s", 66, 1]]]]},
	"nave": {level = 2, from = 21, to = 53, kind = Kind.COMBAT, name = "Nave", start = [51.5, 0], exit = [30, -2], mirrored = true, foes = [
		[0, [["m", 38, 2], ["s", 34, 2]]],
		[1, [["m", 42, 2], ["m", 35, 2]]],
		[1, [["t", 38, 2], ["s", 34, 2], ["s", 42, 2]]],
		[2, [["m", 42, 2], ["m", 35, 2]], [["t", 38, 2], ["b", 26, -2]]]]},
	"capela_fechada": {level = 2, from = 131, to = 168, kind = Kind.COMBAT, name = "Capela fechada", start = [132.5, -11], exit = [159.4, -14], foes = [
		[1, [["m", 148, -9], ["m", 155, -9]]],
		[1, [["b", 156, -9], ["s", 146, -9], ["s", 151, -9]]],
		[2, [["m", 146, -9], ["m", 155, -9]], [["t", 151, -9], ["b", 156, -9]]]]},
	"ossuario": {level = 4, from = 29, to = 57, kind = Kind.COMBAT, name = "Ossuário", start = [30.5, 1], exit = [47.6, 1], top = -6, foes = [
		[0, [["s", 39, -1], ["s", 42, -1], ["s", 48, 1]]],
		[1, [["t", 48, 1], ["s", 41, -1]]],
		[2, [["t", 46, 1], ["t", 53, 1]], [["m", 50, 1], ["s", 40, -1]]]]},
	"poco_de_ossos": {level = 4, from = 156, to = 181, kind = Kind.COMBAT, name = "Poço de ossos", start = [157.5, -2], exit = [173, 0], top = -5, foes = [
		[1, [["t", 168, 0], ["t", 175, 0]]],
		[1, [["m", 168, 0], ["s", 172, 0], ["s", 177, 0]]],
		[2, [["t", 167, 0], ["t", 176, 0]], [["m", 170, 0], ["t", 178, 0]]]]},
	"campo": {level = 5, from = 103, to = 150, kind = Kind.COMBAT, name = "Campo de batalha", start = [104.5, 1], exit = [142.2, -1], foes = [
		[1, [["w", 122, -4], ["s", 126, 1], ["s", 131, 1]]],
		[1, [["b", 131, 1], ["m", 124, 1]]],
		[2, [["w", 120, -4], ["w", 131, -5]], [["m", 128, 1], ["b", 138, -1]]]]},
	# --- mixed
	"cemiterio": {level = 1, from = 6, to = 51, kind = Kind.MIXED, name = "Cemitério", start = [8, 2], exit = [42.4, 0], foes = [
		[0, [["s", 33, 2], ["s", 38, 2]]],
		[0, [["s", 25, -1], ["s", 36, 2]]],
		[1, [["m", 36, 2]]],
		[2, [["m", 34, 2], ["b", 40, 2]]]]},
	"quintal": {level = 3, from = 21, to = 66, kind = Kind.MIXED, name = "Quintal", start = [22.5, 1], exit = [57.8, -4], foes = [
		[0, [["s", 30, 1], ["s", 49, -3]]],
		[1, [["b", 51, -3]]],
		[1, [["m", 49, -3]]],
		[2, [["b", 52, -3], ["m", 31, 1]]]]},
	"igreja": {level = 3, from = 184, to = 226, kind = Kind.MIXED, name = "Igreja", start = [185.5, -5], exit = [217.6, -11], foes = [
		[0, [["s", 199, -7], ["s", 205, -9], ["s", 212, -11]]],
		[1, [["b", 213, -11], ["s", 199, -7]]],
		[2, [["b", 213, -11], ["m", 205, -9]]]]},
	"brecha": {level = 5, from = 6, to = 58, kind = Kind.MIXED, name = "Brecha", start = [8, 0], exit = [49.6, -1], foes = [
		[1, [["w", 36, -5]]],
		[1, [["s", 28, 0], ["b", 41, 0]]],
		[2, [["w", 26, -7], ["w", 40, -5]]]]},
	# --- movement
	"ponte": {level = 1, from = 72, to = 115, kind = Kind.MOVEMENT, name = "Ponte quebrada", start = [73.5, -1], exit = [106.6, 1]},
	"torre": {level = 1, from = 106, to = 137, kind = Kind.MOVEMENT, name = "Torre de vigia", start = [107.5, 1], exit = [128.8, -7]},
	"sino": {level = 2, from = 90, to = 124, kind = Kind.MOVEMENT, name = "Torre do sino", start = [91.5, -3], exit = [115.8, -14]},
	"moinho": {level = 3, from = 84, to = 118, kind = Kind.MOVEMENT, name = "Moinho", start = [85.5, 1], exit_spots = [[107.5, -6], [112.4, -7], [115.8, -7]]},
	"escalada": {level = 4, from = 44, to = 75, kind = Kind.MOVEMENT, name = "Escalada", start = [45.5, 1], exit = [65, -9], stage = 1},
	"abismo": {level = 5, from = 150, to = 183, kind = Kind.MOVEMENT, name = "Abismo", start = [151.5, -11], exit = [174.8, -9], stage = 1},
	# --- the end: the flag of the level comes back when the last wave is dead
	"trono": {level = 5, from = 183, to = 216, kind = Kind.COMBAT, name = "Trono", start = [184.5, -6], exit = [208, -8], stage = 99, foes = [
		[0, [["w", 197, -11], ["s", 194, -6], ["s", 201, -6]],
			[["m", 193, -6], ["b", 210, -8], ["s", 200, -6]],
			[["t", 200, -6], ["m", 205, -6], ["w", 192, -11]]]]},
}


static func level_path(id: String) -> String:
	return "res://levels/level_%02d.tscn" % ALL[id].level


## The earliest stage where the room comes.
static func stage(id: String) -> int:
	if ALL[id].has("stage"):
		return ALL[id].stage
	var first := 99
	for group: Array in ALL[id].get("foes", []):
		first = mini(first, group[0])
	return first


## Where the prize and the two doors stand, in level coordinates.
static func exit_spots(id: String) -> Array[Vector2]:
	var room: Dictionary = ALL[id]
	var spots: Array[Vector2] = []
	if room.has("exit_spots"):
		for spot: Array in room.exit_spots:
			spots.append(Vector2(spot[0], spot[1]) * 16.0)
	else:
		var way := -1.0 if room.get("mirrored", false) else 1.0
		for offset: float in [0.8, 3.6, 6.7]:
			spots.append(Vector2(room.exit[0] + way * offset, room.exit[1]) * 16.0)
	return spots
