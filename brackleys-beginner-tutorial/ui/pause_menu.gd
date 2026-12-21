extends CanvasLayer
## Overlay that pauses the game. Runs with process_mode = ALWAYS so it keeps
## receiving input while the rest of the tree is paused.

@onready var resume_button: Button = %ResumeButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	quit_button.visible = GameState.can_quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	if value != get_tree().paused:
		Debug.event("pause", "paused" if value else "resumed")
	get_tree().paused = value
	visible = value
	if value:
		resume_button.grab_focus()


func _on_resume_button_pressed() -> void:
	set_paused(false)


func _on_restart_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "restart level")
	get_tree().reload_current_scene()


func _on_main_menu_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "back to main menu")
	GameState.go_to_main_menu()


func _on_quit_button_pressed() -> void:
	get_tree().quit()
