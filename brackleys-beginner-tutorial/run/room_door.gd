class_name RoomDoor
extends Node2D
## One of the doors at the end of a room. It says what is behind it: the kind of room (its colour and the first
## line) and the prize (the icon and the second line). Standing still in front of it for a moment goes in: there
## is no button for it on the touch screen, and running past must not choose. Provisional drawing.

const FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const HOLD_TIME := 0.7
const REACH := Vector2(14.0, 6.0)
const STILL := 12.0  # px/s
const HALF_WIDTH := 11.0
const HEIGHT := 32.0

var leads_to := {}
var is_locked := true
var _held := 0.0
var _left := false
var _was_away := false
var _label: Label
var _color: Color


func _ready() -> void:
	var kind: Rooms.Kind = Rooms.ALL[leads_to.id].kind
	_color = Rooms.KIND_COLORS[kind]
	_label = Label.new()
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# Sharp at the zoom of the camera.
	_label.scale = Vector2.ONE * 0.25
	_label.size = Vector2(184.0, 48.0)
	_label.position = Vector2(-23.0, -HEIGHT - 14.0)
	_label.modulate = _color.lightened(0.4)
	_label.text = "Final" if leads_to.id == Rooms.FINAL else "%s\n%s" % [Rooms.KIND_NAMES[kind], Run.PRIZES[leads_to.prize]]
	add_child(_label)
	modulate.a = 0.45


func unlock() -> void:
	is_locked = false
	modulate.a = 1.0
	Debug.event("run", "door to %s opens" % leads_to.id)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if is_locked or _left:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	var offset := (player.global_position - global_position).abs() if player else Vector2.INF
	var is_near := offset.x <= REACH.x and offset.y <= REACH.y
	_was_away = _was_away or not is_near
	var before := _held
	if is_near and _was_away and player.can_act() and player.is_on_floor() and absf(player.velocity.x) < STILL:
		_held += delta
	else:
		_held = maxf(_held - 3.0 * delta, 0.0)
	if _held != before:
		queue_redraw()
	if _held >= HOLD_TIME:
		_left = true
		Debug.event("run", "through the door to %s" % leads_to.id)
		# Nothing can hurt him on the way out.
		player.win()
		Run.enter(leads_to, player.health)


func _draw() -> void:
	var frame := Rect2(-HALF_WIDTH, -HEIGHT, 2.0 * HALF_WIDTH, HEIGHT)
	draw_rect(frame, _color.darkened(0.45))
	draw_rect(frame.grow_individual(-1.0, -1.0, -1.0, 0.0), _color.darkened(0.15))
	draw_rect(frame.grow_individual(-3.0, -3.0, -3.0, 0.0), Color(0.03, 0.03, 0.05))
	var filled := HEIGHT * minf(_held / HOLD_TIME, 1.0)
	draw_rect(Rect2(-HALF_WIDTH + 3.0, -filled, 2.0 * HALF_WIDTH - 6.0, filled), Color(_color, 0.55))
	RoomPrize.draw_icon(self, leads_to.prize, Vector2(0.0, -HEIGHT / 2.0 - 1.0))
