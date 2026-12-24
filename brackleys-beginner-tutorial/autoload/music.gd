extends AudioStreamPlayer
## Background music (autoload `Music`). It lives across scene changes, so the
## level music keeps playing between the menu and the level.
## On death the level music stops and the death music plays.
## The game has no music for now: while `level_music` and `death_music` are
## empty, it is silent. To add a track, import the file and set it in
## autoload/music.tscn.

@export var level_music: AudioStream
@export var death_music: AudioStream


func _ready() -> void:
	if level_music:
		play_level()


## False while there is nothing to play, so the menus can hide its volume.
func has_music() -> bool:
	return stream != null


## Starts the level music, unless it is already playing (coming from the
## menu it just goes on; after a death it starts again from the top).
## A level can bring its own track (Level.music); without one it uses
## `level_music`.
func play_level(track: AudioStream = null) -> void:
	var wanted := track if track else level_music
	if stream == wanted and playing:
		return
	stream = wanted
	if wanted == null:
		return
	play()
	Debug.event("music", "level music started")


func play_death() -> void:
	if not playing and death_music == null:
		return
	stop()
	if death_music:
		stream = death_music
		play()
		Debug.event("music", "level music stopped, death music started")
	else:
		Debug.event("music", "level music stopped, no death music (silence)")
