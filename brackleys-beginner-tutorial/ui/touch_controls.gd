extends CanvasLayer
## On-screen controls for touch devices (iPhone/iPad): a fixed analog stick to
## move, a second stick (next to jump) to aim and cast the magic bolt, plus
## jump and pause buttons. Dragging the aim stick only shows the aim line;
## letting go casts (spell_caster.gd). A quick tap on it casts straight ahead. Each one presses the same input action
## the keyboard uses, so player.gd and pause_menu.gd need no changes. The
## controls only show when a touchscreen is present.
##
## The player can move and resize every control from the pause menu
## (Options > Adjust Buttons), which calls start_editing(). Every direct child
## that is a VirtualJoystick or TouchScreenButton is adjustable; the result is
## kept in the Settings autoload as an offset from the default spot + a scale.

signal editing_finished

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
const SCALE_STEP := 0.1

@onready var joystick: VirtualJoystick = $Joystick
@onready var aim_stick: VirtualJoystick = $Aim
@onready var jump_button: TouchScreenButton = $Jump
@onready var pause_button: TouchScreenButton = $Pause
@onready var edit_overlay: Control = $EditOverlay
@onready var edit_bar: Control = $EditBar
@onready var edit_label: Label = %EditLabel

var editing := false
## Unscaled sizes of each joystick, so scaling never compounds.
var _stick_base := {}
## Control name -> default position for the current screen size.
var _defaults := {}
var _selected: CanvasItem
var _drag_index := -1
var _drag_grab := Vector2.ZERO


func _ready() -> void:
	add_to_group("touch_controls")
	joystick.visible = DisplayServer.is_touchscreen_available()
	for c in adjustable_controls():
		if c is VirtualJoystick:
			_stick_base[c.name] = [c.size, c.joystick_size, c.tip_size]
	edit_bar.hide()
	edit_overlay.hide()
	edit_overlay.draw.connect(_draw_edit_overlay)
	aim_stick.visible = joystick.visible
	aim_stick.tapped.connect(_on_aim_tapped)
	aim_stick.flicked.connect(_on_aim_flicked)
	get_viewport().size_changed.connect(_layout)
	Settings.touch_layout_changed.connect(_layout)
	_layout()
	Debug.event("touch", "touchscreen %s" % DisplayServer.is_touchscreen_available())


func _process(_delta: float) -> void:
	# Hide the controls behind the pause menu, but show them while editing.
	var should_show := editing or not get_tree().paused
	if should_show != visible:
		Debug.event("touch", "controls %s" % ("shown" if should_show else "hidden"))
	visible = should_show


## The joysticks and buttons the player can move and resize.
func adjustable_controls() -> Array[CanvasItem]:
	var list: Array[CanvasItem] = []
	for c in get_children():
		if c is VirtualJoystick or c is TouchScreenButton:
			list.append(c)
	return list


func _layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	var insets := safe_area_insets(view_size)
	var left := insets.position.x + MIN_MARGIN
	var top := insets.position.y + MIN_MARGIN
	var right := view_size.x - insets.size.x - MIN_MARGIN
	var bottom := view_size.y - insets.size.y - MIN_MARGIN

	for c in adjustable_controls():
		_apply_scale(c, Settings.touch_scale(c.name))

	# Default spots. Each control grows away from its own corner when scaled.
	# The stick fills a square in the bottom-left corner.
	joystick.position = Vector2(left + STICK_INSET.x, bottom - joystick.size.y - STICK_INSET.y)
	# Same distance from the screen edges to the drawn circle as the stick
	# (at the default size).
	var base: Array = _stick_base[joystick.name]
	var stick_padding: float = (base[0].x - base[1]) / 2.0
	var jump_size := control_size(jump_button).x
	var jump_inset := STICK_INSET + Vector2.ONE * (stick_padding - JUMP_SIZE * SVG_PADDING)
	jump_button.position = Vector2(right - jump_size - jump_inset.x, bottom - jump_size - jump_inset.y)
	pause_button.position = Vector2(right - control_size(pause_button).x, top)
	# The aim stick sits just left of the jump button, its bottom level with
	# the move stick's.
	var aim_padding := (aim_stick.size.x - aim_stick.joystick_size) / 2.0
	aim_stick.position = Vector2(
		jump_button.position.x + jump_size * SVG_PADDING - SPACING - aim_stick.size.x + aim_padding,
		bottom - aim_stick.size.y - STICK_INSET.y)

	# Then the player's own offsets, kept on screen.
	for c in adjustable_controls():
		_defaults[c.name] = c.position
		c.position = _clamp_to_view(c, c.position + Settings.touch_offset(c.name))
	edit_overlay.queue_redraw()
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


func control_size(c: CanvasItem) -> Vector2:
	if c is Control:
		return c.size
	var button := c as TouchScreenButton
	if button.texture_normal:
		return button.texture_normal.get_size() * button.scale
	return Vector2.ONE * BUTTON_SIZE * button.scale


func _apply_scale(c: CanvasItem, s: float) -> void:
	if c is VirtualJoystick:
		var base: Array = _stick_base[c.name]
		c.size = base[0] * s
		c.joystick_size = base[1] * s
		c.tip_size = base[2] * s
	elif c is TouchScreenButton:
		c.scale = Vector2.ONE * s


func _clamp_to_view(c: CanvasItem, pos: Vector2) -> Vector2:
	var view_size := get_viewport().get_visible_rect().size
	var max_pos := (view_size - control_size(c)).max(Vector2.ZERO)
	return pos.clamp(Vector2.ZERO, max_pos)


# --- edit mode ---------------------------------------------------------------

func start_editing() -> void:
	editing = true
	# Disabled nodes still draw but stop pressing their actions.
	for c in adjustable_controls():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	_selected = jump_button
	edit_bar.show()
	edit_overlay.show()
	_update_edit_label()
	edit_overlay.queue_redraw()
	Debug.event("touch", "edit layout started")


func finish_editing() -> void:
	if not editing:
		return
	editing = false
	_drag_index = -1
	for c in adjustable_controls():
		c.process_mode = Node.PROCESS_MODE_INHERIT
	edit_bar.hide()
	edit_overlay.hide()
	Settings.save()
	Debug.event("touch", "edit layout finished")
	editing_finished.emit()


func _input(event: InputEvent) -> void:
	if not editing:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if edit_bar.get_global_rect().has_point(event.position):
				return  # Let the bar's buttons get it.
			var hit := _control_at(event.position)
			if hit:
				_selected = hit
				_drag_index = event.index
				_drag_grab = event.position - hit.position
				_update_edit_label()
				edit_overlay.queue_redraw()
				get_viewport().set_input_as_handled()
		elif event.index == _drag_index:
			_drag_index = -1
			_store(_selected)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _drag_index:
		_selected.position = _clamp_to_view(_selected, event.position - _drag_grab)
		edit_overlay.queue_redraw()
		get_viewport().set_input_as_handled()


func _control_at(point: Vector2) -> CanvasItem:
	var list := adjustable_controls()
	list.reverse()  # Topmost first.
	for c in list:
		if c.visible and Rect2(c.position, control_size(c)).has_point(point):
			return c
	return null


func _store(c: CanvasItem) -> void:
	Settings.set_touch(c.name, c.position - _defaults.get(c.name, c.position),
		Settings.touch_scale(c.name))
	Debug.event("touch", "%s moved to %s scale %.1f" % [c.name, c.position, Settings.touch_scale(c.name)])


func _resize_selected(step: float) -> void:
	if not _selected:
		return
	Settings.set_touch(_selected.name, Settings.touch_offset(_selected.name),
		Settings.touch_scale(_selected.name) + step)
	_update_edit_label()
	Debug.event("touch", "%s scale %.1f" % [_selected.name, Settings.touch_scale(_selected.name)])


func _update_edit_label() -> void:
	if _selected:
		edit_label.text = "%s  %d%%" % [_display_name(_selected),
			roundi(Settings.touch_scale(_selected.name) * 100)]


func _display_name(c: CanvasItem) -> String:
	if c == joystick:
		return "Move"
	return c.name


func _draw_edit_overlay() -> void:
	for c in adjustable_controls():
		if not c.visible:
			continue
		var rect := Rect2(c.position, control_size(c)).grow(4)
		if c == _selected:
			edit_overlay.draw_rect(rect, Color(1, 0.85, 0.2, 0.25))
			edit_overlay.draw_rect(rect, Color(1, 0.85, 0.2), false, 4)
		else:
			edit_overlay.draw_rect(rect, Color(1, 1, 1, 0.7), false, 2)


func _on_smaller_pressed() -> void:
	_resize_selected(-SCALE_STEP)


func _on_bigger_pressed() -> void:
	_resize_selected(SCALE_STEP)


func _on_reset_pressed() -> void:
	Settings.reset_touch_layout()
	_update_edit_label()


func _on_done_pressed() -> void:
	finish_editing()


## Returns the notch / home-indicator insets in viewport units:
## position = left/top, size = right/bottom.
static func safe_area_insets(view_size: Vector2) -> Rect2:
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
