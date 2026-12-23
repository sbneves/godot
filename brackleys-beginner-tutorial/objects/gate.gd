extends StaticBody2D
## A gate that closes the way until every enemy in `enemies` is dead, however
## they died; then it slides up. Its origin is on the floor. Put something solid
## above it (at least as tall as the gate) and place the node before the ground's
## TileMapLayer, so it disappears behind that.

const OPEN_TIME := 0.6
const HEIGHT := 48.0

## The enemies that hold it closed.
@export var enemies: Array[NodePath] = []
## The enemies can only be hit by aiming, which only the touch controls do:
## without a touchscreen it starts open.
@export var needs_aim := false

var is_open := false
var _left := 0

@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var sound: AudioStreamPlayer2D = $OpenSound


func _ready() -> void:
	if GameState.was_done(get_path()):
		_start_open()
		return
	# Those killed before a checkpoint are gone.
	for path in enemies.filter(func(e): return not GameState.was_done(get_node(e).get_path())):
		var enemy := get_node(path) as Enemy
		enemy.died.connect(_on_enemy_died)
		_left += 1
	if needs_aim and not DisplayServer.is_touchscreen_available():
		open()


func open() -> void:
	if is_open:
		return
	is_open = true
	GameState.mark_done(get_path())
	Debug.event("gate", "%s open" % name)
	collision.set_deferred("disabled", true)
	sound.play()
	create_tween().tween_property(self, "position:y", position.y - HEIGHT, OPEN_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


## Opened before the checkpoint: already up, in silence.
func _start_open() -> void:
	is_open = true
	collision.disabled = true
	position.y -= HEIGHT


func _on_enemy_died(_enemy: Enemy) -> void:
	_left -= 1
	Debug.event("gate", "%s waits for %d" % [name, _left])
	if _left <= 0:
		open()
