extends Label
## Shows the coins collected so far. `template` has one %d for the number.

@export var template := "You collected %d aether."


func _ready() -> void:
	GameState.score_changed.connect(_on_score_changed)
	_on_score_changed(GameState.score)


func _on_score_changed(score: int) -> void:
	text = template % score
