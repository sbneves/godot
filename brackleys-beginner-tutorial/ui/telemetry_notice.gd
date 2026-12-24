extends CanvasLayer
## Asks once, over the main menu, if the player agrees to send play data (Telemetry).
## Only exists in builds that can send it.

@onready var yes_button: Button = %YesButton


func _ready() -> void:
	yes_button.grab_focus()


func _on_yes_button_pressed() -> void:
	_answer(true)


func _on_no_button_pressed() -> void:
	_answer(false)


func _answer(value: bool) -> void:
	Telemetry.set_allowed(value)
	Debug.event("menu", "play data %s" % ("allowed" if value else "refused"))
	queue_free()
