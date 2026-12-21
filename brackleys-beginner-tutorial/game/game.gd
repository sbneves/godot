extends Node2D
## The scene that is running while playing (game/game.tscn). It holds what is
## the same in every level (the knight with his camera, pause menu, touch
## controls) and loads the current level from GameState under it.
## It also wires the level flow: when the knight dies the music stops, and
## when his death animation is over the level restarts.

## Loaded level (a Level). Named "Level" in the tree.
var level: Level

@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D


func _ready() -> void:
	level = load(GameState.current_level_path()).instantiate()
	level.name = "Level"
	add_child(level)
	# Draw the level behind the knight and the overlays.
	move_child(level, 0)
	player.global_position = level.spawn_position()
	level.apply_camera_limits(camera)
	camera.reset_smoothing()

	player.died.connect(_on_player_died)
	player.death_finished.connect(GameState.restart_level)
	GameState.begin_level()
	# After a death the music stopped: start it again with the level.
	Music.play_level(level.music)


func _on_player_died() -> void:
	Music.play_death()
