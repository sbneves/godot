class_name Level
extends Node2D
## Root of every level scene (levels/level_XX.tscn). A level only holds its
## own content: tiles, coins, enemies, platforms, hazards, labels. The knight,
## camera, HUD, pause menu and touch controls come from game/game.tscn, which
## loads the current level (GameState.current_level_path()) and puts the
## knight at the PlayerSpawn marker. See ARCHITECTURE.md.

## Music for this level. Empty = the default level music, if there is one.
@export var music: AudioStream

@export_group("Camera limits")
## World coordinates the camera may not show past. The defaults are Godot's
## "no limit".
@export var camera_limit_left := -10000000
@export var camera_limit_top := -10000000
@export var camera_limit_right := 10000000
@export var camera_limit_bottom := 10000000


## Where the knight starts: the PlayerSpawn marker, or the level origin.
func spawn_position() -> Vector2:
	var spawn := get_node_or_null("PlayerSpawn") as Node2D
	return spawn.global_position if spawn else global_position


func apply_camera_limits(camera: Camera2D) -> void:
	camera.limit_left = camera_limit_left
	camera.limit_top = camera_limit_top
	camera.limit_right = camera_limit_right
	camera.limit_bottom = camera_limit_bottom
