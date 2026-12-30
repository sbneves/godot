extends CanvasLayer
## Under the health bar: in a run, the coins and the number of the room; without a touch screen, the charges of the
## fire when they are used (on touch they are on its button). In a run it also announces things, big, for a moment.

const FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const BOLD := preload("res://assets/fonts/PixelOperator8-Bold.ttf")
const TouchControls := preload("res://ui/touch_controls.gd")
const BELOW_HEALTH := 44.0
const COIN := 48.0
const FIRE := Color(1.0, 0.7, 0.35)
const ANNOUNCE_TIME := 1.6

var _bar: Control
var _message: Label
var _tween: Tween
var _shown := ""


func _ready() -> void:
	add_to_group("run_hud")
	_bar = Control.new()
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_message = Label.new()
	_message.add_theme_font_override("font", BOLD)
	_message.add_theme_font_size_override("font_size", 32)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 10)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_message.modulate.a = 0.0
	add_child(_message)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if Run.active:
		announce("%d/%d  %s" % [Run.state.number, Run.ROOMS, Run.room().name])


func _layout() -> void:
	var insets := TouchControls.safe_area_insets(get_viewport().get_visible_rect().size)
	_bar.position = insets.position + Vector2(TouchControls.MIN_MARGIN, TouchControls.MIN_MARGIN + BELOW_HEALTH)
	_message.offset_top = 110.0


func announce(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_message, "modulate:a", 0.0, 0.5).set_delay(ANNOUNCE_TIME)


func _process(_delta: float) -> void:
	var caster := _caster()
	var now := "%s %d %s" % [Run.active, GameState.score, [caster.charges, caster.charge_progress(), caster.max_charges()] if caster else ""]
	if now != _shown:
		_shown = now
		_bar.queue_redraw()


## The one that uses charges, where they show here.
func _caster() -> Node:
	if DisplayServer.is_touchscreen_available():
		return null
	for caster in get_tree().get_nodes_in_group("spell_caster"):
		if caster.uses_charges():
			return caster
	return null


func _draw_bar() -> void:
	var y := 0.0
	if Run.active:
		_bar.draw_texture_rect_region(preload("res://assets/sprites/coin.png"), Rect2(0, 0, COIN, COIN), Rect2(0, 0, 16, 16))
		var text := "%d     Sala %d/%d" % [GameState.score, Run.state.number, Run.ROOMS]
		_bar.draw_string_outline(FONT, Vector2(COIN + 8.0, 33.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color.BLACK)
		_bar.draw_string(FONT, Vector2(COIN + 8.0, 33.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		y = COIN + 16.0
	var caster := _caster()
	if caster:
		for i: int in caster.max_charges():
			var at := Vector2(16.0 + 32.0 * i, y + 12.0)
			var full := clampf(caster.charges + caster.charge_progress() - i, 0.0, 1.0)
			_bar.draw_circle(at, 12.0, Color(0, 0, 0, 0.6))
			_bar.draw_circle(at, 9.0 * sqrt(full), FIRE if full == 1.0 else Color(FIRE, 0.5))
			_bar.draw_arc(at, 11.0, 0.0, TAU, 24, FIRE, 2.0)
