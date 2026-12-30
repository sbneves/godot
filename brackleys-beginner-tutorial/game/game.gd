extends Node2D
## The scene that is running while playing (game/game.tscn). It holds what is
## the same in every level (the knight with his camera, pause menu, touch
## controls, HUD) and loads the current level from GameState under it.
## It also wires the level flow: when the knight dies the music stops, and
## when his death animation is over the level restarts, from the last
## checkpoint he touched. When he reaches the
## goal he celebrates and the "Level complete" screen opens.
## In a run (autoload Run) the level is the scene of a biome, and run/room.gd builds the room in it, and both ends
## lead to run/run_panel.gd.

## Time to enjoy the confetti before the "Level complete" screen.
const WIN_DELAY := 1.4

## Loaded level (a Level). Named "Level" in the tree.
var level: Level
## Value of all the aether in the level.
var _coins_total := 0

@onready var player: Player = $Player
@onready var camera: GameCamera = $Player/Camera2D
@onready var hud: CanvasLayer = $HUD
@onready var level_complete: CanvasLayer = $LevelComplete
@onready var run_panel: RunPanel = $RunPanel


func _ready() -> void:
	level = load(GameState.current_level_path()).instantiate()
	level.name = "Level"
	if Run.active:
		Room.build(level, Run.state.plan)
	add_child(level)
	# Draw the level behind the knight and the overlays.
	move_child(level, 0)
	player.global_position = _start_position()
	level.apply_camera_limits(camera)
	player.set_light(level.light)
	camera.snap()
	for coin in get_tree().get_nodes_in_group("coins"):
		if level.is_ancestor_of(coin):
			_coins_total += coin.value
	for chest: Chest in get_tree().get_nodes_in_group("chests"):
		if not chest.is_open:
			_coins_total += chest.aether_value()

	if Run.active:
		if Run.health > 0:
			player.health = Run.health
		Run.healed.connect(player.heal)
	hud.set_health(player.health, player.stats.max_health, false)
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	player.death_finished.connect(_on_death_finished)
	GameState.level_completed.connect(_on_level_completed)
	GameState.begin_level()
	# After a death the music stopped: start it again with the level.
	Music.play_level(level.music)


## The last checkpoint, or the start of the level.
func _start_position() -> Vector2:
	if GameState.has_checkpoint():
		var checkpoint := get_node_or_null(GameState.checkpoint_path()) as Node2D
		if checkpoint:
			return checkpoint.global_position
	return level.spawn_position()


func _on_player_died() -> void:
	Music.play_death()


func _on_death_finished() -> void:
	if Run.active:
		run_panel.open_end(false)
	else:
		GameState.restart_level()


func _on_level_completed() -> void:
	player.win()
	get_tree().create_timer(WIN_DELAY, false).timeout.connect(_open_level_complete)


func _open_level_complete() -> void:
	if Run.active:
		run_panel.open_end(true)
		return
	level_complete.open(GameState.level_score(), _coins_total)
