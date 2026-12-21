extends CanvasLayer
## Overlay that pauses the game. Runs with process_mode = ALWAYS so it keeps
## receiving input while the rest of the tree is paused.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"

@onready var resume_button: Button = %ResumeButton
@onready var quit_button: Button = %QuitButton
@onready var main_box: Control = $CenterContainer/VBoxContainer
@onready var options_box: Control = %OptionsBox
@onready var music_slider: Range = %MusicSlider
@onready var sfx_slider: Range = %SfxSlider
@onready var adjust_button: Button = %AdjustButton
@onready var back_button: Button = %BackButton
@onready var sfx_preview: AudioStreamPlayer = %SfxPreview


func _ready() -> void:
	hide()
	# Browsers can't close the tab, and Apple rejects iOS apps with a Quit
	# button (users leave with the home gesture instead).
	if OS.has_feature("web") or OS.has_feature("mobile"):
		quit_button.hide()
	# Moving the on-screen buttons only makes sense where they show.
	adjust_button.visible = DisplayServer.is_touchscreen_available()


func _touch_controls() -> Node:
	return get_tree().get_first_node_in_group("touch_controls")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var touch := _touch_controls()
		if touch and touch.editing:
			touch.finish_editing()
		elif options_box.visible:
			_show_options(false)
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	if value != get_tree().paused:
		Debug.event("pause", "paused" if value else "resumed")
	get_tree().paused = value
	visible = value
	if value:
		_show_options(false)
	elif options_box.visible:
		Settings.save()


func _on_resume_button_pressed() -> void:
	set_paused(false)


func _on_restart_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "restart level")
	get_tree().reload_current_scene()


func _on_main_menu_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "back to main menu")
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_quit_button_pressed() -> void:
	get_tree().quit()


func _show_options(value: bool) -> void:
	if not value and options_box.visible:
		Settings.save()
	options_box.visible = value
	main_box.visible = not value
	if value:
		Debug.event("pause", "options opened")
		music_slider.set_value_no_signal(Settings.music_volume)
		sfx_slider.set_value_no_signal(Settings.sfx_volume)
		back_button.grab_focus()
	else:
		resume_button.grab_focus()


func _on_options_button_pressed() -> void:
	_show_options(true)


func _on_back_button_pressed() -> void:
	_show_options(false)


func _on_music_slider_value_changed(value: float) -> void:
	Settings.set_music_volume(value)


func _on_sfx_slider_value_changed(value: float) -> void:
	Settings.set_sfx_volume(value)


func _on_sfx_slider_drag_ended(_value_changed: bool) -> void:
	sfx_preview.play()


## Hides the menu (the game stays paused) while the player drags the touch
## controls around, then comes back to the options.
func _on_adjust_button_pressed() -> void:
	var touch := _touch_controls()
	if not touch:
		return
	visible = false
	touch.start_editing()
	await touch.editing_finished
	visible = true
	back_button.grab_focus()
