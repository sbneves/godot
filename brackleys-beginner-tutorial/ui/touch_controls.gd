extends CanvasLayer
## On-screen controls for touch devices (iPhone/iPad): a fixed analog stick to
## move, a second stick (next to jump) to aim and cast the magic bolt, plus
## jump and pause buttons. Dragging the aim stick only shows the aim line;
## letting go casts (spell_caster.gd). A quick tap on it casts straight ahead. Each one presses the same input action
## the keyboard uses, so player.gd and pause_menu.gd need no changes. The
## controls only show when a touchscreen is present.

const BUTTON_SIZE := 96.0
const SPACING := 24.0
const MIN_MARGIN := 24.0
## Extra room between the stick and the screen edges, so the thumb is not
## pushed against the corner.
const STICK_INSET := Vector2(40.0, 24.0)
## The jump button is 50% bigger than the others (its SVG is imported at 1.5x)
## and mirrors the stick on the right side.
const JUMP_SIZE := BUTTON_SIZE * 1.5
## Transparent margin around the circle inside the button SVGs (4 of 96 px).
const SVG_PADDING := 4.0 / 96.0

@onready var joystick: VirtualJoystick = $Joystick
@onready var aim_stick: VirtualJoystick = $Aim
@onready var jump_button: TouchScreenButton = $Jump
@onready var pause_button: TouchScreenButton = $Pause


func _ready() -> void:
	joystick.visible = DisplayServer.is_touchscreen_available()
	aim_stick.visible = joystick.visible
	aim_stick.tapped.connect(_on_aim_tapped)
	aim_stick.flicked.connect(_on_aim_flicked)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Debug.event("touch", "touchscreen %s" % DisplayServer.is_touchscreen_available())


func _process(_delta: float) -> void:
	# Hide the controls behind the pause menu.
	var should_show := not get_tree().paused
	if should_show != visible:
		Debug.event("touch", "controls %s" % ("shown" if should_show else "hidden"))
	visible = should_show


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var insets := _safe_area_insets(view_size)
	var left := insets.position.x + MIN_MARGIN
	var top := insets.position.y + MIN_MARGIN
	var right := view_size.x - insets.size.x - MIN_MARGIN
	var bottom := view_size.y - insets.size.y - MIN_MARGIN

	# The stick fills a square in the bottom-left corner.
	joystick.position = Vector2(left + STICK_INSET.x, bottom - joystick.size.y - STICK_INSET.y)
	# Same distance from the screen edges to the drawn circle as the stick.
	var stick_padding := (joystick.size.x - joystick.joystick_size) / 2.0
	var jump_inset := STICK_INSET + Vector2.ONE * (stick_padding - JUMP_SIZE * SVG_PADDING)
	jump_button.position = Vector2(right - JUMP_SIZE - jump_inset.x, bottom - JUMP_SIZE - jump_inset.y)
	pause_button.position = Vector2(right - BUTTON_SIZE, top)
	# The aim stick sits just left of the jump button, level with the move stick.
	aim_stick.position = Vector2(
		jump_button.position.x + JUMP_SIZE * SVG_PADDING - SPACING - aim_stick.size.x + stick_padding,
		joystick.position.y)
	Debug.event("touch", "layout view %s stick %s aim %s jump %s pause %s" % [
		view_size, joystick.position, aim_stick.position, jump_button.position, pause_button.position])


## A tap (touch and release without dragging) casts straight ahead, like the
## `attack` key.
func _on_aim_tapped() -> void:
	Debug.event("touch", "aim tapped")
	Input.action_press("attack")
	await get_tree().create_timer(0.05, true, true).timeout
	Input.action_release("attack")


## A flick too fast for any physics frame to see the stick pushed still casts.
func _on_aim_flicked(input_vector: Vector2) -> void:
	Debug.event("touch", "aim flicked (%.2f, %.2f)" % [input_vector.x, input_vector.y])
	var caster := get_tree().get_first_node_in_group("spell_caster")
	if caster:
		caster.cast_flick(input_vector)


## Returns the notch / home-indicator insets in viewport units:
## position = left/top, size = right/bottom.
func _safe_area_insets(view_size: Vector2) -> Rect2:
	var screen_size := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if screen_size.x <= 0 or screen_size.y <= 0 or safe.size == Vector2.ZERO:
		return Rect2()
	# On desktop the safe area is the whole monitor, not the window; ignore it.
	if not OS.has_feature("mobile"):
		return Rect2()
	var scale := view_size / screen_size
	var top_left := safe.position * scale
	var bottom_right := (screen_size - safe.end) * scale
	return Rect2(top_left.max(Vector2.ZERO), bottom_right.max(Vector2.ZERO))
