extends Area2D
## A coin: touching it adds `value` to the score (GameState) and plays the
## pickup animation, which also frees the coin.

@export var value := 1

@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	add_to_group("coins")  # game.gd counts the coins of the level


func _on_body_entered(body: Node2D) -> void:
	Debug.event("coin", "%s picked up by %s" % [name, body.name])
	GameState.add_coins(value)
	animation_player.play("pickup")
