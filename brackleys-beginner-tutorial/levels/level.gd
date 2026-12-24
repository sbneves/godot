class_name Level
extends Node2D
## Root of every level scene (levels/level_XX.tscn). A level only holds its
## own content: tiles, coins, enemies, platforms, hazards, labels. The knight,
## camera, HUD, pause menu and touch controls come from game/game.tscn, which
## loads the current level (GameState.current_level_path()) and puts the
## knight at the PlayerSpawn marker. See ARCHITECTURE.md.

## Music for this level. Empty = the default level music, if there is one.
@export var music: AudioStream
## The light of the scenery on the knight and the enemies. Empty = they keep their own colors.
@export var light: LevelLight
## The picture of the moving platforms and one-way blocks (see objects/platform_sprite.gd). Empty = the usual one.
@export var platform_skin: Texture2D

@export_group("Camera limits")
## World coordinates the camera may not show past. The defaults are Godot's
## "no limit".
@export var camera_limit_left := -10000000
@export var camera_limit_top := -10000000
@export var camera_limit_right := 10000000
@export var camera_limit_bottom := 10000000


## `light` and `platform_skin` of the level that is loaded, for what is in it.
static var current_light: LevelLight
static var current_platform_skin: Texture2D


func _enter_tree() -> void:
	current_light = light
	current_platform_skin = platform_skin


## Where the knight starts: the PlayerSpawn marker, or the level origin.
func spawn_position() -> Vector2:
	var spawn := get_node_or_null("PlayerSpawn") as Node2D
	return spawn.global_position if spawn else global_position


func apply_camera_limits(camera: Camera2D) -> void:
	camera.limit_left = camera_limit_left
	camera.limit_top = camera_limit_top
	camera.limit_right = camera_limit_right
	camera.limit_bottom = camera_limit_bottom
