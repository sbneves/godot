extends SceneTree
## Headless gameplay tests, driven by the Debug event log.
## Run from the repository root:
##   godot --headless --fixed-fps 60 --path brackleys-beginner-tutorial -s res://tests/run_tests.gd
## Prints PASS/FAIL per scenario and exits with code 1 if any failed.
## Add `-- --verbose-events` to also print every Debug event.
## Events are matched by frame order; with --fixed-fps the run is fast and
## deterministic (the "t=" wall-clock time in the lines is then meaningless).
## (tests/ is left out of the Web export by export_presets.cfg.)

const GAME := "res://scenes/game.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"
## Most waits are short; the death timer needs ~2 s (120 frames).
const DEFAULT_TIMEOUT := 180

var debug: Node
var events: Array = []  # [category, message]
var cursor := 0  # events before this index were already matched
var failures: Array[String] = []
var current := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	debug = root.get_node("Debug")
	debug.enabled = true
	debug.echo = "--verbose-events" in OS.get_cmdline_user_args()
	debug.logged.connect(_on_logged)
	# Never read or overwrite the player's real settings file.
	var settings := root.get_node("Settings")
	settings.persist = false
	settings.load_settings()

	await _scenario("menu start button opens the level", _test_menu_start)
	await _scenario("jump leaves the floor and lands", _test_jump)
	await _scenario("touching a coin adds a point", _test_coin)
	await _scenario("slime hit costs 1 hp and wears off", _test_slime)
	await _scenario("two slime hits kill the knight", _test_two_hits)
	await _scenario("hit mid-jump falls instead of floating", _test_hit_mid_jump)
	await _scenario("killzone kills and reloads the level", _test_killzone)
	await _scenario("pause action pauses and resumes", _test_pause)
	await _scenario("options sliders change bus volumes", _test_volume)
	await _scenario("touch controls can be moved and resized", _test_touch_edit)

	print("\n%d failure(s)" % failures.size())
	for f in failures:
		print("  - " + f)
	quit(1 if failures else 0)


# --- scenarios ---------------------------------------------------------------

func _test_menu_start() -> void:
	await _load(MAIN_MENU)
	current_scene.get_node("%StartButton").pressed.emit()
	_check(await _wait_event("menu", "start pressed"), "start event")
	_check(await _wait_event("scene", "game.tscn"), "game scene loaded")


func _test_jump() -> void:
	await _load(GAME)
	var player := _player()
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	await _tap_action("jump")
	_check(await _wait_event("player", "jump at"), "jump event")
	_check(await _wait_event("player", "left floor"), "left the floor")
	_check(await _wait_event("player", "anim idle -> jump"), "jump animation")
	_check(await _wait_event("player", "landed"), "landed again")


func _test_coin() -> void:
	await _load(GAME)
	var coin: Node2D = current_scene.get_node("Coins/Coin")
	_player().global_position = coin.global_position
	_check(await _wait_event("coin", "Coin picked up by Player"), "coin event")
	_check(await _wait_event("score", "0 -> 1"), "score event")
	_check(current_scene.get_node("GameManager").score == 1, "GameManager.score == 1")


func _test_slime() -> void:
	await _load(GAME)
	_touch_slime()
	_check(await _wait_event("player", "took 1 damage from Slime hp 2 -> 1"), "damage event")
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "back to NORMAL")
	_check(_player().health == 1, "health == 1")


func _test_two_hits() -> void:
	await _load(GAME)
	var player := _player()
	_touch_slime()
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "first hit wears off")
	# Leave the slime and touch it again so body_entered fires a second time.
	player.global_position += Vector2(0, -60)
	await _frames(10)
	_touch_slime()
	_check(await _wait_event("player", "hp 1 -> 0"), "second damage event")
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")


func _test_hit_mid_jump() -> void:
	await _load(GAME)
	var player := _player()
	# Running right and jumping at the moment of the hit.
	Input.action_press("move_right")
	_touch_slime()
	player.velocity.y = player.JUMP_VELOCITY
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	Input.action_release("move_right")
	var x := player.global_position.x
	await _frames(30)
	_check(player.player_state == player.PlayerState.DAMAGE, "still in DAMAGE after 30 frames")
	_check(player.velocity.y > 0 or player.is_on_floor(), "gravity pulls him down (vy=%.0f)" % player.velocity.y)
	_check(absf(player.global_position.x - x) < 2.0, "no sideways slide (dx=%.1f)" % (player.global_position.x - x))


func _test_killzone() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("killzone", "Player fell in"), "killzone event")
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")
	_check(player.health == 0, "health stops at 0 (got %d)" % player.health)
	var vy := player.velocity.y
	await _frames(10)
	_check(player.velocity.y > vy, "dead knight keeps falling faster (vy %.0f -> %.0f)" % [vy, player.velocity.y])
	_check(await _wait_event("player", "reloading level"), "death timer")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	_check(_player().health == _player().MAX_HEALTH, "full health after reload")


func _test_pause() -> void:
	await _load(GAME)
	await _tap_action("pause")
	_check(await _wait_event("pause", "paused"), "paused event")
	_check(paused, "tree is paused")
	await _tap_action("pause")
	_check(await _wait_event("pause", "resumed"), "resumed event")
	_check(not paused, "tree is running")


func _test_volume() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var music := AudioServer.get_bus_index("Music")
	var base_db := AudioServer.get_bus_volume_db(music)
	await _tap_action("pause")
	var menu := current_scene.get_node("PauseMenu")
	menu.get_node("CenterContainer/VBoxContainer/OptionsButton").pressed.emit()
	_check(await _wait_event("pause", "options opened"), "options opened")
	menu.get_node("%MusicSlider").value = 0.5
	_check(await _wait_event("settings", "Music volume 0.50"), "music volume event")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(music), base_db + linear_to_db(0.5)),
		"music bus 6 dB quieter")
	menu.get_node("%SfxSlider").value = 0.0
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "sfx muted at 0")
	await _tap_action("pause")  # Esc in the options goes back, not out.
	_check(paused, "still paused after leaving options")
	_check(await _wait_event("settings", "saved music 0.50 sfx 0.00"), "saved on back")
	settings.load_settings()
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "defaults restored")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(music), base_db), "music back to default")


func _test_touch_edit() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var touch := current_scene.get_node("TouchControls")
	var jump: TouchScreenButton = touch.get_node("Jump")
	var start := jump.position
	paused = true
	touch.start_editing()
	_check(await _wait_event("touch", "edit layout started"), "edit started")
	_check(touch.visible, "controls visible while editing")
	var grab := start + Vector2(20, 20)
	_screen_touch(grab, true)
	_screen_drag(grab + Vector2(-100, -50))
	_screen_touch(grab + Vector2(-100, -50), false)
	_check(await _wait_event("touch", "Jump moved to"), "moved event")
	_check(jump.position.is_equal_approx(start + Vector2(-100, -50)), "jump followed the finger")
	_check(settings.touch_offset("Jump").is_equal_approx(Vector2(-100, -50)), "offset stored")
	touch.get_node("EditBar/VBox/Buttons/Bigger").pressed.emit()
	_check(is_equal_approx(settings.touch_scale("Jump"), 1.1), "jump 10% bigger")
	_check(is_equal_approx(jump.scale.x, 1.1), "jump node scaled")
	touch.get_node("EditBar/VBox/Buttons/Done").pressed.emit()
	_check(await _wait_event("settings", "saved"), "saved on done")
	_check(await _wait_event("touch", "edit layout finished"), "edit finished")
	# A reload keeps the custom spot.
	await _load(GAME)
	jump = current_scene.get_node("TouchControls/Jump")
	_check(is_equal_approx(jump.scale.x, 1.1), "scale kept after reload")
	settings.reset_touch_layout()
	_check(jump.position.is_equal_approx(start) and jump.scale.x == 1.0, "reset restores default")


# --- helpers -----------------------------------------------------------------

func _scenario(title: String, body: Callable) -> void:
	current = title
	var before := failures.size()
	await body.call()
	print("%s  %s" % ["PASS" if failures.size() == before else "FAIL", title])


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append("%s: %s" % [current, what])


func _on_logged(category: String, message: String) -> void:
	events.append([category, message])


func _load(path: String) -> void:
	paused = false
	change_scene_to_file(path)
	await _wait_event("scene", path.get_file())
	await _frames(2)


## Waits for an event whose category matches and whose message contains `text`,
## looking only at events after the last match, so order is checked too.
func _wait_event(category: String, text: String, timeout := DEFAULT_TIMEOUT) -> bool:
	for i in timeout + 1:
		while cursor < events.size():
			var e = events[cursor]
			cursor += 1
			if e[0] == category and text in e[1]:
				return true
		await physics_frame
	return false


func _wait_until(condition: Callable, timeout := DEFAULT_TIMEOUT) -> bool:
	for i in timeout:
		if condition.call():
			return true
		await physics_frame
	return false


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Presses and releases an action as a real input event, so both polling
## (Input.is_action_just_pressed) and _unhandled_input handlers see it.
func _tap_action(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _frames(2)


func _player() -> CharacterBody2D:
	return current_scene.get_node("Player")


func _touch_slime() -> void:
	var slime: Node2D = current_scene.get_node("Enemies/Slime")
	_player().global_position = slime.global_position + Vector2(0, -2)


## Touch events take window coordinates; the headless window is tiny and
## stretched, so convert from the viewport coordinates the tests use.
func _to_window(pos: Vector2) -> Vector2:
	return root.get_final_transform() * pos


func _screen_touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = _to_window(pos)
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _screen_drag(pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = _to_window(pos)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
