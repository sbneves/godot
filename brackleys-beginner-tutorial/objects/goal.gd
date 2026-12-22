extends Area2D
## The flag at the end of a level: when the knight reaches it, the level is
## complete (GameState.complete_level()). game.gd does the rest: the knight
## celebrates and the "Level complete" screen opens.

var _reached := false

@onready var confetti: CPUParticles2D = $Confetti
@onready var win_sound: AudioStreamPlayer = $WinSound


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	# Falling dead over the flag doesn't count.
	if _reached or player == null or player.player_state == Player.PlayerState.DEATH:
		return
	_reached = true
	Debug.event("goal", "%s reached by %s" % [name, body.name])
	confetti.restart()
	win_sound.play()
	GameState.complete_level()
