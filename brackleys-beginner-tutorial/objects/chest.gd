class_name Chest
extends Node2D
## A chest that hides what he collects: it opens when he gets to it, and what is inside comes out. The aether flies to
## him; soul embers and runes, which are nowhere else, stay over the chest for him to take.
## Placed on the floor, with a tile free at each side.

signal opened

const SHEET := preload("res://assets/sprites/chest.png")
const CELL := Vector2(40, 36)
const ORIGIN := Vector2(20, 35)
const FPS := 20.0
const FRAMES := 16
const REACH := Vector2(14.0, 20.0)
const OUT_AT := 0.25  # seconds after it begins to open
const MOUTH := Vector2(0.0, -12.0)
## Where what stays floats, and how far apart.
const HOVER := -25.0
const SPACING := 26.0
const LOCKED_ALPHA := 0.35
const SOUND := preload("res://assets/sounds/power_up.wav")
## What can be inside, by name -> what makes it.
const KINDS: Array[String] = ["aether", "big_aether", "ember", "big_ember", "rune"]
const AETHER := preload("res://objects/aether.tscn")

## Any mix of KINDS, as many as wanted.
@export var contents: Array[String] = []
## Pale, and it doesn't open.
var is_locked := false
var is_open := false
var _age := 0.0


func _ready() -> void:
	add_to_group("chests")
	if is_locked:
		modulate.a = LOCKED_ALPHA
	if GameState.was_done(get_path()):  # what he left in it is still there
		is_open = true
		_age = 10.0
		_let_out(false)


func unlock() -> void:
	is_locked = false
	modulate.a = 1.0


## Of all the aether inside, for the total of the level.
func aether_value() -> int:
	return contents.count("aether") + Aether.BIG_VALUE * contents.count("big_aether")


## The fewest pieces of aether that are worth `amount`.
static func aether_pieces(amount: int) -> Array[String]:
	var pieces: Array[String] = []
	for i in amount / Aether.BIG_VALUE:
		pieces.append("big_aether")
	for i in amount % Aether.BIG_VALUE:
		pieces.append("aether")
	return pieces


func _physics_process(delta: float) -> void:
	if is_open:
		var before := _age
		_age += delta
		if before < OUT_AT and _age >= OUT_AT:
			_let_out(true)
		if int(before * FPS) != int(_age * FPS) and before * FPS < FRAMES:
			queue_redraw()
		return
	if is_locked:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not player.can_act():
		return
	var away := (player.global_position - global_position).abs()
	if away.x <= REACH.x and away.y <= REACH.y:
		_open()


func _open() -> void:
	is_open = true
	GameState.mark_done(get_path())
	Debug.event("chest", "%s opens: %s" % [name, contents])
	var sound := AudioStreamPlayer.new()
	sound.name = "Sound"
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.volume_db = -10.0
	add_child(sound)
	sound.play()
	opened.emit()


## `is_new`: it flies out of the mouth; otherwise it is already in its place.
func _let_out(is_new: bool) -> void:
	var still := contents.filter(func(kind): return not kind.ends_with("aether"))
	var loose := contents.size() - still.size()
	var stood := 0
	var flown := 0
	for i in contents.size():
		var kind := contents[i]
		var thing := _make(kind)
		thing.name = "Thing%d" % i  # the same after a checkpoint
		if thing is Aether:
			var way := (flown + 0.5) / loose * 2.0 - 1.0
			flown += 1
			thing.position = MOUTH + Vector2(0.0 if is_new else way * 16.0, 0.0 if is_new else -6.0)
			if is_new:
				thing.pop(Vector2(way * 70.0, -120.0), 0.35 + 0.05 * flown)
		else:
			thing.position.x = (stood - (still.size() - 1) / 2.0) * SPACING
			stood += 1
			var from := MOUTH - Vector2(thing.position.x, 0.0)
			thing.come_out(from, Vector2(0.0, HOVER))
			if not is_new:
				thing._out = 1.0
				thing.offset = Vector2(0.0, HOVER)
		add_child(thing)


func _make(kind: String) -> Collectible:
	match kind:
		"aether", "big_aether":
			var aether: Aether = AETHER.instantiate()
			aether.is_big = kind == "big_aether"
			return aether
		"ember", "big_ember":
			var ember := SoulEmber.new()
			ember.is_big = kind == "big_ember"
			return ember
	assert(kind == "rune", "unknown contents: " + kind)
	return Rune.new()


func _draw() -> void:
	var frame := mini(int(_age * FPS), FRAMES - 1) if is_open else 0
	draw_texture_rect_region(SHEET, Rect2(-ORIGIN, CELL), Rect2(Vector2(frame, 0) * CELL, CELL))
