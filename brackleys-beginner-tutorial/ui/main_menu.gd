extends Control

@onready var start_button: Button = %StartButton
@onready var quit_button: Button = %QuitButton
@onready var hint_label: Label = %Hint


func _ready() -> void:
	# Coming back from the pause menu must never leave the tree paused.
	get_tree().paused = false
	quit_button.visible = GameState.can_quit()
	if DisplayServer.is_touchscreen_available():
		hint_label.text = "Use the stick to move and the buttons to jump and pause"
	start_button.grab_focus()


func _on_start_button_pressed() -> void:
	Debug.event("menu", "start pressed")
	GameState.start_game()


func _on_quit_button_pressed() -> void:
	get_tree().quit()
