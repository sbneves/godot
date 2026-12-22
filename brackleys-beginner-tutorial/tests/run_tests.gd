extends SceneTree
## Headless gameplay tests, driven by the Debug event log.
## Run from the repository root:
##   godot --headless --fixed-fps 60 --path brackleys-beginner-tutorial -s res://tests/run_tests.gd
## Prints PASS/FAIL per scenario and exits with code 1 if any failed.
## Add `-- --verbose-events` to also print every Debug event.
## Events are matched by frame order; with --fixed-fps the run is fast and
## deterministic (the "t=" wall-clock time in the lines is then meaningless).
## (tests/ is left out of the Web export by export_presets.cfg.)

const GAME := "res://game/game.tscn"
const MAIN_MENU := "res://ui/main_menu.tscn"
## Most waits are short; the death timer needs ~2 s (120 frames).
const DEFAULT_TIMEOUT := 180

var debug: Node
var game_state: Node  # autoload names are not in scope in a -s script
var events: Array = []  # [category, message]
var cursor := 0  # events before this index were already matched
var failures: Array[String] = []
var current := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	debug = root.get_node("Debug")
	game_state = root.get_node("GameState")
	debug.enabled = true
	debug.echo = "--verbose-events" in OS.get_cmdline_user_args()
	debug.logged.connect(_on_logged)
	# Never read or overwrite the player's real settings file.
	var settings := root.get_node("Settings")
	settings.persist = false
	settings.load_settings()

	await _scenario("menu start button opens the level", _test_menu_start)
	await _scenario("game scene loads the level and spawns the knight", _test_level_loaded)
	await _scenario("jump leaves the floor and lands", _test_jump)
	await _scenario("holding jump reaches the full height, a tap hops", _test_jump_height)
	await _scenario("the full jump hangs at the top", _test_jump_apex)
	await _scenario("jumping just after leaving a ledge works (coyote time)", _test_coyote)
	await _scenario("jump pressed just before landing jumps on landing", _test_jump_buffer)
	await _scenario("running speeds up, stops and turns smoothly", _test_run)
	await _scenario("a ceiling corner doesn't stop the jump", _test_corner)
	await _scenario("touching a coin adds a point", _test_coin)
	await _scenario("slime hit costs 1 hp and wears off", _test_slime)
	await _scenario("hit knocks the knight up and away from the slime", _test_knockback)
	await _scenario("knight blinks and is invulnerable after a hit", _test_invulnerable)
	await _scenario("staying in the slime hurts again after invulnerability", _test_rehit_inside)
	await _scenario("hit mid-jump falls instead of floating", _test_hit_mid_jump)
	await _scenario("killzone kills and reloads the level", _test_killzone)
	await _scenario("coins from a failed try don't count after the restart", _test_score_reset)
	await _scenario("killzone kills even while invulnerable", _test_killzone_invulnerable)
	await _scenario("death stops the music, the level restarts it", _test_death_music)
	await _scenario("pause action pauses and resumes", _test_pause)
	await _scenario("options sliders change bus volumes", _test_volume)
	await _scenario("touch controls can be moved and resized", _test_touch_edit)
	await _scenario("attack key casts a spell that fizzles", _test_cast)
	await _scenario("releasing the aim stick casts toward the slime and kills it", _test_spell_kills_slime)
	await _scenario("no casting while hurt", _test_no_cast_when_hurt)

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


func _test_level_loaded() -> void:
	await _load(GAME)
	var level := _level()
	_check(level != null and level.scene_file_path == game_state.current_level_path(), "current level loaded")
	var spawn: Vector2 = level.get_node("PlayerSpawn").global_position
	_check(_player().global_position.distance_to(spawn) < 20.0, "knight starts at PlayerSpawn")
	_check(_player().get_node("Camera2D").limit_bottom == level.camera_limit_bottom, "camera limits from the level")
	_check(_player().health == _player().stats.max_health, "health from PlayerStats")


func _test_jump() -> void:
	await _load(GAME)
	var player := _player()
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	await _tap_action("jump")
	_check(await _wait_event("player", "jump at"), "jump event")
	_check(await _wait_event("player", "left floor"), "left the floor")
	_check(await _wait_event("player", "anim idle -> jump"), "jump animation")
	_check(await _wait_event("player", "landed"), "landed again")


func _test_jump_height() -> void:
	await _load(GAME)
	_player().global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	var full := await _measure_jump(60)
	# 48.4 px (3 tiles) and 82 px far is what the levels were built for.
	_check(full.height >= 48.4 and full.height < 51.0, "full jump height (%.1f)" % full.height)
	_check(full.distance >= 82.0 and full.distance < 105.0, "full jump distance (%.1f)" % full.distance)
	var hop := await _measure_jump(1)
	_check(hop.height > 12.0 and hop.height < full.height * 0.6, "tap is a short hop (%.1f)" % hop.height)


func _test_jump_apex() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	await _wait_until(func(): return player.is_on_floor())
	var ground := player.global_position.y
	Input.action_press("jump")
	var frames_at_top := 0
	for i in 60:
		await physics_frame
		if ground - player.global_position.y > 44.0:
			frames_at_top += 1
	Input.action_release("jump")
	# With plain gravity he spends about 11 frames up there.
	_check(frames_at_top >= 15, "hangs at the top (%d frames)" % frames_at_top)


func _test_coyote() -> void:
	# In time: jumps in the air. Too late: just falls.
	for late in [false, true]:
		await _load(GAME)
		var player := _player()
		var top := _add_block(Vector2(0, -400), Vector2(100, 16))
		player.global_position = top + Vector2(30, 0)
		await _wait_until(func(): return player.is_on_floor())
		Input.action_press("move_right")
		_check(await _wait_event("player", "left floor"), "walked off the ledge")
		await _frames(12 if late else 3)
		await _tap_action("jump")
		Input.action_release("move_right")
		var jumped := events.slice(cursor).any(func(e): return "(coyote)" in e[1])
		_check(jumped != late, "coyote jump %s" % ("refused when late" if late else "accepted"))


func _test_jump_buffer() -> void:
	for early in [false, true]:
		await _load(GAME)
		var player := _player()
		var top := _add_block(Vector2(0, -400), Vector2(600, 16))
		player.global_position = top + Vector2(0, -60)
		player.velocity = Vector2.ZERO
		# Pressed a few px above the ground, or way too early.
		await _wait_until(func(): return player.global_position.y > top.y - (50.0 if early else 15.0))
		_check(not player.is_on_floor(), "still in the air")
		await _tap_action("jump")
		_check(await _wait_event("player", "landed"), "landed")
		await _frames(5)
		var jumped := events.slice(cursor).any(func(e): return "(buffered)" in e[1])
		_check(jumped != early, "buffered jump %s" % ("expired" if early else "happens on landing"))


func _test_run() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	await _wait_until(func(): return player.is_on_floor())
	var speed: float = player.stats.speed
	Input.action_press("move_right")
	await _frames(3)
	_check(player.velocity.x > 0.0 and player.velocity.x < speed, "speeds up (%.0f)" % player.velocity.x)
	await _frames(8)
	_check(player.velocity.x == speed, "top speed (%.0f)" % player.velocity.x)
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _frames(14)
	_check(player.velocity.x == -speed, "turned around (%.0f)" % player.velocity.x)
	Input.action_release("move_left")
	await _frames(9)
	_check(player.velocity.x == 0.0, "stopped (%.0f)" % player.velocity.x)


func _test_corner() -> void:
	await _load(GAME)
	var player := _player()
	var top := _add_block(Vector2(0, -400), Vector2(600, 16))
	# A ceiling 30 px up whose right edge covers only 3 px of the knight.
	_add_block(top + Vector2(-53, -38), Vector2(100, 16))
	player.global_position = top
	await _wait_until(func(): return player.is_on_floor())
	Input.action_press("jump")
	_check(await _wait_event("player", "corner corrected"), "corrected")
	var peak := top.y
	for i in 40:
		await physics_frame
		peak = minf(peak, player.global_position.y)
	Input.action_release("jump")
	_check(top.y - peak > 45.0, "keeps the full jump (%.1f)" % (top.y - peak))


func _test_coin() -> void:
	await _load(GAME)
	var coin: Node2D = _level().get_node("Coins/Coin")
	_player().global_position = coin.global_position
	_check(await _wait_event("coin", "Coin picked up by Player"), "coin event")
	_check(await _wait_event("score", "0 -> 1"), "score event")
	_check(game_state.score == 1, "game_state.score == 1")
	_check(_level().get_node("Labels/ScoreLabel").text == "You collected 1 coins.", "score label updated")


func _test_slime() -> void:
	await _load(GAME)
	_touch_slime()
	_check(await _wait_event("player", "took 1 damage from Slime hp 2 -> 1"), "damage event")
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	_check(await _wait_event("player", "invulnerable for"), "invulnerable event")
	_check(await _wait_event("player", "knocked back"), "knockback event")
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "back to NORMAL")
	_check(_player().health == 1, "health == 1")


func _test_knockback() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	# Coming from the left: he must be pushed to the left and up.
	player.global_position = slime.global_position + Vector2(-6, -2)
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	_check(player.velocity.y < 0, "pushed up (vy=%.0f)" % player.velocity.y)
	var x := player.global_position.x
	await _frames(20)
	var dx := player.global_position.x - x
	_check(dx < -5.0, "pushed left, away from the slime (dx=%.1f)" % dx)
	_check(dx > -60.0, "only a light push (dx=%.1f)" % dx)
	_check(not player.animated_sprite.flip_h, "faces the slime")


func _test_invulnerable() -> void:
	await _load(GAME)
	var player := _player()
	_touch_slime()
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "first hit wears off")
	_check(player.is_invulnerable(), "still invulnerable after the stun")
	# Blinking: the sprite alpha changes while invulnerable.
	var alphas := {}
	for i in 30:
		await process_frame
		alphas[player.animated_sprite.modulate.a] = true
	_check(alphas.size() >= 2, "sprite blinks (alphas %s)" % [alphas.keys()])
	# A second touch while invulnerable does nothing.
	_touch_slime()
	await _frames(10)
	_check(player.health == 1, "no damage while invulnerable (hp %d)" % player.health)
	_check(player.player_state == player.PlayerState.NORMAL, "no new DAMAGE state")
	_check(await _wait_event("player", "invulnerability over"), "invulnerability ends")
	await process_frame
	_check(player.animated_sprite.modulate.a == 1.0, "solid again after blinking")
	player.global_position += Vector2(0, -60)
	await _frames(10)
	_touch_slime()
	_check(await _wait_event("player", "hp 1 -> 0"), "second damage event")
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")


func _test_rehit_inside() -> void:
	await _load(GAME)
	var player := _player()
	_touch_slime()
	_check(await _wait_event("player", "hp 2 -> 1"), "first hit")
	# Keep him inside the slime: once invulnerability ends, he is hit again
	# without having to leave and come back.
	_check(await _wait_until(func():
		_touch_slime()
		return player.health == 0, 240), "hit again while still inside")


func _test_hit_mid_jump() -> void:
	await _load(GAME)
	var player := _player()
	# Running right and jumping at the moment of the hit.
	Input.action_press("move_right")
	_touch_slime()
	player.velocity.y = player.stats.jump_velocity
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	await _frames(20)
	Input.action_release("move_right")
	_check(player.player_state == player.PlayerState.DAMAGE, "still in DAMAGE after 20 frames")
	_check(player.velocity.y > 0 or player.is_on_floor(), "gravity pulls him down (vy=%.0f)" % player.velocity.y)


func _test_killzone() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("killzone", "Killzone touched Player"), "killzone event")
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")
	_check(player.health == 0, "health stops at 0 (got %d)" % player.health)
	var vy := player.velocity.y
	await _frames(10)
	_check(player.velocity.y > vy, "dead knight keeps falling faster (vy %.0f -> %.0f)" % [vy, player.velocity.y])
	_check(await _wait_event("player", "reloading level"), "death timer")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	_check(_player().health == _player().stats.max_health, "full health after reload")


func _test_killzone_invulnerable() -> void:
	await _load(GAME)
	var player := _player()
	_touch_slime()
	_check(await _wait_event("player", "invulnerable for"), "hit first")
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("killzone", "Killzone touched Player"), "killzone event")
	_check(await _wait_event("player", "state DAMAGE -> DEATH"), "dies anyway")


func _test_death_music() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")
	_check(await _wait_event("music", "level music stopped"), "music stops")
	# The new level's _ready runs before the scene_changed event.
	_check(await _wait_event("music", "level music started"), "music starts again")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")


func _test_score_reset() -> void:
	game_state.start_game()
	await _wait_event("scene", "game.tscn")
	await _frames(2)
	var coin: Node2D = _level().get_node("Coins/Coin")
	_player().global_position = coin.global_position
	_check(await _wait_event("score", "0 -> 1"), "coin counted")
	_player().global_position = Vector2(_player().global_position.x, 150)
	_check(await _wait_event("player", "reloading level"), "death timer")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	await _frames(2)
	_check(game_state.score == 0, "score back to the level start (got %d)" % game_state.score)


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


func _test_cast() -> void:
	await _load(GAME)
	var player := _player()
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	await _tap_action("attack")
	_check(await _wait_event("spell", "cast dir (1.00, 0.00)"), "cast facing right")
	_check(await _wait_event("spell", "fizzled"), "spell fizzles")
	# Holding the aim stick only aims: the line shows, nothing is cast.
	var caster: Node2D = player.get_node("SpellCaster")
	Input.action_press("aim_left")
	await _frames(50)
	_check(caster.is_aiming(), "aiming while the stick is held")
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell" and "cast" in e[1]), "no cast while aiming")
	# Letting go casts once, in the aimed direction.
	Input.action_release("aim_left")
	_check(await _wait_event("spell", "cast dir (-1.00, 0.00)"), "cast left on release")
	await _frames(30)
	_check(not caster.is_aiming(), "aim line gone after release")
	var casts := events.filter(func(e): return e[0] == "spell" and "cast dir (-1.00" in e[1]).size()
	_check(casts == 1, "exactly one cast per release (got %d)" % casts)
	_check(player.get_node("AnimatedSprite2D").flip_h, "knight turned left")


func _test_spell_kills_slime() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	# Freeze the slime where it walks and put the knight on the same ground,
	# a little to its left (the start has a step that would block the shots).
	slime.set_process(false)
	player.global_position = slime.global_position + Vector2(-50, -4)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	for hp in [[3, 2], [2, 1], [1, 0]]:
		await _cast_at(slime)
		_check(await _wait_event("slime", "took 1 damage from Spell hp %d -> %d" % hp), "slime hp %d -> %d" % hp)
	_check(await _wait_event("slime", "Slime died"), "slime died")
	# Capture the id, not the node: a lambda holding a freed node logs an error.
	var slime_id := slime.get_instance_id()
	_check(await _wait_until(func(): return not is_instance_id_valid(slime_id)), "slime removed from the level")
	_check(player.health == player.stats.max_health, "knight unharmed")


func _test_no_cast_when_hurt() -> void:
	await _load(GAME)
	_touch_slime()
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	await _tap_action("attack")
	await _frames(5)
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell"), "no spell while hurt")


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


## Adds a solid block far from the level's own tiles; returns the middle of its
## top side, where the knight's feet go.
func _add_block(center: Vector2, size: Vector2) -> Vector2:
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	var body := StaticBody2D.new()
	body.add_child(collision)
	body.position = center
	current_scene.add_child(body)
	return center - Vector2(0, size.y / 2.0)


## Runs right at top speed and jumps holding the button for `hold` frames.
func _measure_jump(hold: int) -> Dictionary:
	var player := _player()
	player.global_position.x = -200.0
	player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await _frames(15)
	await _wait_until(func(): return player.is_on_floor())
	var start := player.global_position
	var peak := start.y
	Input.action_press("jump")
	for i in 90:
		await physics_frame
		if i + 1 == hold:
			Input.action_release("jump")
		peak = minf(peak, player.global_position.y)
		if i > 5 and player.is_on_floor():
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	print("  jump hold %d: %.1f high, %.1f far" % [hold, start.y - peak, player.global_position.x - start.x])
	return {height = start.y - peak, distance = player.global_position.x - start.x}


func _player() -> CharacterBody2D:
	return current_scene.get_node("Player")


func _level() -> Node2D:
	return current_scene.get_node("Level")


## Holds the aim stick toward `target` until one spell is cast.
func _cast_at(target: Node2D) -> void:
	var dir := (target.global_position + Vector2(0, -6) - _player().global_position).normalized()
	# Wait out the cooldown first.
	await _frames(25)
	Input.action_press("aim_right", maxf(dir.x, 0.0))
	Input.action_press("aim_left", maxf(-dir.x, 0.0))
	Input.action_press("aim_down", maxf(dir.y, 0.0))
	Input.action_press("aim_up", maxf(-dir.y, 0.0))
	await _frames(1)
	for a in ["aim_left", "aim_right", "aim_up", "aim_down"]:
		Input.action_release(a)


func _touch_slime() -> void:
	var slime: Node2D = _level().get_node("Enemies/Slime")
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
