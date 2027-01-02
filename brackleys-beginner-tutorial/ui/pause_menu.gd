extends CanvasLayer
## Overlay that pauses the game. Runs with process_mode = ALWAYS so it keeps
## receiving input while the rest of the tree is paused.

## Set by the Developer menu's Play button: the next pause goes straight back
## there. Static, so it survives the scene reload after a death.
static var _reopen_developer := false

const DIM := 0.6
const DIM_DEVELOPER := 0.88

@onready var dim: ColorRect = $Dim
@onready var resume_button: Button = %ResumeButton
## Only in the combat sandbox: which enemies come, and whether they take health from him.
@onready var sandbox_row: Control = %SandboxRow
@onready var infinite_health_button: Button = %InfiniteHealthButton
@onready var enemies_button: Button = %EnemiesButton
## In every level: fire and wind in the other hand, a test.
@onready var swap_button: Button = %SwapButton
@onready var quit_button: Button = %QuitButton
@onready var upgrades_label: Label = %UpgradesLabel
@onready var main_box: Control = $CenterContainer/VBoxContainer
@onready var options_box: Control = %OptionsBox
@onready var developer_menu: Control = %DeveloperMenu
@onready var music_label: Label = %MusicLabel
@onready var music_slider: Range = %MusicSlider
@onready var sfx_slider: Range = %SfxSlider
@onready var auto_aim_button: Button = %AutoAimButton
@onready var adjust_button: Button = %AdjustButton
@onready var floating_stick_button: Button = %FloatingStickButton
@onready var back_button: Button = %BackButton
@onready var sfx_preview: AudioStreamPlayer = %SfxPreview


func _ready() -> void:
	hide()
	infinite_health_button.toggled.connect(_on_infinite_health_toggled)
	swap_button.toggled.connect(_on_swap_toggled)
	auto_aim_button.toggled.connect(Settings.set_fire_auto_aim)
	Settings.fire_auto_aim_changed.connect(_show_auto_aim_state)
	_show_auto_aim_state()
	quit_button.visible = GameState.can_quit()
	if Run.active:
		# A run has no way back to try a room again.
		%RestartButton.hide()
	Run.upgrades_changed.connect(_show_upgrades)
	Settings.tuning_changed.connect(_show_upgrades)
	Settings.tuning_changed.connect(_show_swap_state)
	_show_upgrades()
	# Moving the on-screen buttons only makes sense where they show.
	adjust_button.visible = DisplayServer.is_touchscreen_available()
	floating_stick_button.visible = adjust_button.visible
	floating_stick_button.toggled.connect(Settings.set_floating_stick)
	Settings.floating_stick_changed.connect(_show_floating_stick_state)
	_show_floating_stick_state()


## The upgrades of the run, and the ones left on in the Developer menu.
func _show_upgrades() -> void:
	var lines: Array[String] = []
	if Run.active and Run.state.upgrades:
		lines.append(Upgrades.names(Run.state.upgrades))
	if Run.tested():
		lines.append("Developer: " + Upgrades.names(Run.tested()))
	upgrades_label.visible = not lines.is_empty()
	upgrades_label.text = "\n".join(lines)


func _show_floating_stick_state() -> void:
	floating_stick_button.set_pressed_no_signal(Settings.floating_stick)
	floating_stick_button.text = "Floating Stick: On" if Settings.floating_stick else "Floating Stick: Off"


func _show_auto_aim_state() -> void:
	auto_aim_button.set_pressed_no_signal(Settings.fire_auto_aim)
	auto_aim_button.text = "Fire Auto-Aim: On" if Settings.fire_auto_aim else "Fire Auto-Aim: Off"


func _touch_controls() -> Node:
	return get_tree().get_first_node_in_group("touch_controls")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var touch := _touch_controls()
		if touch and touch.editing:
			touch.finish_editing()
		elif visible and not main_box.visible:
			_reopen_developer = false
			_show_page(main_box)
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	if value != get_tree().paused:
		Debug.event("pause", "paused" if value else "resumed")
	get_tree().paused = value
	visible = value
	_show_enemies_choice()
	_show_swap_state()
	if value:
		_show_page(developer_menu if _reopen_developer else main_box)
	else:
		_save_if_edited()


func _on_resume_button_pressed() -> void:
	set_paused(false)


func _enemy_spawner() -> EnemySpawner:
	return get_tree().get_first_node_in_group("enemy_spawner")


func _show_enemies_choice() -> void:
	var spawner := _enemy_spawner()
	sandbox_row.visible = spawner != null
	if spawner:
		infinite_health_button.set_pressed_no_signal(EnemySpawner.infinite_health)
		infinite_health_button.text = "Infinite Health: %s" % ("On" if EnemySpawner.infinite_health else "Off")
		enemies_button.text = "Enemies: %s" % spawner.choice_name()


func _on_enemies_button_pressed() -> void:
	_enemy_spawner().next_choice()
	_show_enemies_choice()


func _on_infinite_health_toggled(on: bool) -> void:
	_enemy_spawner().set_infinite_health(on)
	_show_enemies_choice()


func _on_swap_toggled(on: bool) -> void:
	if on:
		Settings.set_tuning(Settings.SWAP_KEY, 1.0)
	else:
		Settings.clear_tuning(Settings.SWAP_KEY)
	Settings.save()


func _show_swap_state() -> void:
	swap_button.set_pressed_no_signal(Settings.hands_swapped())
	swap_button.text = "Swap Hands: %s" % ("On" if Settings.hands_swapped() else "Off")


func _on_restart_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "restart level")
	GameState.forget_checkpoint()  # "Restart" is the whole level.
	get_tree().reload_current_scene()


func _on_main_menu_button_pressed() -> void:
	set_paused(false)
	Debug.event("pause", "back to main menu")
	GameState.go_to_main_menu()


func _on_quit_button_pressed() -> void:
	get_tree().quit()


## Shows one of the boxes (main, options or developer) and hides the others.
func _show_page(page: Control) -> void:
	_save_if_edited()
	for box: Control in [main_box, options_box, developer_menu]:
		box.visible = box == page
	# The long list of numbers needs a darker background to be readable.
	dim.color.a = DIM_DEVELOPER if page == developer_menu else DIM
	if page == options_box:
		Debug.event("pause", "options opened")
		music_label.visible = Music.has_music()
		music_slider.visible = Music.has_music()
		music_slider.set_value_no_signal(Settings.music_volume)
		sfx_slider.set_value_no_signal(Settings.sfx_volume)
		back_button.grab_focus()
	elif page == developer_menu:
		Debug.event("pause", "developer opened")
		developer_menu.refresh()
		developer_menu.play_button.grab_focus()
	else:
		resume_button.grab_focus()


## Leaving a page that changes settings keeps them.
func _save_if_edited() -> void:
	if options_box.visible or developer_menu.visible:
		Settings.save()


func _on_options_button_pressed() -> void:
	_show_page(options_box)


func _on_back_button_pressed() -> void:
	_show_page(main_box)


func _on_developer_button_pressed() -> void:
	_show_page(developer_menu)


func _on_developer_back_pressed() -> void:
	_reopen_developer = false
	_show_page(main_box)


## Straight back to the game to feel the change.
func _on_developer_play_pressed() -> void:
	_reopen_developer = true
	set_paused(false)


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
