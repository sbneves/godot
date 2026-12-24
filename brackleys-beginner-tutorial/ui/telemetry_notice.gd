extends CanvasLayer
## Tells the player once, over the main menu, that the game collects play data (Telemetry),
## which starts with the OK. Who doesn't want it turns it off in Pause > Options.
## Only exists in builds that can send it.

@onready var ok_button: Button = %OkButton


func _ready() -> void:
	ok_button.grab_focus()


func _on_ok_button_pressed() -> void:
	Telemetry.set_allowed(true)
	Debug.event("menu", "play data notice read")
	queue_free()
