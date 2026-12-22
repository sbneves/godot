extends CanvasLayer
## "Level complete" screen, opened by game.gd after the knight reaches the
## goal. The tree is paused behind it (which also hides the touch controls).

## The buttons ignore input for a moment, so someone still pressing jump
## (Space also presses the focused button) doesn't skip the screen.
const INPUT_DELAY := 0.5

@onready var coins_label: Label = %CoinsLabel
@onready var next_button: Button = %NextButton
@onready var again_button: Button = %AgainButton
@onready var main_menu_button: Button = %MainMenuButton


func _ready() -> void:
	hide()


func open(coins: int, coins_total: int) -> void:
	coins_label.text = "Coins: %d / %d" % [coins, coins_total]
	next_button.visible = GameState.has_next_level()
	_set_buttons_enabled(false)
	get_tree().paused = true
	show()
	Debug.event("menu", "level complete %d/%d" % [coins, coins_total])
	await get_tree().create_timer(INPUT_DELAY).timeout
	_set_buttons_enabled(true)
	(next_button if next_button.visible else again_button).grab_focus()


## The game is already paused here: don't let the pause menu open on top.
## (This node comes after PauseMenu in game.tscn, so it gets the input first.)
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action("pause"):
		get_viewport().set_input_as_handled()


func _set_buttons_enabled(value: bool) -> void:
	for button: Button in [next_button, again_button, main_menu_button]:
		button.disabled = not value


## Each button leaves this screen only once, even with a double tap.
func _leave() -> void:
	_set_buttons_enabled(false)
	get_tree().paused = false


func _on_next_button_pressed() -> void:
	_leave()
	GameState.next_level()


func _on_again_button_pressed() -> void:
	_leave()
	GameState.restart_level()


func _on_main_menu_button_pressed() -> void:
	_leave()
	GameState.go_to_main_menu()
