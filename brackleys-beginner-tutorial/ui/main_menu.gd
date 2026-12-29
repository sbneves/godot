extends Control
## First screen: the level selection. There is one button per level in
## GameState.LEVELS and one per test level in GameState.SANDBOXES, so a new
## level shows up here by itself.

const BUTTON_SIZE := Vector2(220, 56)
const BUTTON_FONT := preload("res://assets/fonts/PixelOperator8.ttf")
const BUTTON_FONT_SIZE := 24

@onready var level_buttons: Container = %LevelButtons
@onready var sandbox_buttons: Container = %SandboxButtons
@onready var run_buttons: Container = %RunButtons
@onready var quit_button: Button = %QuitButton
@onready var hint_label: Label = %Hint


func _ready() -> void:
	# Coming back from the pause menu must never leave the tree paused.
	get_tree().paused = false
	for path in GameState.LEVELS:
		_add_button(level_buttons, GameState.LEVELS[path], path)
	for path in GameState.SANDBOXES:
		_add_button(sandbox_buttons, GameState.SANDBOXES[path], path)
	_add_run_buttons()
	quit_button.visible = GameState.can_quit()
	if DisplayServer.is_touchscreen_available():
		hint_label.text = "Use the stick to move and the buttons to jump and pause"
	level_buttons.get_child(0).grab_focus()


## The roguelite prototype (autoload Run): a new run, and the one left halfway.
func _add_run_buttons() -> void:
	var fresh := _make_button("NewRun", "New Run")
	fresh.pressed.connect(Run.start)
	run_buttons.add_child(fresh)
	if Run.can_resume():
		var going_on := _make_button("ContinueRun", "Continue: room %d" % Run.saved.number)
		going_on.custom_minimum_size.x = 340.0
		going_on.pressed.connect(Run.resume)
		run_buttons.add_child(going_on)


func _add_button(container: Container, title: String, path: String) -> void:
	var button := _make_button(path.get_file().get_basename(), title)
	button.pressed.connect(_on_level_button_pressed.bind(path))
	container.add_child(button)


func _make_button(id: String, title: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = title
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_override("font", BUTTON_FONT)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	return button


func _on_level_button_pressed(path: String) -> void:
	Debug.event("menu", "picked %s" % path.get_file().get_basename())
	GameState.start_level(path)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
