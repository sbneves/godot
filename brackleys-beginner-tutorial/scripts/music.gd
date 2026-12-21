extends AudioStreamPlayer
## Background music (autoload `Music`). It lives across scene changes, so the
## level music keeps playing between the menu and the level.
## On death the level music stops and the death music plays. There is no death
## music asset yet: while `death_music` is empty, death is silent. To add one,
## import the file and set `death_music` in scenes/music.tscn.

@export var level_music: AudioStream
@export var death_music: AudioStream


func _ready() -> void:
	if stream == null:
		stream = level_music


## Starts the level music, unless it is already playing (coming from the
## menu it just goes on; after a death it starts again from the top).
func play_level() -> void:
	if stream == level_music and playing:
		return
	stream = level_music
	play()
	Debug.event("music", "level music started")


func play_death() -> void:
	stop()
	if death_music:
		stream = death_music
		play()
		Debug.event("music", "level music stopped, death music started")
	else:
		Debug.event("music", "level music stopped, no death music yet (silence)")
