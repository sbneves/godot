class_name EnemySpawner
extends Marker2D
## Keeps adding enemies to the level: one every `interval` seconds, at a random
## spot of a flat strip of ground. Put it with its origin on the ground, at the
## left end of the strip (see levels/sandbox_combat.tscn).

const GROW_TIME := 0.25  # a new enemy pops up from the ground

@export var enemy_scene: PackedScene
## Seconds between enemies.
@export var interval := 3.0
## Length of the strip, to the right of the spawner.
@export var width := 100.0
## Never spawns closer than this to the knight.
@export var player_distance := 80.0
## Skips a turn while this many of its enemies are alive, so a long session
## doesn't slow the phone down.
@export var max_alive := 30

var _alive := 0


func _ready() -> void:
	var timer := Timer.new()
	timer.name = "Timer"
	timer.wait_time = interval
	# Counted with the physics, like the rest of the gameplay.
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.autostart = true
	timer.timeout.connect(spawn)
	add_child(timer)


func spawn() -> void:
	if _alive >= max_alive:
		return
	var enemy: Node2D = enemy_scene.instantiate()
	enemy.position = global_position + Vector2(_pick_x(), 0.0)
	if "direction" in enemy:
		enemy.direction = [-1, 1].pick_random()
	_alive += 1
	enemy.tree_exited.connect(func(): _alive -= 1)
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
