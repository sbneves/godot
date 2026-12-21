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

	await _scenario("menu start button opens the level", _test_menu_start)
	await _scenario("jump leaves the floor and lands", _test_jump)
	await _scenario("touching a coin adds a point", _test_coin)
	await _scenario("slime hit costs 1 hp and wears off", _test_slime)
	await _scenario("hit knocks the knight up and away from the slime", _test_knockback)
	await _scenario("knight blinks and is invulnerable after a hit", _test_invulnerable)
	await _scenario("staying in the slime hurts again after invulnerability", _test_rehit_inside)
	await _scenario("hit mid-jump falls instead of floating", _test_hit_mid_jump)
	await _scenario("killzone kills and reloads the level", _test_killzone)
	await _scenario("killzone kills even while invulnerable", _test_killzone_invulnerable)
	await _scenario("death stops the music, the level restarts it", _test_death_music)
	await _scenario("pause action pauses and resumes", _test_pause)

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
	_check(await _wait_event("player", "invulnerable for"), "invulnerable event")
	_check(await _wait_event("player", "knocked back"), "knockback event")
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "back to NORMAL")
	_check(_player().health == 1, "health == 1")


func _test_knockback() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = current_scene.get_node("Enemies/Slime")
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
	player.velocity.y = player.JUMP_VELOCITY
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	await _frames(20)
	Input.action_release("move_right")
	_check(player.player_state == player.PlayerState.DAMAGE, "still in DAMAGE after 20 frames")
	_check(player.velocity.y > 0 or player.is_on_floor(), "gravity pulls him down (vy=%.0f)" % player.velocity.y)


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


func _test_killzone_invulnerable() -> void:
	await _load(GAME)
	var player := _player()
	_touch_slime()
	_check(await _wait_event("player", "invulnerable for"), "hit first")
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("killzone", "Player fell in"), "killzone event")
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


func _test_pause() -> void:
	await _load(GAME)
	await _tap_action("pause")
	_check(await _wait_event("pause", "paused"), "paused event")
	_check(paused, "tree is paused")
	await _tap_action("pause")
	_check(await _wait_event("pause", "resumed"), "resumed event")
	_check(not paused, "tree is running")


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
