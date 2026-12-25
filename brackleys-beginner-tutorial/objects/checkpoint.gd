extends Area2D
## A checkpoint: the first time the knight touches it, its flag goes up and from
## then on he comes back here after dying, with the coins, dead enemies and open
## gates he had when he touched it (GameState keeps them). Its origin is on the
## floor; keep it out of the reach of enemies.

const TEXT_RISE := 10.0
const TEXT_TIME := 1.2

var is_active := false

@onready var flag: AnimatedSprite2D = $Flag
@onready var sparks: CPUParticles2D = $Sparks
@onready var sound: AudioStreamPlayer = $Sound
@onready var text: Label = $Text


func _ready() -> void:
	text.hide()
	if GameState.was_done(get_path()):
		is_active = true
		flag.play("up")


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	# Falling dead over it doesn't count.
	if is_active or player == null or player.player_state == Player.PlayerState.DEATH:
		return
	is_active = true
	Debug.event("checkpoint", "%s reached by %s" % [name, body.name])
	GameState.reach_checkpoint(self)
	Telemetry.checkpoint(name)
	flag.play("up")
	sparks.restart()
	sound.play()
	_show_text()


func _show_text() -> void:
	text.show()
	var tween := create_tween()
	tween.tween_property(text, "position:y", text.position.y - TEXT_RISE, TEXT_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(text, "modulate:a", 0.0, 0.4).set_delay(TEXT_TIME - 0.4)
	tween.tween_callback(text.hide)
