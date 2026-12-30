class_name RoomGate
extends StaticBody2D
## Iron bars that fall from above and close an end of the block that locks him in, and go up again when its enemies
## are dead. Higher than the screen, so there is no way over them. The origin is on the floor.

const PICTURE := preload("res://assets/scenery/training/gate.png")
const SOUND := preload("res://assets/sounds/power_up.wav")
const PIECES := 5
const SOLID_HEIGHT := 900.0
const CLOSE_TIME := 0.22
const OPEN_TIME := 0.6

var is_closed := false
var _bars := Node2D.new()
var _shape := CollisionShape2D.new()


func _ready() -> void:
	var size := PICTURE.get_size()
	for i in PIECES:
		var piece := Sprite2D.new()
		piece.texture = PICTURE
		piece.position.y = -size.y * (i + 0.5)
		_bars.add_child(piece)
	_bars.position.y = -size.y * PIECES
	_bars.hide()
	add_child(_bars)
	var box := RectangleShape2D.new()
	box.size = Vector2(size.x, SOLID_HEIGHT)
	_shape.shape = box
	_shape.position.y = -SOLID_HEIGHT / 2.0
	_shape.disabled = true
	add_child(_shape)


func close() -> void:
	is_closed = true
	_shape.set_deferred("disabled", false)
	_bars.show()
	create_tween().tween_property(_bars, "position:y", 0.0, CLOSE_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	Impact.shake(2.0)


func open() -> void:
	if not is_closed:
		return
	is_closed = false
	_shape.set_deferred("disabled", true)
	var sound := AudioStreamPlayer2D.new()
	sound.stream = SOUND
	sound.bus = &"SFX"
	sound.volume_db = -6.0
	add_child(sound)
	sound.play()
	var tween := create_tween()
	tween.tween_property(_bars, "position:y", -PICTURE.get_size().y * PIECES, OPEN_TIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(_bars.hide)
