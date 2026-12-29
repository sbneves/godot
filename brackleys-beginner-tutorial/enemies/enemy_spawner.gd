class_name EnemySpawner
extends Marker2D
## Keeps adding enemies to the level, of one kind or of all: one every `interval` seconds, at a random
## spot of a flat strip of ground. Put it with its origin on the ground, at the
## left end of the strip (see levels/sandbox_combat.tscn).

const GROW_TIME := 0.25  # a new enemy pops up from the ground

## `choice` when every kind takes part.
const MIX := -1

## The kinds of enemy it can create. The first one is the common one; there are fewer of the others.
@export var enemy_scenes: Array[PackedScene]
## Seconds between enemies.
@export var interval := 3.0
## Length of the strip, to the right of the spawner.
@export var width := 100.0
## Never spawns closer than this to the knight.
@export var player_distance := 80.0
## Skips a turn while this many of its enemies are alive, so a long session
## doesn't slow the phone down.
@export var max_alive := 30
## The same, only for the ones that are not the common kind: they attack.
@export var max_hunters := 5

## Which kind comes, an index in `enemy_scenes` or MIX. Chosen in the pause menu; static, so it
## stays the same after a death.
static var choice := MIX

## The blows throw the knight as always, but take no health (Player.take_damage()). Chosen in the pause
## menu too; it only counts where there is a spawner.
static var infinite_health := false

var _alive := 0
var _hunters := 0
## Every kind once in random order, then again.
var _bag: Array[int] = []


func _ready() -> void:
	add_to_group("enemy_spawner")
	var timer := Timer.new()
	timer.name = "Timer"
	timer.wait_time = interval
	# Counted with the physics, like the rest of the gameplay.
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.autostart = true
	timer.timeout.connect(spawn)
	add_child(timer)


## The names of the choices, from MIX on.
func choice_name() -> String:
	return "Mix" if choice == MIX else _title(enemy_scenes[choice])


## The next choice: its enemies replace the ones that are there, and the first comes at once.
func next_choice() -> void:
	choice = choice + 1 if choice + 1 < enemy_scenes.size() else MIX
	Debug.event("spawner", "choice %s" % choice_name())
	_bag.clear()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	spawn.call_deferred()


## Turned on, he also gets back what he had lost.
func set_infinite_health(on: bool) -> void:
	infinite_health = on
	Debug.event("spawner", "infinite health %s" % ("on" if on else "off"))
	if on:
		var player := get_tree().get_first_node_in_group("player") as Player
		player.heal(player.stats.max_health)


func _title(scene: PackedScene) -> String:
	return scene.resource_path.get_file().get_basename().capitalize()


## The kind of the next enemy.
func _pick_kind() -> int:
	if choice != MIX:
		return choice
	if _bag.is_empty():
		_bag.assign(range(enemy_scenes.size()))
		_bag.shuffle()
	var kind: int = _bag.pop_back()
	return kind if _hunters < max_hunters else 0


func spawn() -> void:
	if _alive >= max_alive:
		return
	var kind := _pick_kind()
	var is_hunter := kind != 0
	if is_hunter and _hunters >= max_hunters:
		return
	var enemy: Node2D = enemy_scenes[kind].instantiate()
	enemy.position = global_position + Vector2(_pick_x(), 0.0)
	if "direction" in enemy:
		enemy.direction = [-1, 1].pick_random()
	_alive += 1
	_hunters += int(is_hunter)
	enemy.tree_exited.connect(func():
		_alive -= 1
		_hunters -= int(is_hunter))
	# Next to the spawner, so the enemies' coordinates are the level's.
	get_parent().add_child(enemy, true)
	enemy.scale = Vector2.ONE * 0.1
	enemy.create_tween().tween_property(enemy, "scale", Vector2.ONE, GROW_TIME)
	Debug.event("spawner", "%s spawned at x=%.0f (%d alive)" % [enemy.name, enemy.position.x, _alive])


## A random spot along the strip, leaving out the part around the knight.
func _pick_x() -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return randf_range(0.0, width)
	var player_x := player.global_position.x - global_position.x
	var left := clampf(player_x - player_distance, 0.0, width)  # free length on his left
	var right_start := clampf(player_x + player_distance, 0.0, width)
	var free := left + width - right_start
	if free <= 0.0:
		return 0.0 if player_x > width / 2.0 else width
	var x := randf_range(0.0, free)
	return x if x < left else right_start + x - left
