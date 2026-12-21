extends Node

var score = 0
@onready var score_label: Label = $ScoreLabel
@onready var jump_hint: Label = $"../Labels/Label"

func _ready() -> void:
	# After a death the music stopped: start it again with the level.
	Music.play_level()
	if DisplayServer.is_touchscreen_available():
		jump_hint.text = "Tap the jump button"

func add_point():
	score += 1
	Debug.event("score", "%d -> %d" % [score - 1, score])
	score_label.text = "You collected " + str(score) + " coins."
