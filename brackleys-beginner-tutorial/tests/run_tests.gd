extends SceneTree
## Headless gameplay tests, driven by the Debug event log.
## Run from the repository root:
##   godot --headless --fixed-fps 60 --path brackleys-beginner-tutorial -s res://tests/run_tests.gd
## Prints PASS/FAIL per scenario and exits with code 1 if any failed.
## Add `-- --verbose-events` to also print every Debug event.
## Add `-- --only=<text>` to run just the scenarios with that text in the title.
## Add `-- --part=1/4` to run one of 4 parts, so that 4 processes can share the work.
## Events are matched by frame order; with --fixed-fps the run is fast and
## deterministic (the "t=" wall-clock time in the lines is then meaningless).
## (tests/ is left out of the Web export by export_presets.cfg.)

const GAME := "res://game/game.tscn"
const LEVEL_1 := "res://levels/level_01.tscn"
const LEVEL_2 := "res://levels/level_02.tscn"
const LEVEL_3 := "res://levels/level_03.tscn"
## The kicks of level 3: the floor where he stands (from tile, to tile, height), the tile where he
## hops, and the side of the wall that he kicks off with one tap of wind.
const KICKS := [[38, 41, 1, 40, -1.0], [94, 105, 1, 103, 1.0], [94, 102, 5, 96, -1.0], [146, 155, 8, 154, 1.0]]
## Its deep gaps have the same way out, for whoever falls in.
const KICKS_OUT := [[54, 57, 1, 55, 1.0], [155, 158, 4, 156, 1.0]]
const LEVEL_4 := "res://levels/level_04.tscn"
const LEVEL_5 := "res://levels/level_05.tscn"
const SANDBOX_COMBAT := "res://levels/sandbox_combat.tscn"
const SANDBOX_MOVEMENT := "res://levels/sandbox_movement.tscn"
## The first level the game had. Not in the game anymore: most scenarios count on its ground,
## slimes and coins, so that the levels can change without breaking them.
const TEST_LEVEL := "res://tests/test_level.tscn"
const MAIN_MENU := "res://ui/main_menu.tscn"
## Most waits are short; the death timer needs ~2 s (120 frames).
const DEFAULT_TIMEOUT := 180

var debug: Node
var run: Node
var biomes: GDScript  # run/biomes.gd
var game_state: Node  # autoload names are not in scope in a -s script
var events: Array = []  # [category, message]
var cursor := 0  # events before this index were already matched
var failures: Array[String] = []
var current := ""
var _scenarios := 0  # seen so far, for --part


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	debug = root.get_node("Debug")
	game_state = root.get_node("GameState")
	run = root.get_node("Run")
	biomes = load("res://run/biomes.gd")
	debug.enabled = true
	debug.echo = "--verbose-events" in OS.get_cmdline_user_args()
	debug.logged.connect(_on_logged)
	# Never read or overwrite the player's real settings file.
	var settings := root.get_node("Settings")
	settings.persist = false
	settings.load_settings()

	OS.add_logger(ScriptErrors.new(self))
	game_state.start_level(TEST_LEVEL)
	await _wait_event("scene", "game.tscn")
	await _scenario("menu level buttons open each level", _test_menu_levels)
	await _scenario("game scene loads the level and spawns the knight", _test_level_loaded)
	await _scenario("jump leaves the floor and lands", _test_jump)
	await _scenario("holding jump reaches the full height, a tap hops", _test_jump_height)
	await _scenario("the full jump hangs at the top", _test_jump_apex)
	await _scenario("jumping just after leaving a ledge works (coyote time)", _test_coyote)
	await _scenario("jump pressed just before landing jumps on landing", _test_jump_buffer)
	await _scenario("running speeds up, stops and turns smoothly", _test_run)
	await _scenario("the touch stick has a single running speed", _test_stick_speed)
	await _scenario("camera: shows more of what is ahead of him, standing or running", _test_camera_ahead)
	await _scenario("camera: quick turns and climbing between walls don't swing it", _test_camera_steady)
	await _scenario("camera: looks up and down with the stick, only standing on the floor", _test_camera_look)
	await _scenario("holding down drops him through thin platforms, one at a time", _test_drop)
	await _scenario("holding down does nothing on solid ground", _test_drop_solid)
	await _scenario("he drops through the thin platforms of the levels", _test_drop_levels)
	await _scenario("camera: the developer menu changes it and can turn it off", _test_camera_tuning)
	await _scenario("a ceiling corner doesn't stop the jump", _test_corner)
	await _scenario("touching a coin adds a point", _test_coin)
	await _scenario("slime hit costs 1 hp and wears off", _test_slime)
	await _scenario("hit knocks the knight up and away from the slime", _test_knockback)
	await _scenario("knight blinks and is invulnerable after a hit", _test_invulnerable)
	await _scenario("staying in the slime hurts again after invulnerability", _test_rehit_inside)
	await _scenario("hit mid-jump falls instead of floating", _test_hit_mid_jump)
	await _scenario("killzone kills and reloads the level", _test_killzone)
	await _scenario("aether flies to him when he passes near, but not through stone", _test_aether)
	await _scenario("soul embers are taken at a touch, and only if he is hurt", _test_soul_ember)
	await _scenario("runes wait for him to stand on them, and open the choice of an upgrade", _test_rune)
	await _scenario("chests open when he gets to them and let out any mix of things", _test_chest)
	await _scenario("coins from a failed try don't count after the restart", _test_score_reset)
	await _scenario("killzone kills even while invulnerable", _test_killzone_invulnerable)
	await _scenario("there is no music", _test_no_music)
	await _scenario("death stops the music, the level restarts it", _test_death_music)
	await _scenario("pause action pauses and resumes", _test_pause)
	await _scenario("options sliders change bus volumes", _test_volume)
	await _scenario("developer menu changes the movement live", _test_developer)
	await _scenario("developer menu changes the spells live", _test_developer_combat)
	await _scenario("developer menu switches the upgrades on, one by one", _test_developer_upgrades)
	await _scenario("developer menu shows the fps counter", _test_developer_fps)
	await _scenario("warmup covers every sound effect in use", _test_warmup)
	await _scenario("the drawing of a burst fills its area and no more", _test_burst_drawing)
	await _scenario("the drawing of the wind fills its cone and no more", _test_cone_drawing)
	await _scenario("touch controls are level by default", _test_touch_defaults)
	await _scenario("touch controls can be moved and resized", _test_touch_edit)
	await _scenario("the floating stick appears under the thumb", _test_floating_stick)
	await _scenario("attack key casts a spell that fizzles", _test_cast)
	await _scenario("fire button: tap casts ahead, dragging out aims", _test_fire_button)
	await _scenario("fire has a cooldown: no shots nor charge until it is over", _test_fire_cooldown)
	await _scenario("auto-aim: unaimed fire goes to the nearest enemy it can hit", _test_auto_aim)
	await _scenario("auto-aim: the option is in the pause menu and kept", _test_auto_aim_option)
	await _scenario("releasing the aim casts toward the slime and kills it", _test_spell_kills_slime)
	await _scenario("fire flashes the slime red and only delays it", _test_slime_knockback)
	await _scenario("wind button: tap casts down, dragging out aims, no jump", _test_wind_button)
	await _scenario("wind throws the slime far back without hurting it", _test_wind_push)
	await _scenario("quick spells hit one slime, charged ones the group", _test_burst_area)
	await _scenario("wind hurts what it throws against walls, ceilings and thorns", _test_wind_slam)
	await _scenario("a slime thrown by the wind bowls over the others", _test_wind_bump)
	await _scenario("each kind of enemy feels the wind and the fire its own way", _test_enemy_magic)
	await _scenario("wind sends projectiles back", _test_wind_deflect)
	await _scenario("the wind cone gets those in it, not behind him or a wall", _test_wind_cone)
	await _scenario("the wind throws each slime when its drawing gets there", _test_wind_pace)
	await _scenario("wind spreads along the ground, up to walls and past ledges", _test_wind_spread)
	await _scenario("the wind preview shows the cone and the recoil", _test_wind_preview)
	await _scenario("the wind preview shows the flight he will have", _test_wind_flight)
	await _scenario("slimes hit by the wind never throw the knight", _test_wind_no_contact)
	await _scenario("wind in the air: only ground within reach throws him in full", _test_wind_air)
	await _scenario("wind just after leaving a ledge still throws him (coyote time)", _test_wind_coyote)
	await _scenario("fire has sounds: charging, cast and burst",
		_test_spell_sounds.bind("fire", "FireCaster", "aim", "attack"))
	await _scenario("wind has sounds: charging, cast and burst",
		_test_spell_sounds.bind("wind", "WindCaster", "wind_aim", "attack_wind"))
	await _scenario("wind on the ground or a wall throws the knight, on a slime it doesn't", _test_wind_player)
	await _scenario("holding charges the spell, aiming or not", _test_charge)
	await _scenario("hero: every pose is inside its sheet", _test_hero_poses)
	await _scenario("hero: charges with both hands, casts quickly with the one of the element", _test_hero_hands)
	await _scenario("hero: looks where he runs, whatever the aim", _test_hero_facing)
	await _scenario("hero: the poses follow the ground, the flight, the hit and the death", _test_hero_states)
	await _scenario("fire bursts where the aim line ends, with any charge", _test_aim_matches)
	await _scenario("the fire burst doesn't hurt the knight", _test_fire_self)
	await _scenario("the killing blow throws the slime, which pops on landing", _test_slime_death)
	await _scenario("a popped slime: its goo stays on the ground and out of the walls", _test_slime_goo)
	await _scenario("the eye of the slime shines in any light", _test_slime_eye)
	await _scenario("a hit throws the slime off ledges but not through walls", _test_slime_knockback_limits)
	await _scenario("wind throws the slime off ledges and into pits, fire doesn't", _test_wind_ledge)
	await _scenario("a slime killed by a spell can fall into a pit", _test_dead_fall)
	await _scenario("a slime thrown onto a moving platform rides it", _test_slime_ride)
	await _scenario("enemy health bar shows from the first damage", _test_enemy_health_bar)
	await _scenario("the bar shows the knight's health and drains", _test_health_bar)
	await _scenario("a fatal blow leaves him with a little health, once", _test_last_stand)
	await _scenario("health and damage can be tuned", _test_health_tuning)
	await _scenario("no casting while hurt", _test_no_cast_when_hurt)
	await _scenario("W jumps too", _test_w_jumps)
	await _scenario("Space works like the left click: charges and casts wind", _test_space_is_wind)
	await _scenario("mouse: a click casts wind down and fire at the cursor", _test_mouse_click)
	await _scenario("mouse: dragging aims, letting go casts there", _test_mouse_drag)
	await _scenario("mouse: touches' emulated clicks and the pause don't cast", _test_mouse_ignored)
	await _scenario("slime turns back at a ledge", _test_slime_ledge)
	await _scenario("goal opens the level complete screen", _test_goal)
	await _scenario("play again restarts the level with no coins", _test_play_again)
	await _scenario("goal doesn't count for a dead knight", _test_goal_dead)
	await _scenario("checkpoint: a death only undoes what came after it", _test_checkpoint)
	await _scenario("checkpoint: restart, play again and the menu start over", _test_checkpoint_forgotten)
	await _scenario("checkpoint: no enemy reaches the knight there", _test_checkpoints_safe)
	await _scenario("checkpoint: the tutorial's open gates stay open", _test_checkpoint_gate)
	await _scenario("combat sandbox: closed box, a slime every 3 s", _test_sandbox_combat)
	await _scenario("combat sandbox: the pause menu chooses the enemies", _test_enemy_choice)
	await _scenario("combat sandbox: infinite health, only there", _test_infinite_health)
	await _scenario("new enemies: the sheets have every drawing and shining eyes", _test_foe_sheets)
	await _scenario("maw: warns, bites who stays, misses who leaves", _test_maw)
	await _scenario("maw: doesn't leave its platform", _test_maw_ledge)
	await _scenario("bones: throws at him, and walls protect", _test_bones)
	await _scenario("bones: a bone sent back by the wind hurts enemies, not him", _test_bone_deflected)
	await _scenario("tar: leaps up to him and lands", _test_tar)
	await _scenario("wraith: hovers, dives and rises again", _test_wraith)
	await _scenario("new enemies: reach him from 206 px, only on the screen", _test_foes_range)
	await _scenario("new enemies: a hit breaks the attack, and they die for good", _test_foes_hit)
	await _scenario("parry: wind just before the blow leaves the enemy helpless, in slow motion", _test_parry)
	await _scenario("parry: the attack that follows needs no aim and kills, or is critical", _test_parry_attack)
	await _scenario("parry: several at once, and there is time for a critical hit on each", _test_parry_group)
	await _scenario("parry: too early, too late or switched off it is the usual wind", _test_parry_timing)
	await _scenario("parry: a bone goes back to who threw it, critical, without slow motion", _test_parry_bone)
	await _scenario("swapped hands: the pause menu of any level swaps spells, buttons and hands", _test_swap)
	await _scenario("swapped hands: the wind slashes what is in front of him", _test_slash)
	await _scenario("swapped hands: the slash hurts an enemy that attacks, and doesn't stop it", _test_slash_attackers)
	await _scenario("swapped hands: the critical slash pushes the others out of his way", _test_critical_push)
	await _scenario("swapped hands: the start of the flight parries, and the slash dashes there, critical", _test_flight_parry)
	await _scenario("swapped hands: the flight is a perfect dodge, whatever its direction", _test_flight_dodge)
	await _scenario("swapped hands: in flames he flies and burns, once until he lands, and nothing hurts him", _test_flight)
	await _scenario("swapped hands: the flight is the one that was shown", _test_flight_preview)
	await _scenario("swapped hands: he flies down through thin platforms, never through solid ground", _test_flight_thin)
	await _scenario("swapped hands: flying climbs between two walls, never up a single one", _test_flight_walls)
	await _scenario("movement sandbox: no enemies, no deadly falls", _test_sandbox_movement)
	await _scenario("movement sandbox: quick wind climbs between the two walls", _test_wind_climb)
	await _scenario("movement sandbox: tapping the wind climbs the walls without aiming", _test_wind_climb_taps)
	await _scenario("in the air by a wall, wind that is not aimed goes at it", _test_wind_wall_aim)
	await _scenario("falling right next to a wall he slides down it", _test_wall_slide)
	await _scenario("movement sandbox: sliding gives more time for each tap of the climb", _test_wall_slide_climb)
	await _scenario("tutorial: walking and wind lead up to the first enemy", _test_tutorial_climb)
	await _scenario("tutorial: quick and charged fire open the gates, safely", _test_tutorial_fire)
	await _scenario("tutorial: text, enemies and gate fit in one screen", _test_tutorial_view)
	await _scenario("tutorial: only aimed fire opens the third gate", _test_tutorial_aim)
	await _scenario("tutorial: only charged diagonal wind crosses the gaps", _test_tutorial_diagonal)
	await _scenario("tutorial: the pit has a way back, the goal leads to level 1", _test_tutorial_end)
	await _scenario("tutorial: desktop texts teach the mouse", _test_tutorial_keyboard)
	for level: Array in [["level 3", LEVEL_3], ["movement sandbox", SANDBOX_MOVEMENT]]:
		await _scenario("%s: lamps shine where they are painted" % level[0], _test_lamps.bind(level[1]))
	for level: Array in [["level 1", LEVEL_1], ["level 2", LEVEL_2], ["level 3", LEVEL_3], ["level 4", LEVEL_4], ["level 5", LEVEL_5]]:
		await _scenario("%s: the stone in the picture is where the ground is" % level[0], _test_level_picture.bind(level[1]))
		await _scenario("%s: the background covers any screen" % level[0], _test_backdrops.bind(level[1]))
		await _scenario("%s: its light is on the hero and the enemies" % level[0], _test_level_light.bind(level[1]))
		if level[1] == LEVEL_5:
			continue  # It also goes left: see _test_level_5().
		# Levels where some places ask for charged wind.
		var charged: bool = level[1] in [LEVEL_2, LEVEL_4]
		await _scenario("%s can be played from start to goal" % level[0], _test_playthrough.bind(level[1], false, charged))
		await _scenario("%s can be played with %s wind instead of jumps" % [level[0], "quick and charged" if charged else "quick"],
			_test_playthrough.bind(level[1], true, charged))
	for level: Array in [["tutorial", TUTORIAL], ["combat sandbox", SANDBOX_COMBAT], ["movement sandbox", SANDBOX_MOVEMENT]]:
		await _scenario("%s: the stone in the picture is where the ground is" % level[0], _test_level_picture.bind(level[1]))
		await _scenario("%s: the background covers any screen" % level[0], _test_backdrops.bind(level[1]))
		await _scenario("%s: its light is on the hero and the enemies" % level[0], _test_level_light.bind(level[1]))
	await _scenario("level 4: his hands and his fire light the dark", _test_darkness)
	for level: Array in [["level 1", LEVEL_1, 0], ["level 2", LEVEL_2, 0], ["level 3", LEVEL_3, 0], ["level 4", LEVEL_4, 0], ["level 5", LEVEL_5, 0]]:
		await _scenario("%s: every coin can be picked up, however he arrives" % level[0], _test_coins_in_reach.bind(level[1], level[2]))
	for level: Array in [["level 4", LEVEL_4], ["level 5", LEVEL_5]]:
		await _scenario("%s: thorns hurt him where they are painted, and let him out" % level[0], _test_thorns.bind(level[1]))
	for level: Array in [["level 1", LEVEL_1], ["level 2", LEVEL_2], ["level 3", LEVEL_3], ["level 4", LEVEL_4], ["level 5", LEVEL_5]]:
		await _scenario("%s: no fine movement, nothing narrow or moving to land on" % level[0], _test_wide_ground.bind(level[1]))
	await _scenario("level 1: quick wind gets over its holes, and out of them", _test_level_1_hops)
	await _scenario("level 2: only charged jumps get through, and every fall has a way out", _test_charged_jumps)
	await _scenario("level 2: the maws don't reach where he charges in peace", _test_maw_refuges)
	await _scenario("level 3: one unhurried kick off a wall, never a quick hop, gets up each ledge", _test_kicks)
	await _scenario("level 4: no two climbs, drops or groups of enemies alike", _test_no_repeats.bind(LEVEL_4))
	await _scenario("level 4: the last climb takes him out of the reach of the tars", _test_climb_refuge)
	await _scenario("level 5 can be played from start to goal, against its wraiths", _test_level_5.bind(4, true))
	await _scenario("level 5: late on the walls, he still gets through", _test_level_5.bind(20, false))
	await _scenario("level 5: its pits have a way out, and its mechanics are needed", _test_level_5_falls)
	await _scenario("level 4: slow taps climb its shafts, and its pits have a way out", _test_shafts)
	await _scenario("roguelite: every block fits, and the doors are the last thing", _test_blocks)
	await _scenario("roguelite: quick wind is enough for the main way of every block", _test_block_ways)
	await _scenario("roguelite: the optional ways pay and lead back", _test_block_extras)
	await _scenario("roguelite: rooms of five blocks can be crossed", _test_dealt_rooms)
	await _scenario("roguelite: no room starts under attack", _test_room_starts)
	await _scenario("roguelite: no enemy gets to the doors", _test_doors_safe)
	await _scenario("roguelite: no step to shoot maws and slimes from", _test_no_perches)
	await _scenario("roguelite: he drops through the thin platforms of every block", _test_block_drops)
	await _scenario("roguelite: the deals of blocks and the doors", _test_deals)
	await _scenario("roguelite: as many coins as the shop costs", _test_economy)
	await _scenario("roguelite: the last block locks him in", _test_ambush)
	await _scenario("roguelite: a run goes from room to room to the final challenge", _test_run_flow)
	await _scenario("roguelite: leaving, going on and dying", _test_run_death)
	await _scenario("roguelite: the shop", _test_run_shop)
	await _scenario("roguelite: every upgrade has its effect", _test_upgrades)
	await _scenario("charged fire can cost charges (a test, off by default)", _test_fire_charges)
	await _scenario("the test level can be played from start to goal", _test_playthrough.bind(TEST_LEVEL, false))
	await _scenario("the test level can be played with quick wind instead of jumps", _test_playthrough.bind(TEST_LEVEL, true))

	print("\n%d failure(s)" % failures.size())
	for f in failures:
		print("  - " + f)
	quit(1 if failures else 0)


# --- scenarios ---------------------------------------------------------------

func _test_menu_levels() -> void:
	var paths: Array = game_state.SANDBOXES.keys() + game_state.LEVELS.keys()
	for path: String in paths:
		await _load(MAIN_MENU)
		var buttons := current_scene.get_node("%LevelButtons").get_children() \
				+ current_scene.get_node("%SandboxButtons").get_children()
		_check(buttons.size() == paths.size(), "one button per level")
		_check(buttons[0].has_focus(), "first level focused")
		var button: Button = buttons.filter(func(b): return b.name == path.get_file().get_basename())[0]
		button.pressed.emit()
		_check(await _wait_event("menu", "picked " + path.get_file().get_basename()), "menu event")
		_check(await _wait_event("scene", "game.tscn"), "game scene loaded")
		await _frames(2)
		_check(_level().scene_file_path == path, "loaded %s" % path)
		if path in game_state.SANDBOXES:
			_check(not game_state.has_next_level(), "a sandbox has no next level")
	await _back_to_test_level()  # the next scenarios load the level that was picked last


func _test_sandbox_combat() -> void:
	game_state.start_level(SANDBOX_COMBAT)
	_check(await _wait_event("scene", "game.tscn"), "game scene loaded")
	await _frames(2)
	var player := _player()
	var spawner := _level().get_node("Enemies/EnemySpawner")
	spawner.choice = 0
	# Out of reach: this is about the slimes.
	player.global_position = _add_block(Vector2(256, -165), Vector2(40, 8))
	var frames: Array[int] = []
	var enemies := get_nodes_in_group("enemies").size()
	_check(enemies == 0, "starts empty")
	for i in 60 * 13:
		await physics_frame
		var now := get_nodes_in_group("enemies")
		if now.size() > enemies:
			enemies = now.size()
			frames.append(i)
			_check(absf(now[-1].global_position.x - player.global_position.x) >= 80.0, "not on top of the knight")
	_check(frames.size() == 4, "4 slimes in 13 s (%d)" % frames.size())
	for i in range(1, frames.size()):
		_check(absi(frames[i] - frames[i - 1] - 180) <= 2, "3 s apart (%d frames)" % (frames[i] - frames[i - 1]))
	for slime: Node2D in get_nodes_in_group("enemies"):
		_check(slime.global_position.y == 0.0 and slime.global_position.x > 0.0 \
				and slime.global_position.x < 512.0, "slime on the floor, inside the box")
	# The limit, and a freed enemy making room again.
	spawner.max_alive = 4
	spawner.spawn()
	_check(get_nodes_in_group("enemies").size() == 4, "limit respected")
	get_nodes_in_group("enemies")[0].queue_free()
	await _frames(2)
	spawner.spawn()
	_check(get_nodes_in_group("enemies").size() == 4, "room for another one")
	# The spots are random, so a slime could walk into him from here on.
	spawner.get_node("Timer").stop()
	for slime in get_nodes_in_group("enemies"):
		slime.queue_free()
	# The platforms let him jump through from below: up to the highest one.
	for step: Array in [[256, 0, -40], [208, -40, -72], [216, -72, -104]]:
		player.global_position = Vector2(step[0], step[1] - 1)
		player.velocity = Vector2.ZERO
		await _frames(10)
		Input.action_press("jump")
		await _frames(50)
		Input.action_release("jump")
		_check(player.is_on_floor() and absf(player.global_position.y - step[2]) < 1.0,
			"jumps from %d to %d (y=%.1f)" % [step[1], step[2], player.global_position.y])
	# They are painted where he stands.
	var bridges: TileMapLayer = _level().get_node("Tiles/Bridges")
	var sprite: Sprite2D = _level().get_node("GroundPicture")
	var picture := sprite.texture.get_image()
	for cell in bridges.get_used_cells():
		var at := Vector2i(bridges.to_global(bridges.map_to_local(cell)) - sprite.global_position) - Vector2i(0, 6)
		_check(picture.get_pixelv(at).get_luminance() > 0.2 and picture.get_pixelv(at - Vector2i(0, 1)).get_luminance() < 0.6, "shelf painted at %s" % cell)
	# Closed on every side.
	var center := Vector2(256, -20)
	for dir: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		_check(not _ray(center, center + dir * 400.0).is_empty(), "wall towards %s" % dir)
	_check(not _ray(Vector2(180, -20), Vector2(180, -400)).is_empty(), "closed at the top")
	spawner.choice = -1
	await _back_to_test_level()


func _test_enemy_choice() -> void:
	game_state.start_level(SANDBOX_COMBAT)
	await _wait_event("scene", "game.tscn")
	await _frames(2)
	_player().global_position = _add_block(Vector2(256, -165), Vector2(40, 8))
	var spawner := _level().get_node("Enemies/EnemySpawner")
	var button: Button = current_scene.get_node("PauseMenu").enemies_button
	await _tap_action("pause")
	_check(button.visible and button.text == "Enemies: Mix", "starts with all (%s)" % button.text)
	for title in ["Slime", "Maw", "Bones", "Tar", "Wraith"]:
		button.pressed.emit()
		await process_frame
		await process_frame
		_check(button.text == "Enemies: " + title, "%s in the button (%s)" % [title, button.text])
		var there := get_nodes_in_group("enemies")
		_check(there.size() == 1 and there[0].name.begins_with(title), "only a %s (%s)" % [title, there])
	button.pressed.emit()
	await process_frame
	_check(button.text == "Enemies: Mix", "back to all")
	await _tap_action("pause")
	# Every kind comes, but only a few of those that attack at the same time.
	var kinds := {}
	for i in 14:
		spawner.spawn()
	for enemy in get_nodes_in_group("enemies"):
		kinds[enemy.scene_file_path] = true
	_check(kinds.size() == 5, "all kinds (%d)" % kinds.size())
	_check(spawner._hunters == 5, "5 attackers at most (%d)" % spawner._hunters)
	await _back_to_test_level()
	await _tap_action("pause")
	_check(not current_scene.get_node("PauseMenu").sandbox_row.visible, "no button in the levels")
	await _tap_action("pause")


const FOES := ["maw", "bones", "tar", "wraith"]
const MELEE := ["maw", "tar", "wraith"]


## A floor far from the level, the knight on it and one enemy that looks at him.
## Returns [enemy, middle of the floor].
func _foe(kind: String, foe_x: float, player_x: float) -> Array:
	await _load(GAME)
	var top := _add_block(Vector2(0, -2000), Vector2(900, 16))
	_player().global_position = top + Vector2(player_x, -1)
	_player().velocity = Vector2.ZERO
	_show_knight()
	var foe: Node2D = load("res://enemies/%s/%s.tscn" % [kind, kind]).instantiate()
	foe.position = top + Vector2(foe_x, 0)
	_level().add_child(foe)
	return [foe, top]


## The camera at once on him, also outside of the test level: an enemy only attacks on the screen.
func _show_knight() -> void:
	var camera: Camera2D = _player().get_node("Camera2D")
	camera.limit_top = -10000000
	camera.limit_right = 10000000
	camera.limit_left = -10000000
	camera.snap()


func _test_foe_sheets() -> void:
	var code: String = (load("res://components/flash.gdshader") as Shader).code
	var shining := []
	for part in code.get_slice("SHINING[8] = {", 1).get_slice("};", 0).split("vec3(").slice(1):
		var rgb := part.get_slice(")", 0).split_floats(",")
		shining.append(Color8(int(rgb[0]), int(rgb[1]), int(rgb[2])))
	for i in FOES.size():
		var sheet := (load("res://assets/sprites/%s_body.png" % FOES[i]) as Texture2D).get_image()
		_check(sheet.get_size() == Vector2i(40 * 8, 34 * 4), "%s: 8 x 4 drawings" % FOES[i])
		for row in 4:
			var eyes := false
			for column in 8:
				var cell := sheet.get_region(Rect2i(column * 40, row * 34, 40, 34))
				var used := cell.get_used_rect()
				_check(used.has_area(), "%s drawing %d, %d" % [FOES[i], row, column])
				# Cut off by the cell?
				_check(used.position.x > 0 and used.end.x < 40 and used.position.y > 0, "%s drawing %d, %d fits (%s)" % [FOES[i], row, column, used])
				for y in 34:
					for x in 40:
						eyes = eyes or cell.get_pixel(x, y) in [shining[i * 2], shining[i * 2 + 1]]
			# Hurt, some shut their eyes.
			_check(eyes or row == 3, "%s: eyes that shine in row %d" % [FOES[i], row])


func _test_maw() -> void:
	var made: Array = await _foe("maw", 100, 0)
	var maw: Node2D = made[0]
	var player := _player()
	_check(await _wait_event("maw", "ROAM -> WINDUP"), "crouches when near")
	var warned := Engine.get_physics_frames()
	_check(player.health == 100, "not hurt yet")
	_check(await _wait_event("maw", "bites"), "bites")
	_check(Engine.get_physics_frames() - warned >= 30, "with a warning of 0.5 s or more")
	await _frames(10)
	_check(player.health == 70, "it hurts, once (%d)" % player.health)
	# Out of the way in time.
	made = await _foe("maw", 100, 0)
	player = _player()
	await _wait_event("maw", "ROAM -> WINDUP")
	Input.action_press("move_left")
	_check(await _wait_event("maw", "bites"), "bites the air")
	await _frames(15)
	Input.action_release("move_left")
	_check(player.health == 100, "running away works")


func _test_maw_ledge() -> void:
	await _load(GAME)
	var ledge := _add_block(Vector2(60, -2000), Vector2(120, 16))
	_player().global_position = _add_block(Vector2(-60, -2000), Vector2(60, 16)) + Vector2(0, -1)
	var maw: Node2D = load("res://enemies/maw/maw.tscn").instantiate()
	maw.position = ledge
	_level().add_child(maw)
	for i in 300:
		await physics_frame
		if maw.global_position.x < ledge.x - 60.0 or maw.global_position.y != ledge.y:
			_check(false, "left its platform (%s)" % maw.global_position)
			return


func _test_bones() -> void:
	var made: Array = await _foe("bones", 110, 0)
	var player := _player()
	_check(await _wait_event("bones", "ROAM -> WINDUP"), "sees him from afar")
	_check(await _wait_event("bones", "throws a bone"), "throws")
	_check(await _wait_event("player", "took 15 damage from"), "it hits who stands still")
	_check(await _wait_event("bone", "broke"), "and breaks")
	# A higher platform is within reach too.
	made = await _foe("bones", 100, 0)
	player = _player()
	player.global_position = _add_block(Vector2(0, -2040), Vector2(40, 8)) + Vector2(0, -1)
	_check(await _wait_event("player", "took 15 damage from", 300), "hits him on a platform")
	# Under a low shelf, a flatter throw.
	made = await _foe("bones", 100, 0)
	_add_block(made[1] + Vector2(50, -36), Vector2(100, 6))
	_check(await _wait_event("player", "took 15 damage from", 300), "hits him under a shelf")
	# Behind a wall it doesn't even try.
	made = await _foe("bones", 100, 0)
	_add_block(made[1] + Vector2(50, -60), Vector2(16, 120))
	var seen := events.size()
	await _frames(200)
	_check(not events.slice(seen).any(func(e): return e[0] == "bones" and "WINDUP" in e[1]), "a wall hides him")
	_check(_player().health == 100, "and protects him")


func _test_bone_deflected() -> void:
	var made: Array = await _foe("bones", 100, 0)
	var bones: Node2D = made[0]
	_check(await _wait_event("bones", "throws a bone"), "throws")
	await _frames(10)
	var shots := get_nodes_in_group("enemy_projectiles")
	_check(shots.size() == 1, "one bone in the group")
	var way: Vector2 = (bones.global_position + Vector2(0, -7) - shots[0].global_position).normalized()
	shots[0].deflect(way)
	_check(await _wait_event("bones", "hp 100 -> 33"), "sent back, it takes 67 from who threw it")
	# Through him, without hurting.
	var shot: Node2D = load("res://enemies/bones/bone_shot.gd").new()
	_level().add_child(shot)
	shot.global_position = _player().global_position + Vector2(-30, -6)
	shot.deflect(Vector2.RIGHT)
	await _frames(12)
	_check(_player().health == 100, "doesn't hurt him anymore")


func _test_tar() -> void:
	var made: Array = await _foe("tar", 90, 0)
	var tar: Node2D = made[0]
	var top: Vector2 = made[1]
	var player := _player()
	var shelf := _add_block(Vector2(0, -2032), Vector2(48, 8))
	player.global_position = shelf + Vector2(0, -1)
	_check(await _wait_event("tar", "ROAM -> WINDUP"), "flattens")
	_check(await _wait_event("tar", "leaps"), "leaps")
	_check(await _wait_event("tar", "landed"), "lands")
	_check(absf(tar.global_position.y - shelf.y) < 1.0 and absf(tar.global_position.x) < 24.0, "on his platform (%s)" % (tar.global_position - top))
	_check(player.health == 80, "on him")
	# From right below a shelf of the sandbox, through it.
	game_state.start_level(SANDBOX_COMBAT)
	await _wait_event("scene", "game.tscn")
	await _frames(2)
	_level().get_node("Enemies/EnemySpawner/Timer").stop()
	_player().global_position = Vector2(256, -41)
	tar = load("res://enemies/tar/tar.tscn").instantiate()
	tar.position = Vector2(256, 0)
	_level().add_child(tar)
	_check(await _wait_event("tar", "leaps") and await _wait_event("tar", "landed"), "leaps from below")
	_check(absf(tar.global_position.y + 42.0) < 3.0, "onto the shelf (%.1f)" % tar.global_position.y)
	await _back_to_test_level()
	# A platform too high for it: it waits below.
	made = await _foe("tar", 40, 0)
	tar = made[0]
	top = made[1]
	player = _player()
	shelf = _add_block(top + Vector2(0, -64), Vector2(48, 8))
	player.global_position = shelf + Vector2(0, -1)
	var seen := events.size()
	await _frames(200)
	_check(not events.slice(seen).any(func(e): return e[0] == "tar" and "WINDUP" in e[1]), "doesn't leap 4 tiles up")
	# He goes up during the warning: the leap falls short.
	made = await _foe("tar", 60, 0)
	tar = made[0]
	top = made[1]
	player = _player()
	await _wait_event("tar", "ROAM -> WINDUP")
	var highest := 0.0
	for i in 120:
		player.global_position = top + Vector2(0, -130)
		player.velocity = Vector2.ZERO
		await physics_frame
		highest = maxf(highest, top.y - tar.global_position.y)
	_check(highest > 40.0 and highest <= 61.0, "never leaps higher than 60 px (%.1f)" % highest)
	_check(player.health == 100, "and doesn't reach him")
	# Over a pit it stays where it is.
	await _load(GAME)
	var ledge := _add_block(Vector2(100, -2000), Vector2(100, 16))
	tar = load("res://enemies/tar/tar.tscn").instantiate()
	tar.position = ledge
	_level().add_child(tar)
	player = _player()
	for i in 200:
		player.global_position = ledge + Vector2(-90, -10)
		player.velocity = Vector2.ZERO
		await physics_frame
	_check(tar.global_position.y == ledge.y, "doesn't leap into a pit")


func _test_wraith() -> void:
	var made: Array = await _foe("wraith", 120, 0)
	var wraith: Node2D = made[0]
	var top: Vector2 = made[1]
	var player := _player()
	_check(await _wait_event("wraith", "ROAM -> WINDUP", 400), "gets in place")
	_check(wraith.global_position.y < top.y - 35.0, "above him (%.0f)" % (top.y - wraith.global_position.y))
	_check(player.health == 100, "without touching him")
	_check(await _wait_event("wraith", "dives"), "dives")
	_check(await _wait_event("player", "took 20 damage from Wraith", 60), "hits who stands still")
	_check(await _wait_event("wraith", "RECOVER -> ROAM", 200), "rests")
	_check(wraith.global_position.y < top.y - 10.0, "and is up again (%.0f)" % (top.y - wraith.global_position.y))
	# He runs away during the warning: the dive goes after him.
	made = await _foe("wraith", 120, 0)
	wraith = made[0]
	player = _player()
	await _wait_event("wraith", "ROAM -> WINDUP", 400)
	player.global_position.x -= 110.0
	player.get_node("Camera2D").snap()
	await _wait_event("wraith", "dives")
	_check(await _wait_event("player", "damage from Wraith", 90), "however far he is")
	# Through the shelves of the sandbox, but not into its walls or floor.
	game_state.start_level(SANDBOX_COMBAT)
	await _wait_event("scene", "game.tscn")
	await _frames(2)
	_level().get_node("Enemies/EnemySpawner/Timer").stop()
	player = _player()
	player.global_position = Vector2(220, -1)
	wraith = load("res://enemies/wraith/wraith.tscn").instantiate()
	wraith.position = Vector2(330, 0)
	_level().add_child(wraith)
	for i in 2:
		_check(await _wait_event("wraith", "dives", 400), "dives from above a shelf")
	for i in 200:
		player.global_position = Vector2(8, -1)
		await physics_frame
		var middle: Vector2 = wraith.global_position + Vector2(0, -11)
		if middle.x < 0.0 or middle.y > 0.0 or middle.y < -192.0:
			_check(false, "went out of the box (%s)" % middle)
			break
	await _back_to_test_level()
	# Pushed by the wind, it doesn't fall.
	made = await _foe("wraith", 300, 0)
	wraith = made[0]
	await _frames(60)
	var height := wraith.global_position.y
	wraith.take_hit(0, null, Vector2(150, -100))
	_check(await _wait_event("wraith", "landed"), "the push ends")
	_check(absf(wraith.global_position.y - height) < 4.0, "at the same height (%.1f)" % (wraith.global_position.y - height))


## From as far as 206 px each one goes for him and gets him; not from farther, or from off the screen.
func _test_foes_range() -> void:
	_wide_screen()
	for kind: String in FOES:
		var made: Array = await _foe(kind, 195, 0)
		await _frames(2)
		_check(made[0]._is_on_camera(), "%s: on the screen" % kind)
		_check(await _wait_event("player", "damage from", 700), "%s: gets him from there" % kind)
		made = await _foe(kind, 240 if kind == "wraith" else 218, 0)
		made[0].direction = -1
		for i in 600:
			if made[0].phase != 0:
				break
			await physics_frame
		var from: float = made[0]._to(_player()).length()
		_check(made[0].phase == 1 and from <= 206.0, "%s: comes nearer first (%.0f)" % [kind, from])
		# To his left, with him looking right: nearer, but out of the picture.
		made = await _foe(kind, -150, 0)
		var player := _player()
		await _frames(2)
		_check(not made[0]._is_on_camera(), "%s: off the screen" % kind)
		var attacks := 0
		var seen := 0
		for i in 240:
			seen += int(made[0]._is_on_camera())
			attacks += int(made[0].phase == 2 and seen == 0)
			await physics_frame
		_check(attacks == 0, "%s: no attack from off the screen" % kind)
		# About to attack, and he looks away.
		made = await _foe(kind, 60, 0)
		player = _player()
		await _wait_event(kind, "ROAM -> WINDUP", 400)
		player.global_position.x -= 200.0
		player.get_node("Camera2D").snap()
		_check(await _wait_event(kind, "WINDUP -> ROAM", 90), "%s: gives up when it goes out of sight" % kind)
	_wide_screen(false)


func _test_foes_hit() -> void:
	for kind: String in FOES:
		var made: Array = await _foe(kind, 60, 0)
		var foe: Node2D = made[0]
		_check(await _wait_event(kind, "ROAM -> WINDUP", 400), "%s: about to attack" % kind)
		await _frames(5)
		foe.take_hit(34, _player())
		var seen := events.size()
		await _wait_event(kind, "RECOVER -> ROAM", 400)
		_check(not events.slice(seen).any(func(e): return e[0] == kind and "-> ATTACK" in e[1]), "%s: the hit broke it" % kind)
		_check(foe.is_dead == false and foe.health_bar.visible, "%s: hurt" % kind)
		foe.take_hit(999, _player())
		var id := foe.get_instance_id()
		_check(await _wait_until(func(): return not is_instance_id_valid(id), 240), "%s: gone" % kind)
		await _frames(20)


## Waits until the blow of `foe` is `before` seconds away, and casts wind at it.
func _parry(foe: Node2D, before := 0.1, charge := 0.0) -> bool:
	var caster := _player().get_node("WindCaster")
	if not await _wait_until(func(): return foe.strike_in() <= before, 500):
		return false
	caster.cast(caster.global_position.direction_to(foe.global_position + Vector2(0, -6)), charge)
	return await _wait_until(func(): return foe.is_helpless(), 20)


func _is_slow() -> bool:
	return is_equal_approx(Engine.time_scale, 0.25)


func _test_parry() -> void:
	for kind: String in MELEE:
		var made: Array = await _foe(kind, 60, 0)
		var foe: Node2D = made[0]
		var hp: int = foe.health
		_check(await _parry(foe, 0.1), "%s: parried" % kind)
		_check(_is_slow(), "%s: slow motion (%.2f)" % [kind, Engine.time_scale])
		_check(_effects("parry_burst") == 1, "%s: the burst of the parry" % kind)
		_check(_plays("parry"), "%s: and its sound" % kind)
		var at := foe.global_position
		await _seconds(1.2)
		_check(_is_slow() and foe.is_helpless(), "%s: for a while" % kind)
		_check(_effects("parry_burst") == 0, "%s: which plays in real time" % kind)
		_check(absf(foe.global_position.x - at.x) < 1.0 and foe.health == hp, "%s: not thrown or hurt" % kind)
		await _seconds(0.5)
		_check(Engine.time_scale == 1.0 and not foe.is_helpless(), "%s: over" % kind)
		_check(_player().health == 100, "%s: he isn't hurt" % kind)
		_check(await _wait_event(kind, "RECOVER -> ROAM", 400), "%s: goes on" % kind)
	# Hurt by something else, or out of the level: back to normal speed.
	var maw: Node2D = (await _foe("maw", 60, 0))[0]
	await _parry(maw)
	_player().take_damage(20)
	await _wait_until(func(): return Engine.time_scale == 1.0, 60)
	_check(not maw.is_helpless() and Engine.time_scale == 1.0, "a hit ends it")
	maw = (await _foe("maw", 60, 0))[0]
	await _parry(maw)
	await _load(GAME)
	_check(Engine.time_scale == 1.0, "so does leaving")


## How many effects with this sheet are playing (enemies/foe_effect.gd).
func _effects(sheet: String) -> int:
	return root.find_children("*", "Node2D", true, false).filter(func(node):
		var kind = node.get("_kind")
		return kind is Dictionary and kind.has("sheet") and kind.sheet.resource_path.get_file() == sheet + ".png").size()


func _plays(sound: String) -> bool:
	return root.find_children("*", "AudioStreamPlayer2D", true, false).any(func(node):
		return node.stream and node.stream.resource_path.get_file() == sound + ".wav")


## Real seconds, whatever the speed of the game.
func _seconds(time: float) -> void:
	for i in roundi(time * 60.0):
		await process_frame


func _test_parry_attack() -> void:
	var settings := root.get_node("Settings")
	settings.set_fire_auto_aim(false)  # it doesn't matter
	for kind: String in MELEE:
		var foe: Node2D = (await _foe(kind, 60, 0))[0]
		var fire := _player().get_node("FireCaster")
		fire._cooldown = 0.25
		await _parry(foe, 0.1)
		# Another one in the way, and looking to the other side.
		var other: Node2D = _add_slime(_player().global_position.lerp(foe.global_position, 0.5))
		other.set_physics_process(false)
		_player().animated_sprite.flip_h = foe.global_position.x > _player().global_position.x
		fire.press()
		await _seconds(0.1)
		fire.release(Vector2.ZERO)
		await process_frame
		_check(Engine.time_scale == 1.0, "%s: normal speed again" % kind)
		_check(await _wait_event(kind, "critical hit", 90), "%s: hit without aiming" % kind)
		_check(_effects("parry_critical") == 1, "%s: with its own burst" % kind)
		var burst: Node2D = root.find_children("*", "Node2D", true, false).filter(func(node):
			return node is FoeEffect and node._kind.sheet.resource_path.ends_with("parry_critical.png"))[0]
		_check(burst._age < 0.1, "%s: seen from its start (%.2f s)" % [kind, burst._age])
		_check(_plays("parry_critical"), "%s: and sound" % kind)
		_check(not is_instance_valid(foe) or foe.is_dead, "%s: at once" % kind)
		await _wait_until(func(): return Engine.time_scale == 1.0)
	# Without the instant death.
	settings.set_tuning("maw/parry_kills", 0.0)
	var maw: Node2D = (await _foe("maw", 60, 0))[0]
	await _parry(maw)
	_player().get_node("FireCaster").release(Vector2.ZERO)
	await _tap_action("attack")
	_check(await _wait_event("maw", "hp 130 -> 55", 90), "a critical hit of 3 x 25")
	_check(not maw.is_dead and not maw.is_helpless(), "and it goes on")
	# Aimed somewhere else, it goes there.
	maw = (await _foe("maw", 60, 0))[0]
	await _parry(maw)
	_player().get_node("FireCaster").cast(Vector2.UP)
	await _seconds(0.5)
	_check(maw.health == 130, "aiming wins")
	settings.load_settings()


func _test_parry_timing() -> void:
	var settings := root.get_node("Settings")
	for case: Array in [["early", 0.25, true], ["switched off", 0.1, false]]:
		settings.set_tuning("wind/parry", float(case[2]))
		var maw: Node2D = (await _foe("maw", 60, 0))[0]
		var x := 0.0
		_check(not await _parry(maw, case[1], 1.0), "%s: no parry" % case[0])
		await _frames(20)
		x = maw.global_position.x
		_check(Engine.time_scale == 1.0 and x > 60.0, "%s: thrown as always (%.0f)" % [case[0], x])
	settings.load_settings()
	# A slime has no attack: walking into him isn't one.
	await _load(GAME)
	var top := _add_block(Vector2(0, -2000), Vector2(900, 16))
	_player().global_position = top + Vector2(0, -1)
	var slime := _add_slime(top + Vector2(20, 0))
	_player().get_node("WindCaster").cast(Vector2.RIGHT)
	await _frames(15)
	_check(not slime.is_helpless() and slime.global_position.x > top.x + 40.0, "a slime is only thrown")


## Maws at these distances from him, all parried by the same wind.
func _parried_group(places: Array) -> Array:
	var made: Array = await _foe("maw", places[0], 0)
	var foes := [made[0]]
	for x: float in places.slice(1):
		var foe: Node2D = load("res://enemies/maw/maw.tscn").instantiate()
		foe.position = made[1] + Vector2(x, 0)
		_level().add_child(foe)
		foes.append(foe)
	await _frames(3)
	for foe in foes:
		_player().parry.start(foe, _player().get_node("WindCaster").current_spell())
	return foes


func _test_parry_group() -> void:
	var foes: Array = await _parried_group([50, -90, 130, 210])
	for i in foes.size():
		await _seconds(1.3)
		_check(_is_slow(), "still slow for number %d" % (i + 1))
		var seen := events.size()
		await _tap_action("attack")
		var last := i == foes.size() - 1
		_check(Engine.time_scale == 1.0 if last else _is_slow(), "%s after attack %d" % ["over" if last else "slow", i + 1])
		_check(await _wait_until(func(): return events.slice(seen).any(func(e): return "critical hit" in e[1]), 70), "attack %d is critical, in about a second at most" % (i + 1))
		_check(events.slice(seen).filter(func(e): return "critical hit" in e[1]).size() == 1, "and only for one")
	_check(foes.all(func(foe): return not is_instance_valid(foe) or foe.is_dead), "all of them")
	# As fast as he can: each shot goes to another one, even before the first lands.
	foes = await _parried_group([70, -100, 160])
	var from := events.size()
	for i in 3:
		await _tap_action("attack")
	_check(Engine.time_scale == 1.0 or root.get_node("Impact")._freezes > 0, "three quick attacks, over")
	await _seconds(1.5)
	_check(events.slice(from).filter(func(e): return "critical hit" in e[1]).size() == 3, "one each")
	# He stops halfway: the others recover.
	foes = await _parried_group([60, -90])
	await _tap_action("attack")
	await _seconds(2.2)
	_check(Engine.time_scale == 1.0 and not foes[1].is_helpless() and not foes[1].is_dead, "it doesn't last forever")
	# Aiming elsewhere, as many attacks as enemies.
	foes = await _parried_group([60, -90])
	var fire := _player().get_node("FireCaster")
	fire.cast(Vector2.UP)
	_check(_is_slow(), "one missed, still slow")
	fire.cast(Vector2.UP)
	_check(Engine.time_scale == 1.0, "two missed, over")
	await _back_to_test_level()


## The bone of `bones` once it is `before` seconds away from him.
func _bone_near(before: float) -> Node2D:
	await _wait_event("bones", "throws a bone")
	await process_frame
	var shot: Node2D = get_nodes_in_group("enemy_projectiles")[0]
	await _wait_until(func(): return shot.strike_in() < before)
	return shot


func _test_parry_bone() -> void:
	var settings := root.get_node("Settings")
	var caster: Node2D
	for kills in [true, false]:
		settings.set_tuning("bones/parry_kills", float(kills))
		settings.set_tuning("bones/parry_critical", 1.0)
		var bones: Node2D = (await _foe("bones", 110, 0))[0]
		var shot := await _bone_near(0.12)
		# A wall and another enemy in the way, and aimed at nothing.
		_add_block(_player().global_position + Vector2(50, -30), Vector2(8, 60))
		var slime := _add_slime(_player().global_position + Vector2(75, 0))
		slime.set_physics_process(false)
		caster = _player().get_node("WindCaster")
		var from := events.size()
		caster.cast(caster.global_position.direction_to(shot.global_position))
		_check(await _wait_event("parry", "Bone parried", 20), "parried")
		_check(_effects("parry_burst") == 1 and _plays("parry"), "seen and heard")
		_check(Engine.time_scale == 1.0 and not bones.is_helpless(), "no slow motion")
		_check(await _wait_event("bones", "critical hit", 60), "critical for who threw it")
		_check(_effects("parry_critical") == 1, "with its burst")
		if kills:
			_check(not is_instance_valid(bones) or bones.is_dead, "it dies")
		else:
			_check(bones.health == 33, "or takes the damage of the bone (%d)" % bones.health)
			_check(await _wait_event("bones", "RECOVER -> ROAM", 400), "and goes on")
		_check(not slime.is_dead and slime.health == slime.max_health, "nobody else is hit")
		_check(_player().health == 100, "nor him")
		await _wait_until(func(): return Engine.time_scale == 1.0)
		_check(not events.slice(from).any(func(e): return "helpless" in e[1]), "never helpless")
	settings.load_settings()
	# Too early, or switched off: sent where the wind goes, as always.
	for case: Array in [["early", 0.4, true], ["switched off", 0.1, false]]:
		settings.set_tuning("wind/parry", float(case[2]))
		await _foe("bones", 110, 0)
		var shot := await _bone_near(case[1])
		caster = _player().get_node("WindCaster")
		var from := events.size()
		caster.cast(caster.global_position.direction_to(shot.global_position), 1.0)
		_check(await _wait_event("bone", "deflected"), "%s: sent back" % case[0])
		_check(not events.slice(from).any(func(e): return e[0] == "parry"), "%s: no parry" % case[0])
	settings.load_settings()
	# Its thrower stopped by the wind just before the throw is only thrown.
	var near: Node2D = (await _foe("bones", 60, 0))[0]
	_check(not await _parry(near, 0.1, 1.0), "the thrower itself isn't parried")


func _test_swap() -> void:
	var settings := root.get_node("Settings")
	for level: String in [TUTORIAL, LEVEL_1, SANDBOX_MOVEMENT]:
		await _start(level)
		await _tap_action("pause")
		_check(current_scene.get_node("PauseMenu").get_node("%SwapButton").is_visible_in_tree(), "in the pause menu of %s" % level)
		await _tap_action("pause")
	await _start(SANDBOX_COMBAT)
	var player := _player()
	var touch := current_scene.get_node("TouchControls")
	var hero: Node2D = player.get_node("AnimatedSprite2D/Hero")
	var fire := player.get_node("FireCaster")
	var wind := player.get_node("WindCaster")
	for swapped: bool in [false, true, false]:
		if swapped != settings.hands_swapped():
			await _tap_action("pause")
			var button: Button = current_scene.get_node("PauseMenu").get_node("%SwapButton")
			_check(button.is_visible_in_tree(), "in the pause menu")
			button.button_pressed = swapped
			_check(button.text == "Swap Hands: %s" % ("On" if swapped else "Off"), button.text)
			await _tap_action("pause")
		await _frames(3)
		_check(fire.current_spell().name == ("FireFlight" if swapped else "FireSpell"), "fire: %s" % fire.current_spell().name)
		_check(wind.current_spell().name == ("WindSlash" if swapped else "WindSpell"), "wind: %s" % wind.current_spell().name)
		_check(touch.get_node("Aim").element == int(swapped) and touch.get_node("Jump").element == int(not swapped), "the touch buttons")
		_check(hero.hands() == ([0, 1] if swapped else [1, 0]), "the hands %s" % [hero.hands()])
		_check(fire.mouse_button == MOUSE_BUTTON_RIGHT and wind.mouse_button == MOUSE_BUTTON_LEFT, "the mouse keeps its elements")
		await _tap_action("attack")
		_check(await _wait_event("spell", "WindSlash" if swapped else "FireSpell"), "F attacks")
		await _tap_action("attack_wind")
		_check(await _wait_event("spell", "FireFlight" if swapped else "WindSpell"), "Space moves")
		await _frames(60)
	settings.load_settings()
	await _back_to_test_level()


## On a floor of his own, with the hands swapped. Returns the middle of it.
func _start_swapped() -> Vector2:
	root.get_node("Settings").set_tuning("hands/swapped", 1.0)
	await _load(GAME)
	var top := _add_block(Vector2(0, -2000), Vector2(900, 16))
	_player().global_position = top + Vector2(0, -1)
	_player().velocity = Vector2.ZERO
	_show_knight()
	await _frames(10)
	return top


func _test_slash() -> void:
	# The two swings, to both sides: who is in front, not behind or too far.
	for side: float in [1.0, -1.0]:
		for swing in 2:
			var top: Vector2 = await _start_swapped()
			var wind := _player().get_node("WindCaster")
			var near := _add_slime(top + Vector2(24 * side, 0))
			var behind := _add_slime(top + Vector2(-24 * side, 0))
			var far := _add_slime(top + Vector2(60 * side, 0))
			await _frames(3)
			_player().health = 1000  # touching them isn't the matter here
			_player().animated_sprite.flip_h = side < 0.0
			for i in swing:
				wind.cast(Vector2.UP)
				await _frames(25)
			wind.press()
			wind.release(Vector2.ZERO)
			await _frames(12)
			_check(near.health == 66, "side %.0f swing %d: in front, %d" % [side, swing, near.health])
			_check(behind.health == 100 and far.health == 100, "side %.0f swing %d: not the others" % [side, swing])
			_check((near.global_position.x - top.x) * side > 25.0, "pushed back (%.0f)" % near.global_position.x)
			_check(_player().global_position.distance_to(top) < 2.0, "he stays where he was")
	# Charged: farther and stronger. A wall protects.
	var top: Vector2 = await _start_swapped()
	var wind := _player().get_node("WindCaster")
	var far := _add_slime(top + Vector2(50, 0))
	var hidden := _add_slime(top + Vector2(-34, 0))
	_add_block(top + Vector2(-20, -20), Vector2(8, 40))
	await _frames(3)
	wind.cast(Vector2.LEFT, 0.5)
	await _frames(40)
	_check(hidden.health == 100, "not through a wall")
	wind.cast(Vector2.RIGHT, 1.0)
	await _frames(12)
	_check(far.health == 10, "charged: farther and stronger (%d)" % far.health)
	# It sends projectiles back.
	var made: Array = await _foe("bones", 120, 0)
	var bones: Node2D = made[0]
	wind = _player().get_node("WindCaster")
	_check(await _wait_until(func(): return get_nodes_in_group("enemy_projectiles").any(func(shot):
		return shot.global_position.distance_to(_player().global_position) < 30.0), 600), "a bone comes")
	wind.cast(Vector2.RIGHT)
	_check(await _wait_event("spell", "wind deflected"), "sent back")
	_check(is_instance_valid(bones) and _player().health == 100, "and he isn't hurt")
	# The sheet has the sizes of the script.
	var arc: Script = load("res://player/wind_slash_arc.gd")
	var height := 0
	for row in arc.REACHES.size():
		height += arc.cell(row).y
	_check(load("res://assets/sprites/wind_slash.png").get_height() == height, "the rows of the sheet")
	root.get_node("Settings").load_settings()


func _test_slash_attackers() -> void:
	for breaks: bool in [false, true]:
		for kind: String in MELEE + ["bones"]:
			for phase: int in [1, 2]:  # WINDUP, ATTACK
				if kind == "bones" and phase == 2:
					continue  # over as soon as the bone leaves
				var foe: Node2D = (await _foe(kind, 60, 0))[0]
				var settings := root.get_node("Settings")
				settings.set_tuning("hands/swapped", 1.0)
				if breaks:
					settings.set_tuning("slash/breaks_attacks", 1.0)
				var player := _player()
				var what := "%s, phase %d, breaks %s" % [kind, phase, breaks]
				player.set("_invulnerable_left", 1000.0)
				_check(await _wait_until(func(): return foe.phase == phase, 600), "%s: attacks" % what)
				var hp: int = foe.health
				player.global_position = foe.global_position + Vector2(-20, 0)
				player.velocity = Vector2.ZERO
				var wind := player.get_node("WindCaster")
				wind._cooldown = 0.0
				wind.cast(wind.global_position.direction_to(foe.global_position + Vector2(0, -6)))
				_check(await _wait_until(func(): return foe.health < hp, 15), "%s: hurt" % what)
				_check(foe.health == hp - 34, "%s: as much as ever (%d)" % [what, foe.health])
				_check((foe.phase in [1, 2] and not foe._stunned and not foe._blown) != breaks, "%s: phase %d after it" % [what, foe.phase])
				if phase == 1 and not breaks:
					_check(await _wait_until(func(): return foe.phase == 2, 60), "%s: and the blow comes" % what)
				settings.load_settings()


func _test_critical_push() -> void:
	var settings := root.get_node("Settings")
	# Places from the one he attacks; he ends up 18 px to the left of it. Behind him, over him, in between and beyond.
	for kind: String in ["slime", "maw", "tar", "wraith", "bones"]:
		for x: float in [-40.0, -26.0, -18.0, -9.0, 0.0, 24.0]:
			var made: Array = await _foe("maw", 60, 0)
			settings.set_tuning("hands/swapped", 1.0)
			var player := _player()
			var target: Node2D = made[0]
			var other: Node2D = load("res://enemies/%s/%s.tscn" % [kind, kind]).instantiate()
			other.position = target.position + Vector2(x, 0)
			_level().add_child(other)
			await _frames(3)
			if kind != "slime":
				other.set_phase(1)  # WINDUP
			var hp: int = other.health
			player.parry.start(target, player.get_node("FireCaster").current_spell())
			player.get_node("WindCaster").press()
			player.get_node("WindCaster").release(Vector2.ZERO)
			await _wait_until(func(): return not player.is_lunging(), 60)
			var what := "%s at %.0f" % [kind, x]
			_check(target.is_dead and other.is_stunned() and (kind == "slime" or not other.is_attacking()), "%s: pushed, its attack over (%.0f px from him)" % [what, other.position.distance_to(player.position)])
			await _frames(45)
			_check(player.health == 100 and other.health == hp, "%s: nobody hurt (%d, %d)" % [what, player.health, other.health])
	# As far behind him as ahead, however near the one he attacks; not farther away or behind a wall.
	for place: Array in [[-50.0, false, true], [50.0, false, true], [-62.0, false, false], [62.0, false, false], [50.0, true, false]]:
		var made: Array = await _foe("maw", 60, 20)
		settings.set_tuning("hands/swapped", 1.0)
		made[0].set_physics_process(false)
		var slime := _add_slime(made[1] + Vector2(42.0 + place[0], 0))
		slime.speed = 0.0
		if place[1]:
			_add_block(made[1] + Vector2(76, -20), Vector2(8, 40))
		await _frames(3)
		_player().parry.start(made[0], _player().get_node("FireCaster").current_spell())
		_player().get_node("WindCaster").press()
		_player().get_node("WindCaster").release(Vector2.ZERO)
		await _wait_until(func(): return not _player().is_lunging(), 60)
		_check(made[0].is_dead and slime.is_stunned() == place[2], "%.0f px from him%s: %s (he is at %.0f)" % [place[0], ", behind a wall" if place[1] else "", "pushed" if place[2] else "not pushed", _player().global_position.x - made[1].x])
	# Nor one he parried too.
	var made: Array = await _foe("maw", 60, 0)
	settings.set_tuning("hands/swapped", 1.0)
	var parried: Node2D = load("res://enemies/maw/maw.tscn").instantiate()
	parried.position = made[1] + Vector2(30, 0)
	_level().add_child(parried)
	await _frames(3)
	var spell: Node = _player().get_node("FireCaster").current_spell()
	for foe: Node2D in [made[0], parried]:
		_player().parry.start(foe, spell)
	var slash := _player().get_node("WindCaster")
	slash.press()
	slash.release(Vector2.ZERO)
	await _wait_until(func(): return not _player().is_lunging(), 60)
	_check([made[0], parried].filter(func(foe): return is_instance_valid(foe) and foe.is_helpless()).size() == 1, "the other one he parried waits for its own")
	settings.load_settings()


## Waits until the blow of `foe` is `before` seconds away, and flies at it.
func _fly_at(foe: Node2D, before := 0.05, charge := 0.0) -> bool:
	var fire := _player().get_node("FireCaster")
	if not await _wait_until(func(): return foe.strike_in() <= before, 500):
		return false
	fire.cast(fire.global_position.direction_to(foe.global_position + Vector2(0, -6)), charge)
	return await _wait_until(func(): return foe.is_helpless(), 20)


func _test_flight_parry() -> void:
	var settings := root.get_node("Settings")
	settings.set_tuning("hands/swapped", 1.0)
	settings.set_tuning("flight/untouchable", 0.0)  # the parry protects by itself
	# The slash never does, whatever the moment.
	for before: float in [0.02, 0.05, 0.1]:
		var maw: Node2D = (await _foe("maw", 60, 0))[0]
		_check(not await _parry(maw, before), "no parry with the attack, %.2f s before" % before)
	for kind: String in MELEE:
		var foe: Node2D = (await _foe(kind, 60, 0))[0]
		var hp: int = foe.health
		_check(await _fly_at(foe), "%s: parried by the flames" % kind)
		var player := _player()
		_check(_is_slow() and foe.health == hp and player.health == 100, "%s: slow motion, nobody hurt" % kind)
		_check(player.is_flying() and _effects("parry_burst_fire") == 1, "%s: he flies on, with the burst of the fire" % kind)
		player.take_damage(20)
		var from := player.global_position
		await _wait_until(func(): return not player.is_flying(), 120)
		_check(player.health == 100 and player.global_position.distance_to(from) > 40.0, "%s: to the end, and nothing hurts him (%d hp, %.0f px)" % [kind, player.health, player.global_position.distance_to(from)])
		_check(_is_slow() and foe.is_helpless(), "%s: with time left to attack" % kind)
		# Farther, behind a wall and looking away: the wind takes him there.
		player.global_position = foe.global_position + Vector2(-90, -1)
		player.velocity = Vector2.ZERO
		var other := _add_slime(player.global_position.lerp(foe.global_position, 0.5))
		other.set_physics_process(false)
		player.animated_sprite.flip_h = true
		await _seconds(0.1)
		_check(foe.health == hp, "%s: the flight isn't the attack" % kind)
		var wind := player.get_node("WindCaster")
		wind.press()
		wind.release(Vector2.ZERO)
		_check(player.is_lunging() and not wind.cast(Vector2.LEFT), "%s: dashes" % kind)
		_check(await _wait_event(kind, "critical hit", 30), "%s: critical" % kind)
		_check(_effects("parry_critical_wind") == 1 and _effects("parry_critical") == 0 and _effects("wind_dash") > 1, "%s: with the effects of the wind" % kind)
		_check(not player.is_lunging() and player.health == 100, "%s: unhurt" % kind)
		_check(not is_instance_valid(foe) or foe.is_dead and absf(foe.global_position.x - player.global_position.x) < 30.0, "%s: right beside it" % kind)
		_check(await _wait_until(func(): return player.is_on_floor() and Engine.time_scale == 1.0), "%s: back to normal" % kind)
	# The time to attack counts from the parry, whatever is left of the flight.
	for charge: float in [0.0, 1.0]:
		var target: Node2D = (await _foe("maw", 60, 0))[0]
		_check(await _fly_at(target, 0.05, charge), "parried, charge %.0f" % charge)
		var frames := 0
		var flying := 0
		while target.is_helpless() and frames < 300:
			await _frames(1)
			frames += 1
			flying += int(_player().is_flying())
		print("      charge %.0f: %.2f s to attack, %.2f of them flying" % [charge, frames / 60.0, flying / 60.0])
		_check(absf(frames / 60.0 - 1.5) < 0.1 and not _is_slow(), "1.5 s from the parry, charge %.0f (%.2f)" % [charge, frames / 60.0])
		await _wait_until(func(): return not _player().is_flying(), 200)
		_check(_player().health == 100, "unhurt to the end, charge %.0f" % charge)
	# Several, one dash for each.
	var made: Array = await _foe("maw", 60, 0)
	var foes: Array = [made[0]]
	var scene: PackedScene = load("res://enemies/maw/maw.tscn")
	for x: float in [-80.0, 130.0]:
		var foe: Node2D = scene.instantiate()
		foe.position = made[1] + Vector2(x, 0)
		_level().add_child(foe)
		foes.append(foe)
	await _frames(3)
	for foe in foes:
		_player().parry.start(foe, _player().get_node("FireCaster").current_spell())
	for i in 3:
		_check(_is_slow(), "slow until the last (%d)" % i)
		_player().get_node("WindCaster").press()
		_player().get_node("WindCaster").release(Vector2.ZERO)
		await _seconds(0.5)
		_check(foes.filter(func(foe): return not is_instance_valid(foe) or foe.is_dead).size() == i + 1, "one each (%d)" % i)
	# Aimed by hand, he stays.
	var maw: Node2D = (await _foe("maw", 60, 0))[0]
	await _fly_at(maw)
	_player().get_node("WindCaster").cast(Vector2.UP)
	_check(not _player().is_lunging(), "aiming wins")
	# At the edge of a wall, he ends up where he fits.
	made = await _foe("maw", 60, 0)
	maw = made[0]
	maw.set_physics_process(false)
	_add_block(made[1] + Vector2(40, -20), Vector2(16, 40))
	await _frames(3)
	_player().parry.start(maw, _player().get_node("FireCaster").current_spell())
	_player().get_node("WindCaster").release(Vector2.ZERO)
	await _tap_action("attack")
	await _seconds(0.3)
	_check(_player().global_position.x > made[1].x + 54.0 and not _player().test_move(_player().global_transform, Vector2.ZERO), "past the wall, not in it (%.0f)" % (_player().global_position.x - made[1].x))
	# Too early or switched off: he is hurt.
	for off: bool in [false, true]:
		settings.set_tuning("wind/parry", float(not off))
		maw = (await _foe("maw", 60, 0))[0]
		_check(not await _fly_at(maw, 0.05 if off else 0.5), "no parry")
		_check(await _wait_until(func(): return _player().health < 100, 60), "hurt")
	settings.load_settings()
	# A bone goes back, and he flies on.
	settings.set_tuning("hands/swapped", 1.0)
	settings.set_tuning("flight/untouchable", 0.0)
	var bones: Node2D = (await _foe("bones", 110, 0))[0]
	var shot := await _bone_near(0.08)
	var fire := _player().get_node("FireCaster")
	fire.cast(fire.global_position.direction_to(shot.global_position), 1.0)
	_check(await _wait_event("parry", "Bone parried", 20), "the bone is parried")
	_check(Engine.time_scale == 1.0 and _player().is_flying(), "without slow motion")
	_player().take_damage(20)
	_check(_player().health == 100 and _player().is_flying(), "and protected too")
	_check(await _wait_event("bones", "critical hit", 60) and is_instance_valid(_player()), "critical for who threw it")
	settings.load_settings()


## A perfect dodge: whatever the way he flies, if the blow lands on a point of it in time.
func _test_flight_dodge() -> void:
	var settings := root.get_node("Settings")
	settings.set_tuning("hands/swapped", 1.0)
	var ways := {away = Vector2.LEFT, up = Vector2.UP, back = Vector2(-1, -1).normalized()}
	for kind: String in MELEE:
		for way: String in ways:
			for before: float in [0.03, 0.12, 0.3]:
				var foe: Node2D = (await _foe(kind, 60, 0))[0]
				var fire := _player().get_node("FireCaster")
				_check(await _wait_until(func(): return foe.strike_in() <= before, 500), "%s attacks" % kind)
				fire.cast(ways[way])
				var frames := 0
				while not foe.is_helpless() and frames < 14:
					await _frames(1)
					frames += 1
				var met: bool = foe.is_helpless()
				if met:
					print("      %s, %s, %.2f s before: parried after %.2f s" % [kind, way, before, frames / 60.0])
					# A tar comes down through the way up.
					_check(frames / 60.0 <= 0.17 and (before < 0.1 or frames / 60.0 > 0.06 or kind == "tar" and way == "up"), "%s, %s: when the blow lands (%.2f s)" % [kind, way, frames / 60.0])
				_check(met == (before < 0.15), "%s, %s, %.2f s before: %s" % [kind, way, before, "parried" if met else "not parried"])
				_check(_player().health == 100, "%s, %s: unhurt" % [kind, way])
				if met:
					_player().get_node("WindCaster").press()
					_player().get_node("WindCaster").release(Vector2.ZERO)
					_check(await _wait_until(func(): return not is_instance_valid(foe) or foe.is_dead, 60), "%s, %s: and the critical hit" % [kind, way])
	# The bone too.
	for before: float in [0.03, 0.12, 0.3]:
		var bones: Node2D = (await _foe("bones", 110, 0))[0]
		await _bone_near(before)
		_player().get_node("FireCaster").cast(Vector2.LEFT)
		var met := await _wait_event("parry", "Bone parried", 12)
		_check(met == (before < 0.15), "bone, %.2f s before: %s" % [before, "parried" if met else "not parried"])
		_check(is_instance_valid(bones), "bones")
	# Not an attack that goes somewhere else, or on the other side of a wall.
	for walled: bool in [false, true]:
		var made: Array = await _foe("maw", 60, 0)
		var maw: Node2D = made[0]
		await _wait_until(func(): return maw.strike_in() <= 0.05, 500)
		if walled:
			_add_block(Vector2(maw.global_position.x - 18.0, made[1].y - 20), Vector2(16, 40))
			_player().global_position.x = maw.global_position.x - 36.0
		else:
			_player().global_position.x = maw.global_position.x + 30.0
		await _frames(2)
		_player().get_node("FireCaster").cast(Vector2.LEFT if walled else Vector2.RIGHT)
		_check(not await _wait_until(func(): return maw.is_helpless(), 12), "not %s" % ("through a wall" if walled else "behind its back"))
	settings.load_settings()


func _test_flight() -> void:
	var top: Vector2 = await _start_swapped()
	var player := _player()
	var fire := player.get_node("FireCaster")
	# A tap: as high as a jump. Once until he lands.
	var highest := {}
	for charge: float in [0.0, 1.0]:
		await _wait_until(func(): return player.is_on_floor() and fire._cooldown <= 0.0)
		await _frames(3)
		fire.cast(fire.cast_direction(), charge)
		await _frames(3)
		_check(player.is_flying() and player.velocity.is_equal_approx(Vector2(0, -300)), "flies up %s" % player.velocity)
		await _wait_until(func(): return not player.is_flying())
		fire._cooldown = 0.0
		_check(not fire.cast(Vector2.UP) and fire.cooldown_left() == 1.0, "not again in the air, and the button shows it")
		await _wait_until(func(): return player.velocity.y >= 0.0)
		highest[charge] = top.y - player.global_position.y
	print("  tap %.0f px high, charged %.0f px" % [highest[0.0], highest[1.0]])
	_check(highest[0.0] >= 49.0 and highest[1.0] > 1.5 * highest[0.0], "high enough %s" % highest)
	await _wait_until(func(): return player.is_on_floor() and fire._cooldown <= 0.0)
	# Running, it leans that way, as far as a jump.
	player.global_position = top + Vector2(-300, 0)
	_bot_move(1.0)
	await _frames(30)
	var from := player.global_position.x
	fire.cast(fire.cast_direction())
	await _frames(5)
	await _wait_until(func(): return player.is_on_floor())
	_bot_move(0.0)
	print("  running tap %.0f px far" % (player.global_position.x - from))
	_check(player.global_position.x - from >= 96.0, "as far as a jump")
	# Through the enemies: they burn once each. Without the protection they hurt him, which ends it.
	for protected: bool in [true, false]:
		if not protected:
			root.get_node("Settings").set_tuning("flight/untouchable", 0.0)
		top = await _start_swapped()
		player = _player()
		fire = player.get_node("FireCaster")
		var slimes := [_add_slime(top + Vector2(40, 0)), _add_slime(top + Vector2(60, 0))]
		await _frames(3)
		fire.cast(Vector2.RIGHT, 1.0)
		await _frames(2)
		_check(player.get_node("AnimatedSprite2D/Hero").hands() == [0, 0], "both hands on fire")
		await _wait_until(func(): return not player.is_flying())
		if protected:
			await _frames(5)
			_check(player.health == 100 and player.global_position.x > top.x + 100.0, "through them unhurt (%d hp)" % player.health)
			_check(slimes.all(func(slime): return slime.health == 75), "burned once")
		else:
			_check(slimes[0].health == 75 and player.health == 85, "burns it and is hurt (%d, %d)" % [slimes[0].health, player.health])
	root.get_node("Settings").load_settings()


func _test_flight_preview() -> void:
	var start: Vector2 = await _start_swapped()
	var player := _player()
	var fire := player.get_node("FireCaster")
	_add_block(start + Vector2(130, -40), Vector2(16, 80))  # a wall
	_add_block(start + Vector2(-110, -66), Vector2(60, 16))  # a ceiling
	var worst := 0.0
	for x: float in [0.0, -60.0, 95.0]:
		for degrees: float in [270, 300, 330, 0, 180, 225, 45]:
			for charged: bool in [false, true]:
				for run: float in [0.0, 1.0]:
					_bot_move(0.0)
					player.global_position = start + Vector2(x, 0)
					player.velocity = Vector2.ZERO
					fire._cooldown = 0.0
					await _frames(12)
					_press_vector("wind_aim", Vector2.from_angle(deg_to_rad(degrees)))
					await _frames(2)
					if charged:
						fire._hold_time = 5.0
					_bot_move(run)
					await _frames(2)
					var flight: PackedVector2Array = player.predict_flight(fire._line_recoil, fire._flight_time)
					var recoil: Vector2 = fire._line_recoil
					var time: float = fire._flight_time
					fire.cancel()
					_press_vector("wind_aim", Vector2.ZERO)
					_check(flight.size() > 10 and time > 0.0, "shown")
					player.fly(recoil, time, 0.0)
					var off := 0.0
					for i in range(1, flight.size()):
						await process_frame
						off = maxf(off, player.global_position.distance_to(flight[i]))
					_check(off < 2.0, "x %.0f, %.0f degrees, charged %s, run %.0f: off by %.1f px" % [x, degrees, charged, run, off])
					worst = maxf(worst, off)
	_bot_move(0.0)
	print("  off by %.1f px at most" % worst)
	root.get_node("Settings").load_settings()


func _test_flight_thin() -> void:
	var start: Vector2 = await _start_swapped()
	var player := _player()
	var fire := player.get_node("FireCaster")
	# Side by side in rows, so he also meets the places where two of them touch; 32, 64 and 96 px up.
	for row in 3:
		for i in 9:
			_add_thin(start + Vector2(-128 + 32 * i, -28 - 32 * row))
	var worst := 0.0
	for height: float in [96.0, 64.0, 130.0]:
		for x: float in [0.0, 7.0, 15.0]:
			for degrees: float in [90, 60, 135, 30]:
				for charged: bool in [false, true]:
					player.global_position = start + Vector2(x, -height - 1)
					player.velocity = Vector2.ZERO
					fire._cooldown = 0.0
					await _frames(6 if height < 100.0 else 1)
					player._can_fly = true
					var way := Vector2.from_angle(deg_to_rad(degrees))
					var from := player.global_position
					var time: float = 0.45 if charged else 0.25
					var flight: PackedVector2Array = player.predict_flight(way * 300.0, time)
					player.fly(way * 300.0, time, 0.0)
					var off := 0.0
					for i in range(1, flight.size()):
						await process_frame
						off = maxf(off, player.global_position.distance_to(flight[i]))
					var what := "%.0f up, x %.0f, %.0f degrees, charged %s" % [height, x, degrees, charged]
					_check(off < 2.0, "%s: off the preview by %.1f px" % [what, off])
					worst = maxf(worst, off)
					var down := minf(way.y * 300.0 * (time - 0.05), height)
					_check(player.global_position.y - from.y >= down - 1.0, "%s: only %.0f px down" % [what, player.global_position.y - from.y])
					_check(player.is_on_floor() and player.global_position.y < start.y + 1.0, "%s: lands" % what)
					_check(player.get_collision_exceptions().is_empty() and player._drop._pieces.is_empty(), "%s: thin platforms hold him again" % what)
	print("  off the preview by %.1f px at most" % worst)
	# The button, with the stick of the aim straight down.
	player.global_position = start + Vector2(0, -97)
	player.velocity = Vector2.ZERO
	await _frames(10)
	fire._cooldown = 0.0
	_check(fire.cast(Vector2.DOWN), "cast")
	await _wait_until(func(): return not player.is_flying())
	await _wait_until(func(): return player.is_on_floor())
	_check(player.global_position.y > start.y - 40.0, "through two of them (%.0f)" % (start.y - player.global_position.y))
	# Every thin platform of the game, above all where there are walls and solid ground around.
	for path: String in [SANDBOX_COMBAT, LEVEL_1, LEVEL_2, LEVEL_3, LEVEL_4, TUTORIAL]:
		await _start(path)
		for spawner in get_nodes_in_group("enemy_spawner"):
			spawner.process_mode = Node.PROCESS_MODE_DISABLED
		var spots: Array[Vector2] = []
		if path == SANDBOX_COMBAT:
			var bridges: TileMapLayer = _level().get_node("Tiles/Bridges")
			for cell in bridges.get_used_cells():
				for x in range(-8, 8, 2):
					spots.append(bridges.to_global(bridges.map_to_local(cell)) + Vector2(x + 0.4, -6))
		for block in _level().find_children("*", "StaticBody2D", true, false):
			if block.scene_file_path.ends_with("one_way_platform.tscn"):
				for x in range(-14, 15, 4):
					spots.append(block.global_position + Vector2(x, -4))
		var held := await _held_at(spots, true)
		_check(not spots.is_empty() and held.is_empty(), "%s: held at %s" % [path, held])
	root.get_node("Settings").load_settings()
	await _back_to_test_level()


func _test_flight_walls() -> void:
	var settings := root.get_node("Settings")
	settings.set_tuning("hands/swapped", 1.0)
	await _start(SANDBOX_MOVEMENT)
	var player := _player()
	var fire := player.get_node("FireCaster")
	player.global_position = Vector2(-8.5 * 16, -2)
	await _wait_until(func(): return player.is_on_floor())
	var top := -14 * 16.0
	var side := 1.0
	fire.cast(fire.cast_direction())
	# A tap as soon as the button is ready, holding on to each wall meanwhile.
	for i in 30:
		_bot_move(side)
		await _frames(6)
		await _wait_until(func(): return player.global_position.y < top or player.slide_side() and fire.cooldown_left() == 0.0, 120)
		if player.global_position.y < top or player.is_on_floor():
			break
		side = -player.slide_side()
		fire.cast(fire.cast_direction())
	_check(player.global_position.y < top, "above the walls (%s)" % player.global_position.round())
	_bot_move(0.0)
	# Straight up a single wall: only once.
	var start: Vector2 = await _start_swapped()
	_add_block(start + Vector2(40, -200), Vector2(16, 400))
	player = _player()
	fire = player.get_node("FireCaster")
	player.global_position = start + Vector2(25, -100)
	_bot_move(1.0)
	await _wait_until(func(): return player.slide_side() == 1.0)
	_check(fire.cast(Vector2.UP), "once")
	await _wait_until(func(): return not player.is_flying())
	await _wait_until(func(): return player.slide_side() == 1.0)
	fire._cooldown = 0.0
	_check(not player.can_fly(), "not again from the same wall")
	_bot_move(0.0)
	settings.load_settings()
	await _back_to_test_level()


func _test_infinite_health() -> void:
	await _start(SANDBOX_COMBAT)
	var player := _player()
	player.take_damage(40)
	_check(player.health == 60, "off by default")
	var menu := current_scene.get_node("PauseMenu")
	await _tap_action("pause")
	var button: Button = menu.get_node("%InfiniteHealthButton")
	_check(button.is_visible_in_tree() and button.text == "Infinite Health: Off", "in the pause menu")
	button.button_pressed = true
	_check(button.text == "Infinite Health: On" and player.health == 100, "on, and healed")
	await _tap_action("pause")
	await _wait_until(func(): return not player.is_invulnerable(), 300)
	player.take_damage(999)
	_check(player.health == 100 and player.player_state == player.PlayerState.DAMAGE, "hit, but no health lost")
	# Elsewhere it does nothing.
	await _back_to_test_level()
	_player().take_damage(20)
	_check(_player().health == 80, "not in a level")
	await _tap_action("pause")
	_check(not current_scene.get_node("PauseMenu").get_node("%InfiniteHealthButton").is_visible_in_tree(), "nor in its menu")
	await _tap_action("pause")
	await _start(SANDBOX_COMBAT)
	await _tap_action("pause")
	button = current_scene.get_node("PauseMenu").get_node("%InfiniteHealthButton")
	_check(button.button_pressed, "still on when he comes back")
	button.button_pressed = false
	await _tap_action("pause")
	_player().take_damage(20)
	_check(_player().health == 80, "off again")
	await _back_to_test_level()


func _test_sandbox_movement() -> void:
	game_state.start_level(SANDBOX_MOVEMENT)
	_check(await _wait_event("scene", "game.tscn"), "game scene loaded")
	await _frames(2)
	var player := _player()
	_check(get_nodes_in_group("enemies").is_empty(), "no enemies")
	_check(_level().find_children("*", "Area2D", true, false).is_empty(), "nothing that hurts")
	# Safe ground under the whole level, and walls at both ends.
	var missing := 0
	for x in range(-16 * 16 + 8, 236 * 16, 16):
		if _ray(Vector2(x, 24), Vector2(x, 8)).is_empty() and _ray(Vector2(x, -4), Vector2(x, 8)).is_empty():
			missing += 1
	_check(missing == 0, "ground everywhere (%d holes)" % missing)
	for end: Array in [[-16 * 16 + 20.0, "move_left"], [236.0 * 16 - 20.0, "move_right"]]:
		player.global_position = Vector2(end[0], -2)
		Input.action_press(end[1])
		await _frames(40)
		Input.action_release(end[1])
		_check(player.global_position.x > -16 * 16 and player.global_position.x < 236 * 16, "wall at %s" % end[1])
	# A fall from the highest platform.
	player.global_position = Vector2(122.5 * 16, -200)
	await _frames(5)
	_check(await _wait_until(func(): return player.is_on_floor()), "lands")
	_check(player.health == player.stats.max_health and absf(player.global_position.y) < 1.0, "unhurt on the floor")
	# Gaps of 5 tiles are possible, 7 are not (numbered in the level).
	for gap: Array in [[39, 44, true], [56, 63, false]]:
		player.global_position = Vector2(gap[0] * 16 - 40, -33)
		await _frames(4)
		Input.action_press("move_right")
		await _wait_until(func(): return player.global_position.x > gap[0] * 16 - 3)
		Input.action_press("jump")
		await _wait_until(func(): return not player.is_on_floor())
		await _wait_until(func(): return player.is_on_floor())
		Input.action_release("jump")
		Input.action_release("move_right")
		_check((player.global_position.y < -30.0) == gap[2], "gap of %d tiles %s" % [
			gap[1] - gap[0], "crossed" if gap[2] else "too far"])
		await _frames(10)
	await _back_to_test_level()


## From one wall to the other: the stick toward a wall and quick wind at it, aimed
## 60 degrees down, three times a second.
func _test_wind_climb() -> void:
	await _start(SANDBOX_MOVEMENT)
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	player.global_position = Vector2(-8.5 * 16, -2)
	_check(await _wait_until(func(): return player.is_on_floor()), "on the floor, between the walls")
	caster.cast(Vector2.DOWN)
	var side := 1.0
	var top := -14 * 16.0
	for i in 20:
		_bot_move(side)
		await _frames(20)
		if player.global_position.y < top:
			break
		caster.cast(Vector2(side, 0.0).rotated(deg_to_rad(60.0) * side))
		side = -side
	_check(player.global_position.y < top, "above the walls (%s)" % player.global_position.round())
	await _wait_until(func(): return player.is_on_floor())
	_bot_move(0.0)
	_check(absf(player.global_position.y - top) < 1.0, "lands on top of one (%s)" % player.global_position.round())
	# Down again on either side, never shut in.
	for x: float in [-14.0, -8.5]:
		player.global_position = Vector2(x * 16, -2)
		_bot_move(1.0)
		_check(await _wait_until(func(): return player.global_position.x > -4 * 16), "walks out under the walls from %.1f" % x)
		_bot_move(0.0)
	await _back_to_test_level()


## Only the stick and taps on the button, each one a while after he gets to the wall.
func _test_wind_climb_taps() -> void:
	for late: int in [1, 6, 13]:
		await _start(SANDBOX_MOVEMENT)
		var player := _player()
		var caster: Node2D = player.get_node("WindCaster")
		player.global_position = Vector2(-8.5 * 16, -2)
		await _wait_until(func(): return player.is_on_floor())
		var side := 1.0
		var top := -14 * 16.0
		caster.press()
		caster.release(Vector2.ZERO)
		for i in 20:
			_bot_move(side)
			await _frames(9)
			await _wait_until(func(): return player.global_position.y < top or absf(caster._default_dir().x) > 0.1, 60)
			await _frames(late)
			if player.global_position.y < top or player.is_on_floor():
				break
			caster.press()
			caster.release(Vector2.ZERO)
			side = -side
		_check(player.global_position.y < top, "above the walls, %d frames late (%s)" % [late, player.global_position.round()])
		_bot_move(0.0)
	await _back_to_test_level()


## Steering to nowhere, he slides from the top of the fall to the ground.
func _test_wall_slide() -> void:
	await _load(GAME)
	var player := _player()
	var hero: Node2D = player.get_node("AnimatedSprite2D/Hero")
	var floor_top := _add_block(Vector2(0, -2000), Vector2(400, 16))
	_add_block(Vector2(116, -2160), Vector2(32, 240))  # on his right, from x = 100, and with its end 32 px over the floor
	_add_block(Vector2(-116, -2160), Vector2(32, 240))  # on his left, up to x = -100
	_add_block(Vector2(-30, -2160), Vector2(30, 8))  # thin, as a platform: its side is not a wall
	var speed: float = player.stats.wall_slide_speed
	# x, speed, steering, the side he slides on
	for case: Array in [
			[94.0, Vector2.ZERO, 0.0, 1.0], [91.0, Vector2.ZERO, 0.0, 1.0], [91.0, Vector2.ZERO, 1.0, 1.0],
			[-91.0, Vector2.ZERO, 0.0, -1.0], [94.0, Vector2(0, 340), 0.0, 1.0], [94.0, Vector2(0, -150), 0.0, 1.0],
			[86.0, Vector2.ZERO, 0.0, 0.0], [92.0, Vector2.ZERO, -1.0, 0.0], [93.0, Vector2(-150, 0), 0.0, 0.0],
			[-8.0, Vector2.ZERO, 0.0, 0.0]]:
		_bot_move(case[2])
		player.global_position = Vector2(case[0], floor_top.y - 200.0 + (40.0 if case[0] == -8.0 else 0.0))
		player.velocity = case[1]
		player._slide = 0.0  # not going on from the case before
		var rising := false
		for i in 60:
			await physics_frame
			rising = rising or (player.velocity.y < 0.0 and player.slide_side() != 0.0)
			if player.slide_side():
				break
		_check(not rising and player.slide_side() == case[3], "%s: slides on %s" % [case, player.slide_side()])
		if case[3]:
			await _frames(12)
			var least: float = speed if case[2] == 0.0 else player.stats.wall_slide_hold_speed
			_check(player.velocity.y > least - 0.1 and player.velocity.y < least + 0.1,
				"%s: at the speed of the slide (%.0f px/s)" % [case, player.velocity.y])
			_check(absf(player.global_position.x) > 93.5, "%s: against the wall (x=%.1f)" % [case, player.global_position.x])
			_check(hero.pose() == "slide" and hero.side() == -case[3], "%s: with his back to it (%s, %s)" % [case, hero.pose(), hero.side()])
	await _wall_slide_fire(player, hero, floor_top)
	# With acceleration (Developer menu), faster and faster up to the top speed.
	root.get_node("Settings").set_tuning("wall_slide_acceleration", 100.0)
	_bot_move(0.0)
	var long_wall := _add_block(Vector2(516, -2900), Vector2(32, 1800))  # from x = 500
	player.global_position = Vector2(494.0, long_wall.y + 100.0)
	player.velocity = Vector2.ZERO
	var before := 0.0
	var grew := true
	await _wait_until(func(): return player.slide_side() == 1.0)
	await _frames(8)
	for i in 150:
		await physics_frame
		grew = grew and player.velocity.y >= before
		before = player.velocity.y
		if i == 40:
			_check(before > speed + 40.0 and before < player.stats.wall_slide_max_speed * 0.75, "little by little (%.0f px/s)" % before)
	_check(grew and is_equal_approx(before, player.stats.wall_slide_max_speed), "up to the top speed (%.0f px/s)" % before)
	_check(before < player.stats.max_fall_speed, "slower than a fall")
	# Steering at the wall slows him down, and he speeds up again when it stops.
	_bot_move(1.0)
	await _frames(10)
	_check(player.velocity.y < before - 50.0 and player.velocity.y > player.stats.wall_slide_hold_speed, "holding on, he slows down (%.0f px/s)" % player.velocity.y)
	await _frames(30)
	_check(player.slide_side() == 1.0 and is_equal_approx(player.velocity.y, player.stats.wall_slide_hold_speed), "to the held speed (%.0f px/s)" % player.velocity.y)
	_bot_move(0.0)
	await _frames(30)
	_check(is_equal_approx(player.velocity.y, before), "and letting go gives him his speed back (%.0f px/s)" % player.velocity.y)
	# Even if he was holding on from the start.
	_bot_move(1.0)
	player.global_position = Vector2(494.0, long_wall.y + 100.0)
	player.velocity = Vector2.ZERO
	player._slide = 0.0
	await _frames(60)
	_check(is_equal_approx(player.velocity.y, player.stats.wall_slide_hold_speed), "holding on from the start (%.0f px/s)" % player.velocity.y)
	_bot_move(0.0)
	await _frames(20)
	_check(player.velocity.y > speed + 80.0, "then the speed of someone who never did (%.0f px/s)" % player.velocity.y)
	root.get_node("Settings").reset_tuning(["wall_slide_acceleration"] as Array[String])
	# Letting go: steering away, and the end of the wall.
	_bot_move(0.0)
	player.global_position = Vector2(94.0, floor_top.y - 200.0)
	player.velocity = Vector2.ZERO
	await _frames(20)
	_bot_move(-1.0)
	await _frames(12)
	_check(player.slide_side() == 0.0 and player.velocity.y > speed + 60.0 and player.global_position.x < 90.0, "steering away he falls")
	_bot_move(0.0)
	player.global_position = Vector2(94.0, floor_top.y - 60.0)
	player.velocity = Vector2.ZERO
	await _frames(10)
	_check(player.slide_side() == 1.0, "slides near the end of the wall")
	_check(await _wait_until(func(): return player.slide_side() == 0.0) and not player.is_on_floor(), "and falls from it")
	# A step no taller than him doesn't hold him, nor a jump beside it.
	await _wait_until(func(): return player.is_on_floor())
	_add_block(floor_top + Vector2(40, -8), Vector2(16, 16))
	player.global_position = floor_top + Vector2(25.9, -40)
	player.velocity = Vector2.ZERO
	var held := false
	for i in 40:
		await physics_frame
		held = held or player.slide_side() != 0.0
	_check(player.is_on_floor() and not held, "not by a low step")
	# Hurt, he falls as always.
	player.global_position = Vector2(94.0, floor_top.y - 200.0)
	player.velocity = Vector2.ZERO
	await _frames(10)
	player.take_damage(20)
	await _frames(2)
	_check(player.slide_side() == 0.0, "a hit takes him off the wall")
	await _wait_until(func(): return player.can_act() and player.is_on_floor())
	# Off in the Developer menu.
	root.get_node("Settings").set_tuning("wall_slide_distance", 0.0)
	player.global_position = Vector2(94.0, floor_top.y - 200.0)
	player.velocity = Vector2.ZERO
	await _frames(20)
	_check(player.slide_side() == 0.0 and player.velocity.y > speed * 2.0, "distance 0: no slide")
	root.get_node("Settings").reset_tuning(["wall_slide_distance"] as Array[String])


## The fire that isn't aimed goes away from the wall he slides down, even while he steers at
## it; aimed at the wall, it goes there and he keeps his back to it.
func _wall_slide_fire(player: CharacterBody2D, hero: Node2D, floor_top: Vector2) -> void:
	var fire: Node2D = player.get_node("FireCaster")
	var wind: Node2D = player.get_node("WindCaster")
	for side: float in [1.0, -1.0]:
		for steering: float in [0.0, side]:
			for held in [1, 40]:
				_bot_move(steering)
				player.global_position = Vector2(94.0 * side, floor_top.y - 200.0)
				player.velocity = Vector2.ZERO
				player._slide = 0.0
				await _wait_until(func(): return player.slide_side() == side)
				await _frames(3)
				fire._cooldown = 0.0
				fire.press()
				await _frames(held)
				_check(held == 1 or hero.pose() == "charge_slide" and hero.side() == -side, "charging: %s, %s" % [hero.pose(), hero.side()])
				_check(hero.hands() == [1, 0], "the hand on the wall keeps the wind, the other one has the fire: %s" % [hero.hands()])
				fire.release(Vector2.ZERO)
				_check(await _wait_event("spell", "cast dir (%.2f, 0.00)" % -side), "wall on %s, steering %s, held %d: fire goes away from it" % [side, steering, held])
				await _frames(2)
				_check(player.slide_side() == side and hero.pose() == "front_slide" and hero.side() == -side, "and so does he (%s)" % hero.pose())
				_check(hero.hands() == [1, 0], "casting too: %s" % [hero.hands()])
				_check(held == 1 or hero.grip() == (1.0 if steering else 0.0), "the wind holds him harder when he brakes (%.1f)" % hero.grip())
				await _frames(20)
	_bot_move(0.0)
	for caster: Node2D in [fire, wind]:
		player.global_position = Vector2(94.0, floor_top.y - 200.0)
		player.velocity = Vector2.ZERO
		await _wait_until(func(): return player.slide_side() == 1.0)
		await _frames(3)
		caster._cooldown = 0.0
		caster.press()
		caster.release(Vector2(1.0, 1.0))
		_check(await _wait_event("spell", "cast dir (0.71, 0.71)"), "%s aimed at the wall goes there" % caster.name)
		await _frames(1)
		# The free hand throws the fire; the wind throws him off, so it comes from its own.
		var pose := "down_back_slide" if caster == fire else "wind_down_back_"
		_check(hero.side() == -1.0 and hero.pose().begins_with(pose), "his back still to it (%s, %s)" % [hero.pose(), hero.side()])
		await _frames(30)


## As _test_wind_climb_taps(), but each tap up to 0.35 s after he gets to the wall, or up
## to a second if he keeps steering at it.
func _test_wall_slide_climb() -> void:
	for case: Array in [[18, false], [22, false], [30, true], [60, true]]:
		var late: int = case[0]
		await _start(SANDBOX_MOVEMENT)
		var player := _player()
		var caster: Node2D = player.get_node("WindCaster")
		player.global_position = Vector2(-7.5 * 16, -5 * 16)
		player.velocity = Vector2.ZERO
		var side := 1.0
		var top := -11 * 16.0  # near the end of the walls
		for i in 40:
			_bot_move(side)
			await _wait_until(func(): return absf(caster._default_dir().x) > 0.1, 60)
			if not case[1]:
				await _wait_until(func(): return player.is_on_wall(), 30)
				_bot_move(0.0)
			await _frames(late)
			if player.global_position.y < top or player.is_on_floor():
				break
			caster.press()
			caster.release(Vector2.ZERO)
			side = -side
			await _frames(9)
		_check(player.global_position.y < top, "climbs, %d frames late, holding on: %s (%s)" % [late, case[1], player.global_position.round()])
		_bot_move(0.0)
	await _back_to_test_level()


func _test_wind_wall_aim() -> void:
	await _load(GAME)
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var floor_top := _add_block(Vector2(0, -2000), Vector2(400, 16))
	_add_block(Vector2(116, -2100), Vector2(32, 160))  # its left side at x = 100, down to 12 px over the floor
	var at_wall := Vector2.from_angle(deg_to_rad(60.0))
	# Gap to the wall, height over the floor, where it goes.
	for case: Array in [[0.0, 60.0, at_wall], [8.0, 60.0, at_wall], [20.0, 60.0, Vector2.DOWN], [2.0, 0.0, Vector2.DOWN], [2.0, 10.0, Vector2.DOWN]]:
		player.global_position = Vector2(100 - 6 - 0.1 - case[0], floor_top.y - case[1] - 0.1)
		player.velocity = Vector2.ZERO
		await _frames(4 if case[1] else 20)
		if case[1]:
			player._reset_jump()  # moved off the floor, not walked: no coyote time
		var from := player.global_position
		caster.press()
		caster.release(Vector2.ZERO)
		_check(await _wait_event("spell", "cast dir (%.2f, %.2f)" % [case[2].x, case[2].y]), "%s: from %s" % [case, from.round()])
		await _frames(2)
		if case[2] == at_wall:
			_check(player.velocity.x < -60.0 and player.velocity.y < -180.0, "%s: thrown up and away (%s)" % [case, player.velocity.round()])
		await _frames(20)
	# Aiming always wins, and holding shows where it would go.
	player.global_position = Vector2(93.0, floor_top.y - 60.0)
	player.velocity = Vector2.ZERO
	await _frames(2)
	caster.press()
	caster.release(Vector2.UP)
	_check(await _wait_event("spell", "cast dir (0.00, -1.00)"), "aimed up, it goes up")
	await _frames(20)
	caster.press()
	await _frames(20)
	player.global_position = Vector2(93.0, floor_top.y - 100.0)
	player.velocity = Vector2.ZERO
	await _frames(3)
	player._reset_jump()
	await _frames(2)
	_check(caster._line_dir.is_equal_approx(at_wall) and caster._line_recoil.x < 0.0, "the preview goes at the wall (%s)" % caster._line_dir)
	_check(not caster._line_area.is_empty() and caster._line_strip.is_empty(), "with the cone drawn, cut by the wall, and not the spread")
	caster.drop_button()
	# Switched off in the Developer menu, straight down as before.
	root.get_node("Settings").set_tuning("wind/wall_aim", 0.0)
	_check(caster._default_dir() == Vector2.DOWN, "off: straight down")
	root.get_node("Settings").reset_tuning(["wind/wall_aim"] as Array[String])


## The scenarios that load GAME directly expect level 1.
func _back_to_test_level() -> void:
	game_state.start_level(TEST_LEVEL)
	await _wait_event("scene", "game.tscn")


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


func _test_stick_speed() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	await _wait_until(func(): return player.is_on_floor())
	var speed: float = player.stats.speed
	var touch := current_scene.get_node("TouchControls")
	var stick: Control = touch.get_node("Joystick")
	stick.visible = true  # Hidden without a touchscreen.
	await _frames(2)
	var center: Vector2 = stick.position + touch.control_size(stick) / 2.0
	# The dead zone ends at about 19 px and the stick's edge is at 96.
	for pull: Array in [
		[Vector2(26, 0), speed, "light pull right"],
		[Vector2(90, 0), speed, "full pull right"],
		[Vector2(-26, 0), -speed, "light pull left"],
		[Vector2(-90, 0), -speed, "full pull left"],
		[Vector2(50, -70), speed, "diagonal pull"],
		[Vector2(10, -90), 0.0, "pull almost straight up"],
		[Vector2(8, 0), 0.0, "inside the dead zone"],
	]:
		_screen_touch(center, true)
		_screen_drag(center + pull[0])
		await _frames(20)
		_check(player.velocity.x == pull[1], "%s: %.0f" % [pull[2], player.velocity.x])
		_screen_touch(center + pull[0], false)
		await _frames(12)
		_check(player.velocity.x == 0.0, "stops when released")


## A long floor far from the level, with no limits for the camera, and him in the middle.
func _camera_floor() -> Camera2D:
	await _load(GAME)
	var player := _player()
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_top = -10000000
	camera.limit_left = -10000000
	camera.limit_right = 10000000
	player.global_position = _add_block(Vector2(0, -2000), Vector2(3000, 16))
	player.velocity = Vector2.ZERO
	await _frames(3)
	camera.snap()
	await _frames(2)
	return camera


## The middle of the screen, seen from him.
func _camera_from_him(camera: Camera2D) -> Vector2:
	return camera.get_screen_center_position() - _player().global_position - Vector2(0, -5)


func _test_camera_ahead() -> void:
	var camera := await _camera_floor()
	var player := _player()
	_check(absf(_camera_from_him(camera).x - camera.look_ahead) < 1.0, "ahead from the start (%s)" % _camera_from_him(camera))
	Input.action_press("move_left")
	var last := INF
	var back := 0.0
	for i in 120:
		await process_frame
		var at := _camera_from_him(camera).x
		back = maxf(back, at - last)
		last = at
	_check(absf(last + camera.look_ahead) < 4.0, "as far ahead when he runs (%.1f)" % last)
	Input.action_release("move_left")
	var widest := 0.0
	for i in 60:
		await process_frame
		widest = maxf(widest, absf(_camera_from_him(camera).x + camera.look_ahead))
	_check(widest < 6.0, "stopping doesn't swing it (%.1f)" % widest)
	# Thrown back, he still looks the same way.
	player.push(Vector2(300, -200))
	await _frames(20)
	_check(camera.side == -1.0, "a throw doesn't turn it")


func _test_camera_steady() -> void:
	var camera := await _camera_floor()
	var player := _player()
	for i in 6:
		var action := "move_left" if i % 2 == 0 else "move_right"
		Input.action_press(action)
		await _frames(6)
		Input.action_release(action)
		_check(camera.side == 1.0, "a quick turn doesn't move it")
	# A turn in the air counts once he has flown that way for a while.
	player.global_position.y -= 400.0
	Input.action_press("move_left")
	await _frames(15)
	_check(camera.side == 1.0, "not at once in the air")
	await _frames(30)
	Input.action_release("move_left")
	_check(camera.side == -1.0, "but after a while")
	# From wall to wall, three tiles apart, in the column of the sandbox.
	game_state.start_level(SANDBOX_MOVEMENT)
	await _wait_event("scene", "game.tscn")
	player = _player()
	var caster: Node2D = player.get_node("WindCaster")
	player.global_position = Vector2(-8.5 * 16, -2)
	await _wait_until(func(): return player.is_on_floor())
	await _frames(30)
	var seen := events.size()
	var way := 1.0
	caster.cast(Vector2.DOWN)
	for i in 8:
		_bot_move(way)
		await _frames(20)
		caster.cast(Vector2(way, 0.0).rotated(deg_to_rad(60.0) * way))
		way = -way
	_bot_move(0.0)
	_check(player.global_position.y < -80.0, "climbs (%s)" % player.global_position.round())
	_check(not events.slice(seen).any(func(e): return e[0] == "camera"), "still while he climbs")
	await _back_to_test_level()


func _test_camera_look() -> void:
	var camera := await _camera_floor()
	var player := _player()
	for way: Array in [["move_down", 1.0], ["move_up", -1.0]]:
		Input.action_press(way[0])
		await _frames(10)
		_check(camera.look == 0.0, "%s: a touch does nothing" % way[0])
		await _frames(110)
		var at := _camera_from_him(camera)
		_check(absf(at.y - way[1] * camera.look_up_down) < 2.0, "%s: looks that way (%s)" % [way[0], at])
		_check(absf(at.x - camera.look_ahead) < 1.0, "%s: and still ahead" % way[0])
		_check(player.velocity == Vector2.ZERO, "%s: he stands still" % way[0])
		# He himself never leaves the screen: 81 px to each edge, on the least tall one.
		_check(at.y - 5.0 < 81.0 - 5.0 and -at.y + 5.0 + 24.0 < 81.0 + 5.0, "%s: he stays in view" % way[0])
		# Running or leaving the floor ends it.
		Input.action_press("move_right")
		await _frames(2)
		_check(camera.look == 0.0, "%s: running ends it" % way[0])
		Input.action_release("move_right")
		await _frames(60)
		_check(camera.look == way[1], "%s: standing again, it is back" % way[0])
		Input.action_press("jump")
		await _frames(4)
		_check(not player.is_on_floor() and camera.look == 0.0, "%s: not in the air" % way[0])
		Input.action_release("jump")
		await _wait_until(func(): return player.is_on_floor())
		Input.action_release(way[0])
		await _frames(90)
		_check(absf(_camera_from_him(camera).y) < 1.0, "%s: let go, back to him" % way[0])


func _add_thin(center: Vector2, path := "res://objects/one_way_platform.tscn") -> Node2D:
	var platform: Node2D = load(path).instantiate()
	platform.position = center
	current_scene.add_child(platform)
	return platform


func _test_drop() -> void:
	await _load(GAME)
	var player := _player()
	var ground := _add_block(Vector2(0, -2000), Vector2(600, 16))
	for i in 3:
		_add_thin(ground + Vector2(0, -28 - 32 * i))  # their tops 32, 64 and 96 px up
	player.global_position = ground + Vector2(0, -97)
	player.velocity = Vector2.ZERO
	await _wait_until(func(): return player.is_on_floor())
	var delay := roundi(player.stats.drop_delay * 60.0)
	# A short pull, or down and sideways, isn't enough.
	Input.action_press("move_down")
	await _frames(delay - 4)
	Input.action_release("move_down")
	await _frames(30)
	_check(absf(player.global_position.y - ground.y + 96.0) < 1.0, "a touch does nothing")
	Input.action_press("move_down", 0.7)
	Input.action_press("move_right", 0.7)
	await _frames(4)
	Input.action_release("move_right")
	_check(player.is_on_floor(), "nor does running")
	Input.action_release("move_down")
	await _frames(20)
	# Held, he goes down one by one and stays on the ground.
	Input.action_press("move_down")
	for i in 3:
		_check(await _wait_event("player", "drops through", delay + 5), "drops through number %d" % (i + 1))
		await _frames(2)
		_check(not player.is_on_floor(), "falls")
		await _wait_until(func(): return player.is_on_floor())
		_check(absf(player.global_position.y - ground.y + 64.0 - 32.0 * i) < 1.0, "lands on the next one (%.1f)" % (ground.y - player.global_position.y))
	await _frames(delay * 2)
	Input.action_release("move_down")
	_check(absf(player.global_position.y - ground.y) < 1.0 and player.is_on_floor(), "the ground holds him")
	# It still holds him when he jumps up through it.
	Input.action_press("jump")
	await _frames(30)
	Input.action_release("jump")
	await _wait_until(func(): return player.is_on_floor())
	_check(absf(player.global_position.y - ground.y + 32.0) < 1.0, "back up on it")
	# One that moves.
	var moving := _add_thin(ground + Vector2(200, -60), "res://objects/platform.tscn")
	player.global_position = moving.global_position + Vector2(0, -5)
	await _wait_until(func(): return player.is_on_floor())
	Input.action_press("move_down")
	_check(await _wait_event("player", "drops through", delay + 10), "through a moving one")
	Input.action_release("move_down")
	await _wait_until(func(): return player.is_on_floor())
	_check(absf(player.global_position.y - ground.y) < 1.0, "down to the ground")


func _test_drop_solid() -> void:
	await _load(GAME)
	var player := _player()
	var ground := _add_block(Vector2(0, -2000), Vector2(200, 8))  # as thin as a platform, but solid
	_add_thin(ground + Vector2(115, 4))  # side by side with it, from x = 100
	_add_block(ground + Vector2(0, 60), Vector2(600, 16))
	for x: float in [0.0, 90.0, 97.0, 99.0]:
		player.global_position = ground + Vector2(x, -1)
		player.velocity = Vector2.ZERO
		await _wait_until(func(): return player.is_on_floor())
		Input.action_press("move_down")
		await _frames(60)
		Input.action_release("move_down")
		_check(player.is_on_floor() and absf(player.global_position.y - ground.y) < 1.0, "stays at x = %d" % x)
	# His middle past the edge of the solid one, he drops, with a side of him over it or not.
	for x: float in [101.0, 104.0, 112.0]:
		player.global_position = ground + Vector2(x, -1)
		player.velocity = Vector2.ZERO
		await _wait_until(func(): return player.is_on_floor())
		Input.action_press("move_down")
		await _frames(60)
		Input.action_release("move_down")
		_check(player.global_position.y > ground.y + 40.0, "drops at x = %d" % x)


## Drops him from `spots`, a level's places on thin platforms, and returns those that hold him.
## `flying`: he flies down in flames instead.
func _held_at(spots: Array[Vector2], flying := false) -> Array[Vector2]:
	var player := _player()
	var held: Array[Vector2] = []
	player.set("_invulnerable_left", 1000.0)
	player.stats.drop_delay = 0.0
	for spot in spots:
		player.global_position = spot - Vector2(0, 1)
		player.velocity = Vector2.ZERO
		await _wait_until(func(): return player.is_on_floor(), 10)
		if flying:
			await _frames(4)  # a spot inside a wall: it pushes him out first
			player.fly(Vector2(0, 300), 0.1, 0.0)
		else:
			Input.action_press("move_down")
		await _wait_until(func(): return player.global_position.y > spot.y + 9.0, 30)
		Input.action_release("move_down")
		if player.global_position.y <= spot.y + 9.0:
			held.append(spot)
	return held


func _test_drop_levels() -> void:
	# The shelves of the combat sandbox are tiles, in several physics bodies: every place counts,
	# above all where two of them meet.
	await _start(SANDBOX_COMBAT)
	for spawner in get_nodes_in_group("enemy_spawner"):
		spawner.process_mode = Node.PROCESS_MODE_DISABLED
	var bridges: TileMapLayer = _level().get_node("Tiles/Bridges")
	var spots: Array[Vector2] = []
	for cell in bridges.get_used_cells():
		for x in range(-8, 8):
			spots.append(bridges.to_global(bridges.map_to_local(cell)) + Vector2(x + 0.4, -6))
	var held := await _held_at(spots)
	_check(held.is_empty(), "held by the shelves at %s" % [held])
	# The blocks of the levels, on the way back down; many are side by side.
	for path: String in [LEVEL_1, LEVEL_2, LEVEL_3, LEVEL_4, TUTORIAL]:
		await _start(path)
		spots.clear()
		for block in _level().find_children("*", "StaticBody2D", true, false):
			if block.scene_file_path.ends_with("one_way_platform.tscn"):
				for x in range(-14, 15, 2):
					spots.append(block.global_position + Vector2(x, -4))
		_check(not spots.is_empty(), "%s has some" % path)
		held = await _held_at(spots)
		_check(held.is_empty(), "%s: held at %s" % [path, held])
	await _back_to_test_level()


func _test_camera_tuning() -> void:
	var camera := await _camera_floor()
	var settings := root.get_node("Settings")
	settings.set_tuning("camera/look_ahead", 0.0)
	settings.set_tuning("camera/look_up_down", 0.0)
	Input.action_press("move_down")
	await _frames(120)
	Input.action_release("move_down")
	_check(_camera_from_him(camera).length() < 1.0, "off: the knight in the middle (%s)" % _camera_from_him(camera))
	settings.reset_tuning(["camera/look_ahead", "camera/look_up_down"] as Array[String])
	_check(camera.look_ahead == camera.default_value("look_ahead") and camera.look_ahead > 0.0, "reset brings it back")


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
	_player().global_position = coin.global_position + Vector2(0, 11)
	_check(await _wait_event("coin", "Coin picked up by Player"), "coin event")
	_check(await _wait_event("score", "0 -> 1"), "score event")
	_check(game_state.score == 1, "game_state.score == 1")
	_check(_level().get_node("Labels/ScoreLabel").text == "You collected 1 aether.", "score label updated")


## On the empty floor of the combat sandbox. `contents` of the chest that is put there.
func _put_chest(contents: Array, locked := false) -> Node2D:
	await _start("res://levels/sandbox_combat.tscn")
	_level().get_node("Enemies/EnemySpawner").free()
	_level().get_node("Chest").free()
	_player().global_position = Vector2(60, -1)
	var chest: Node2D = load("res://objects/chest.tscn").instantiate()
	chest.contents.assign(contents)
	chest.is_locked = locked
	chest.position = Vector2(240, 0)
	_level().add_child(chest)
	await _frames(20)
	return chest


func _stand_on_floor(x: float) -> void:
	_player().global_position = Vector2(x, -1)
	_player().velocity = Vector2.ZERO


func _test_aether() -> void:
	await _put_chest([])
	for big in [false, true]:
		var aether: Node2D = load("res://objects/aether.tscn").instantiate()
		aether.is_big = big
		aether.position = Vector2(200, -10)
		_level().add_child(aether)
		var score: int = game_state.score
		_stand_on_floor(200 - 60)
		await _frames(30)
		_check(aether.position == Vector2(200, -10), "too far, it stays")
		_stand_on_floor(200 - 38)
		await _frames(50)
		_check(game_state.score == score + (5 if big else 1) and _player().global_position.x < 170.0, "it comes to him (%d)" % (game_state.score - score))
	var under: Node2D = load("res://objects/aether.tscn").instantiate()
	under.position = Vector2(200, 10)  # in the stone under his feet
	_level().add_child(under)
	_stand_on_floor(200)
	await _frames(40)
	_check(under.position == Vector2(200, 10), "not through the floor")
	await _back_to_test_level()


func _test_soul_ember() -> void:
	var chest: Node2D = await _put_chest(["ember", "big_ember"])
	_stand_on_floor(240)
	await _frames(70)
	var small: Node2D = chest.get_node("Thing0")
	var big: Node2D = chest.get_node("Thing1")
	_check(small.position == Vector2(20, 0) and big.position == Vector2(-20, 0), "one falls at each side")
	_check(small.offset.y == -5.0 and big.offset.y == -5.0, "near the floor")
	_stand_on_floor(small.global_position.x)
	await _frames(70)
	_check(is_instance_valid(small) and small.modulate.a < 1.0, "with full health it stays, pale")
	_player().health = 30
	_stand_on_floor(small.global_position.x + 30)
	await _frames(60)
	_check(_player().health == 30 and small.modulate.a == 1.0 and small.global_position.x == 260.0, "it doesn't come to him")
	# Running past it, without stopping.
	Input.action_press("move_left")
	await _wait_until(func(): return _player().health == 50, 40)
	_check(_player().health == 50 and _player().velocity.x < -20.0, "20 from the small one, running (%d)" % _player().health)
	Input.action_release("move_left")
	_check(is_instance_valid(big) and not big._is_taken, "the other one stays")
	# From above, before he lands.
	_player().global_position = big.global_position - Vector2(0, 30)
	_player().velocity = Vector2.ZERO
	await _wait_until(func(): return _player().health == 90, 60)
	_check(_player().health == 90 and not _player().is_on_floor(), "40 from the big one, in the air (%d at %s, ember %s)" % [_player().health, _player().global_position, big if is_instance_valid(big) else null])
	await _back_to_test_level()


func _test_rune() -> void:
	var chest: Node2D = await _put_chest(["rune"])
	_stand_on_floor(240)
	await _frames(60)
	_stand_on_floor(260)
	await _frames(60)
	_check(chest.get_node("Thing0").position == Vector2(20, 0), "it fell beside the chest")
	_check(not paused and chest.has_node("Thing0"), "of no use out of a run")
	await _go_to_room(["ponte"], {}, {prize = "upgrade"})
	_stand_at("prize")
	await _frames(50)
	_player().global_position = _room()._prize.get_node("Thing0").global_position - Vector2(0, 1)
	await _frames(20)
	_check(not paused and _room()._prize.has_node("Thing0"), "it waits for him to stay")
	_check(await _wait_until(func(): return paused, 90), "then the choice opens")
	var id: String = _panel()._offers[0]
	await _press_panel(id)
	_check(run.has(id) and not paused, "and gives the upgrade")
	await _back_to_test_level()


func _test_chest() -> void:
	var chest: Node2D = await _put_chest(["aether", "ember", "big_aether", "rune"], true)
	_check(chest.aether_value() == 6, "worth 6 of aether")
	_player().health = 50
	_stand_on_floor(240)
	await _frames(30)
	_check(not chest.is_open and chest.get_child_count() == 0, "locked, it stays shut")
	_stand_on_floor(100)
	chest.unlock()
	await _frames(30)
	_check(not chest.is_open, "nobody near")
	_stand_on_floor(228)
	await _frames(5)
	_check(chest.is_open and game_state.score == 0, "opens")
	_stand_on_floor(150)
	await _frames(120)
	_check(game_state.score == 6, "the aether finds him (%d)" % game_state.score)
	_check(chest.has_node("Thing1") and chest.has_node("Thing3") and _player().health == 50, "the ember and the rune stay")
	# After a checkpoint: open, without what he took.
	chest.name = "SavedChest"
	game_state.mark_done(chest.get_path())
	game_state.mark_done(NodePath(str(chest.get_path()) + "/Thing1"))
	game_state._done_at_checkpoint = game_state._done.duplicate()
	var again: Node2D = chest.duplicate()
	chest.free()
	for child in again.get_children():
		child.free()
	again.name = "SavedChest"
	_level().add_child(again)
	await _frames(3)
	_check(again.is_open and not again.has_node("Thing1") and again.has_node("Thing3"), "after a death, what he left is still there")
	_check(again.get_node("Thing3").position == Vector2(20, 0) and again.get_node("Thing3").offset.y == -11.0, "on the floor beside it")
	# Where there is a wall or no floor.
	chest = await _put_chest(["ember", "rune"])
	_add_block(chest.position + Vector2(24, -20), Vector2(8, 40))
	_stand_on_floor(232)
	await _frames(70)
	_check(chest.get_node("Thing0").position.x == -20.0 and chest.get_node("Thing1").position.x == -40.0, "never in a wall")
	chest = await _put_chest(["ember"])
	chest.position.y = -100
	_add_block(chest.position + Vector2(0, 8), Vector2(24, 16))
	chest._open()
	await _frames(70)
	_check(chest.get_node("Thing0").position == Vector2.ZERO, "nor off a ledge")
	game_state._done_at_checkpoint.clear()
	await _back_to_test_level()


func _test_slime() -> void:
	await _load(GAME)
	_touch_slime()
	_check(await _wait_event("player", "took 15 damage from Slime hp 100 -> 85"), "damage event")
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	_check(await _wait_event("player", "invulnerable for"), "invulnerable event")
	_check(await _wait_event("player", "knocked back"), "knockback event")
	_check(await _wait_event("player", "state DAMAGE -> NORMAL"), "back to NORMAL")
	_check(_player().health == 85, "health == 85")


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
	player.health = 25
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
	_check(player.health == 10, "no damage while invulnerable (hp %d)" % player.health)
	_check(player.player_state == player.PlayerState.NORMAL, "no new DAMAGE state")
	_check(await _wait_event("player", "invulnerability over"), "invulnerability ends")
	await process_frame
	_check(player.animated_sprite.modulate.a == 1.0, "solid again after blinking")
	player.global_position += Vector2(0, -60)
	await _frames(10)
	_touch_slime()
	_check(await _wait_event("player", "hp 10 -> 0"), "second damage event")
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")


func _test_rehit_inside() -> void:
	await _load(GAME)
	var player := _player()
	player.health = 25
	_touch_slime()
	_check(await _wait_event("player", "hp 25 -> 10"), "first hit")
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


## The old music is gone and the new one does not exist yet.
func _test_no_music() -> void:
	var music: AudioStreamPlayer = root.get_node("Music")
	await _load(MAIN_MENU)
	_check(not music.playing, "silent menu")
	for path: String in game_state.LEVELS.keys() + game_state.SANDBOXES.keys():
		game_state.start_level(path)
		await _wait_event("scene", "game.tscn")
		await _frames(2)
		_check(not music.playing, "silent %s" % path)
	await _tap_action("pause")
	var menu := current_scene.get_node("PauseMenu")
	menu.get_node("CenterContainer/VBoxContainer/OptionsButton").pressed.emit()
	_check(not menu.get_node("%MusicSlider").is_visible_in_tree(), "no music volume in the options")
	_check(menu.get_node("%SfxSlider").is_visible_in_tree(), "effects volume still there")
	await _tap_action("pause")
	await _tap_action("pause")
	# Back to the level the other scenarios start in.
	await _back_to_test_level()


## The game has no track for now, so this one borrows a sound.
func _test_death_music() -> void:
	var music: AudioStreamPlayer = root.get_node("Music")
	music.level_music = load("res://assets/sounds/fire_charge.wav")
	await _load(GAME)
	_check(music.playing, "music plays in the level")
	var player := _player()
	player.global_position = Vector2(player.global_position.x, 150)
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")
	_check(await _wait_event("music", "level music stopped"), "music stops")
	# The new level's _ready runs before the scene_changed event.
	_check(await _wait_event("music", "level music started"), "music starts again")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	music.level_music = null
	music.play_level()
	_check(not music.playing, "silent again")


func _test_score_reset() -> void:
	game_state.start_level(TEST_LEVEL)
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


func _test_developer() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var player := _player()
	var menu := current_scene.get_node("PauseMenu")
	var dev: Control = menu.get_node("%DeveloperMenu")
	await _tap_action("pause")
	menu.get_node("CenterContainer/VBoxContainer/DeveloperButton").pressed.emit()
	_check(await _wait_event("pause", "developer opened"), "developer opened")
	# Every row must match a real value, inside its slider's range.
	for row in dev.ROWS:
		if row is Array:
			var value: float = absf(player.get_node("Camera2D").default_value(row[0].get_slice("/", 1)) \
					if "/" in row[0] else player.base_stats.get(row[0]))
			_check(is_equal_approx(dev._sliders[row[0]].value, value), "%s slider shows %s" % [row[0], value])
	_check(settings.tuning.is_empty(), "opening the menu changes nothing")
	var jump: Dictionary = player.stats.full_jump()
	_check(absf(jump.height - 49.2) < 0.5 and absf(jump.distance - 99.7) < 5.0,
		"jump preview matches the real jump (%.1f, %.1f)" % [jump.height, jump.distance])

	dev._sliders["jump_velocity"].value = 350.0
	dev._sliders["corner_correction"].value = 2.0
	dev.get_node("Scroll/Rows/speed/More").pressed.emit()
	_check(player.stats.jump_velocity == -350.0, "jump strength applied (%s)" % player.stats.jump_velocity)
	_check(player.stats.corner_correction == 2, "integer value applied")
	_check(player.stats.speed == 135.0, "+ button applied (%s)" % player.stats.speed)
	_check(player.base_stats.jump_velocity == -297.0, "knight.tres untouched")

	# Each row resets alone.
	_check(not dev._resets["speed"].disabled and dev._resets["coyote_time"].disabled,
		"only changed rows can be reset")
	dev._resets["speed"].pressed.emit()
	_check(player.stats.speed == 130.0 and dev._sliders["speed"].value == 130.0, "speed back to the default")
	_check(player.stats.jump_velocity == -350.0, "the other changes stay")
	_check(dev._resets["speed"].disabled, "nothing left to reset in that row")

	dev.play_button.pressed.emit()
	_check(await _wait_event("settings", "saved"), "saved on play")
	_check(not paused, "play resumes the game")
	await _tap_action("jump")
	_check(player.velocity.y < -297.0, "jumps stronger right away (%.0f)" % player.velocity.y)

	# After a reload the changes are still there, and pause returns to them.
	await _load(GAME)
	player = _player()
	menu = current_scene.get_node("PauseMenu")
	dev = menu.get_node("%DeveloperMenu")
	_check(player.stats.jump_velocity == -350.0, "kept after a reload")
	await _tap_action("pause")
	_check(dev.visible, "pause goes back to the developer menu")
	dev.get_node("Header/ResetButton").pressed.emit()
	_check(settings.tuning.is_empty() and player.stats.jump_velocity == -297.0, "reset restores the defaults")
	dev.get_node("Header/BackButton").pressed.emit()
	_check(menu.main_box.visible and not dev.visible, "back to the pause menu")
	await _tap_action("pause")
	_check(not paused, "resumed")
	await _tap_action("pause")
	_check(menu.main_box.visible, "after Back, pause opens the main page")


func _test_developer_combat() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var player := _player()
	var fire := player.get_node("FireCaster")
	var wind := player.get_node("WindCaster")
	var menu := current_scene.get_node("PauseMenu")
	var dev: Control = menu.get_node("%DeveloperMenu")
	await _tap_action("pause")
	menu.get_node("CenterContainer/VBoxContainer/DeveloperButton").pressed.emit()
	_check(dev.get_node("Scroll/Rows/speed").visible and not dev.get_node("Scroll/Rows/fire_radius").visible,
		"opens on the movement tab")
	dev.get_node("%CombatTab").pressed.emit()
	_check(dev.get_node("Scroll/Rows/fire_radius").visible and not dev.get_node("Scroll/Rows/speed").visible,
		"the combat tab shows only the spells")
	# Every row must match a real value, inside its slider's range.
	var spells := {fire = fire.base_spell, wind = wind.base_spell, flight = fire.base_swapped_spell, slash = wind.base_swapped_spell}
	for row in dev.COMBAT_ROWS:
		if row is Array and row[0] != settings.SWAP_KEY:
			var parts: PackedStringArray = row[0].split("/")
			var source: Object = player.base_stats if parts.size() == 1 else spells[parts[0]]
			var value = source.get(parts[-1])
			value = value.x if value is Vector2 else float(value)
			_check(is_equal_approx(dev._sliders[row[0]].value, value), "%s slider shows %s" % [row[0], value])
	_check(settings.tuning.is_empty(), "opening the tab changes nothing")
	# The warning is about the most the wind can do, not about a quick tap.
	var info: Label = dev.get_node("%JumpInfo")
	dev._sliders["wind/player_push"].value = 200.0
	_check(not "too low" in info.text, "a weak quick wind is fine: " + info.text)
	dev._sliders["wind/charged_player_push"].value = 280.0
	_check("too low" in info.text, "warns when a full charge is too weak: " + info.text)
	for property in ["wind/player_push", "wind/charged_player_push"]:
		settings.clear_tuning(property)
	_check(not "too low" in info.text, "no warning with the defaults: " + info.text)

	# The outline of the wind's spread: a checkbox, off by default.
	var check: CheckBox = dev.get_node("Scroll/Rows/wind_show_spread/Check")
	_check(check.is_visible_in_tree() and not check.button_pressed, "checkbox off by default")
	check.button_pressed = true
	_check(wind.current_spell().show_spread and "ground spread On" in dev.get_node("%ChangedInfo").text, "turns it on")
	check.button_pressed = false
	_check(not wind.current_spell().show_spread and settings.tuning.is_empty(), "and off again")

	dev._sliders["speed"].value = 150.0
	for change: Array in [["fire/radius", 30.0], ["fire/charged_radius", 80.0], ["fire/charge_time", 0.3],
			["fire/damage", 60.0], ["fire/charged_damage", 160.0], ["wind/enemy_push", 420.0]]:
		dev._sliders[change[0]].value = change[1]
	_check(fire.current_spell().charged_damage == 160 and fire.base_spell.charged_damage == 75, "the scene is untouched")
	_check(wind.current_spell().charge_time == wind.base_spell.charge_time, "wind keeps its own charge time")
	_check(wind.current_spell().enemy_push.is_equal_approx(Vector2(420, -218.4)), "a push keeps its angle")
	dev.play_button.pressed.emit()

	# On a platform far from everything, with a tough slime.
	player.global_position = _add_block(Vector2(0, -2000), Vector2(800, 16))
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	slime.max_health = 999
	slime.health = 999
	slime.global_position = player.global_position + Vector2(60, 0)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	await _cast_at(slime)
	_check(await _wait_event("spell", "radius 30 charge 0.00"), "quick radius")
	_check(slime.health == 939, "quick damage (hp %d)" % slime.health)
	await _wait_until(func(): return not slime.is_stunned())
	await _frames(30)
	player.global_position.x = slime.global_position.x - 100.0
	player.get_node("AnimatedSprite2D").flip_h = false
	Input.action_press("attack")
	await _frames(40)  # 0.67 s: full with the new 0.3 s, not with the default
	_check(fire.charge() == 1.0, "charges faster (%.2f)" % fire.charge())
	Input.action_release("attack")
	_check(await _wait_event("spell", "radius 80 charge 1.00"), "charged radius")
	_check(slime.health == 779, "charged damage (hp %d)" % slime.health)

	# Kept after a reload, on the same tab; the reset only touches that tab.
	await _load(GAME)
	fire = _player().get_node("FireCaster")
	dev = current_scene.get_node("PauseMenu").get_node("%DeveloperMenu")
	_check(fire.current_spell().radius == 30.0, "kept after a reload")
	await _tap_action("pause")
	_check(dev.visible and dev.get_node("Scroll/Rows/fire_radius").visible, "pause goes back to the combat tab")
	dev.get_node("Header/ResetButton").pressed.emit()
	_check(fire.current_spell().radius == 18.0, "combat back to the defaults")
	_check(settings.tuning == {"speed": 150.0}, "movement changes stay")
	dev.get_node("%MovementTab").pressed.emit()
	dev.get_node("Header/ResetButton").pressed.emit()
	_check(settings.tuning.is_empty(), "everything back to the defaults")
	dev.get_node("Header/BackButton").pressed.emit()
	await _tap_action("pause")


## What it leaves out would freeze the Web version on first use.
func _test_warmup() -> void:
	var warmup := root.get_node("Warmup")
	for kind: Dictionary in [load("res://player/parry.gd").BURST, load("res://player/parry.gd").CRITICAL]:
		_check(kind.sound in warmup.SOUNDS, kind.sound.resource_path)
	for path in ["player/fire_spell", "player/wind_spell", "player/fire_flight", "player/wind_slash", "player/player", "enemies/slime/slime",
			"enemies/maw/maw", "enemies/bones/bones", "enemies/tar/tar", "enemies/wraith/wraith",
			"objects/checkpoint", "objects/aether", "objects/chest", "objects/gate", "objects/goal"]:
		var scene: Node = load("res://%s.tscn" % path).instantiate()
		for node: Node in [scene] + scene.find_children("*", "", true, false):
			for property in ["stream", "cast_sound", "burst_sound", "charge_sound"]:
				var sound = node.get(property)
				_check(sound == null or sound in warmup.SOUNDS,
					"%s: %s" % [path, sound.resource_path if sound else "-"])
		scene.free()
	var effects: CanvasLayer = warmup.draw_effects()
	_check(effects.get_child_count() == 68, "%d effects" % effects.get_child_count())
	await _frames(60)
	effects.free()


## The sheets come from tools/spell_fx/render.mjs, with the sizes of spell_blast.gd.
func _test_burst_drawing() -> void:
	var blast_script: Script = load("res://player/spell_blast.gd")
	var radii: Array = blast_script.RADII
	var margin: int = blast_script.MARGIN
	var column: int = 2 * (radii[-1] + margin)
	for element in ["fire"]:
		var image: Image = load("res://assets/sprites/%s_burst.png" % element).get_image()
		var top := 0
		for radius: int in radii:
			var side := 2 * (radius + margin)
			var farthest := 0.0
			for frame in image.get_width() / column:
				for y in side:
					for x in side:
						if image.get_pixel(frame * column + x, top + y).a > 0.0:
							farthest = maxf(farthest, (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(Vector2(side, side) / 2.0))
			_check(farthest <= radius and farthest > radius - 1.5, "%s %d px reaches %.1f" % [element, radius, farthest])
			top += side
		_check(image.get_height() == top and image.get_width() % column == 0, "%s sheet size %s" % [element, image.get_size()])
	# Between two of the drawn sizes, the nearest one is resized.
	for spell in ["fire"]:
		var blast: Node2D = blast_script.new()
		var scene: Node = load("res://player/%s_spell.tscn" % spell).instantiate()
		blast.sheet = scene.blast_sheet
		scene.free()
		for case in [[4.0, 18], [18.0, 18], [35.0, 36], [52.0, 52], [120.0, 52]]:
			blast.radius = case[0]
			_check(radii[blast.nearest_row()] == case[1], "%s %.0f px drawn from %d" % [spell, case[0], radii[blast.nearest_row()]])
		root.add_child(blast)
		await _frames(ceili(blast.frame_count() * 60.0 / blast_script.FPS) + 2)
		_check(not is_instance_valid(blast), spell + " burst goes away")


## The same for the wind, with the sizes of wind_cone.gd and wind_splash.gd.
func _test_cone_drawing() -> void:
	var cone_script: Script = load("res://player/wind_cone.gd")
	var spell: Node = load("res://player/wind_spell.tscn").instantiate()
	var image: Image = spell.cone_sheet.get_image()
	var lengths: Array = cone_script.LENGTHS
	var column: int = cone_script.cell(lengths.size() - 1).x
	_check(lengths[0] == int(spell.length) and lengths[-1] == int(spell.charged_length), "drawn for the lengths in use")
	_check(cone_script.HALF_ANGLES[0] == spell.half_angle and cone_script.HALF_ANGLES[-1] == spell.charged_half_angle,
		"and for the angles")
	var top := 0
	for row in lengths.size():
		var size: Vector2i = cone_script.cell(row)
		var farthest := 0.0
		var widest := 0.0
		for frame in image.get_width() / column:
			var edge := 0.0
			for y in size.y:
				for x in size.x:
					if image.get_pixel(frame * column + x, top + y).a > 0.0:
						var from_tip := Vector2(x + 0.5 - cone_script.MARGIN, y + 0.5 - size.y / 2.0)
						farthest = maxf(farthest, from_tip.length())
						if image.get_pixel(frame * column + x, top + y).a > 0.6:
							edge = maxf(edge, from_tip.length())
						widest = maxf(widest, absf(rad_to_deg(from_tip.angle())))
			# The drawing opens at the pace that the slimes are thrown.
			if frame > 0 and frame < 6:
				var front: float = lengths[row] * cone_script.front(frame / cone_script.FPS + 1.0 / 60.0)
				_check(absf(edge - front) < 3.0, "%d px cone, frame %d: drawn to %.1f, throws to %.1f" % [lengths[row], frame, edge, front])
		_check(farthest <= lengths[row] and farthest > lengths[row] - 1.5, "%d px cone reaches %.1f" % [lengths[row], farthest])
		_check(widest <= cone_script.HALF_ANGLES[row] + 0.1 and widest > cone_script.HALF_ANGLES[row] - 3.0,
			"%d px cone opens %.1f degrees" % [lengths[row], widest])
		top += size.y
	_check(image.get_height() == top and image.get_width() % column == 0, "cone sheet size %s" % image.get_size())
	# Bent to another size, its outline still falls on the drawn cone.
	var cone: Node2D = cone_script.new()
	cone.sheet = spell.cone_sheet
	var half := deg_to_rad(40.0)
	cone.setup(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(-half) * 70.0, Vector2.from_angle(half) * 35.0]),
		Vector2.RIGHT, 70.0, half)
	_check(cone._row == 3, "the nearest size")
	_check(cone._sheet_points[1].is_equal_approx(Vector2.from_angle(deg_to_rad(-28.8)) * 72.0)
		and cone._sheet_points[2].is_equal_approx(Vector2.from_angle(deg_to_rad(28.8)) * 36.0), "corners %s" % cone._sheet_points)
	var splash_script: Script = load("res://player/wind_splash.gd")
	var splash: Node2D = splash_script.new()
	splash.sheet = spell.splash_sheet
	_check(splash_script.REACHES[0] == int(spell.spread_reach) and splash_script.REACHES[-1] == int(spell.charged_spread_reach),
		"splash drawn for the reaches in use")
	image = splash.sheet.get_image()
	column = splash_script.cell(splash_script.REACHES.size() - 1).x
	top = 0
	for row in splash_script.REACHES.size():
		var size: Vector2i = splash_script.cell(row)
		var used := Rect2i()
		for frame in image.get_width() / column:
			var part := image.get_region(Rect2i(frame * column, top, column, size.y)).get_used_rect()
			used = part if used.size == Vector2i.ZERO else used.merge(part)
			var front: float = splash_script.REACHES[row] * splash_script.front(frame / splash_script.FPS + 1.0 / 60.0)
			if frame > 0 and frame < 6:
				_check(absf(part.size.x / 2.0 - front) < 0.15 * splash_script.REACHES[row] + 1.0,
					"%d px splash, frame %d: drawn to %.1f, throws to %.1f" % [splash_script.REACHES[row], frame, part.size.x / 2.0, front])
		_check(used.end.x <= size.x and used.position.x <= 2 and used.end.x >= size.x - 2 and used.position.y <= 2,
			"%d px splash fills its strip %s" % [splash_script.REACHES[row], used])
		top += size.y
	_check(image.get_height() == top, "splash sheet size")
	spell.free()
	for drawing: Node2D in [cone, splash]:
		root.add_child(drawing)
		await _frames(ceili(drawing.frame_count() * 2) + 2)
		_check(not is_instance_valid(drawing), "goes away")


func _test_developer_upgrades() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var menu := current_scene.get_node("PauseMenu")
	var dev: Control = menu.get_node("%DeveloperMenu")
	var fire := _player().get_node("FireCaster")
	await _tap_action("pause")
	menu.get_node("CenterContainer/VBoxContainer/DeveloperButton").pressed.emit()
	dev.get_node("%UpgradesTab").pressed.emit()
	var ids: Array = load("res://run/upgrades.gd").ALL.keys()
	_check(not dev.has_node("Scroll/Rows/upgrade_heart") and not dev.has_node("Scroll/Rows/upgrade_harvest"), "none about health")
	ids = ids.filter(func(id): return not id in ["heart", "harvest"])
	_check(ids.size() == 10, "10 upgrades")
	for id: String in ids:
		var row: Control = dev.get_node("Scroll/Rows/upgrade_" + id)
		var check: CheckBox = row.get_node("Check")
		_check(row.visible and not check.button_pressed and not run.has(id), "%s off" % id)
		check.button_pressed = true
		var on := ids.filter(func(other): return run.has(other))
		_check(on.size() == 1 and on[0] == id, "only %s on (%s)" % [id, on])
		_check(row.get_node("Value").text == "On", "it says so")
		if id == "big_blast":
			_check(is_equal_approx(fire.current_spell().radius, 18.0 * 1.3), "works outside a run")
			_check(dev._sliders["fire/radius"].value == 18.0, "without changing the slider")
			_check(menu.upgrades_label.visible and "Explos" in menu.upgrades_label.text, "the pause menu reminds of it")
		check.button_pressed = false
	_check(settings.tuning.is_empty() and fire.current_spell().radius == 18.0, "all off")
	dev.get_node("Scroll/Rows/upgrade_gale/Check").button_pressed = true
	dev.get_node("Header/ResetButton").pressed.emit()
	_check(settings.tuning.is_empty() and not menu.upgrades_label.visible, "Reset Tab turns them off")
	dev.get_node("%MovementTab").pressed.emit()
	dev.get_node("Header/BackButton").pressed.emit()
	await _tap_action("pause")


func _test_developer_fps() -> void:
	var settings := root.get_node("Settings")
	var fps: Label = current_scene.get_node("HUD/Fps")
	_check(not fps.visible, "hidden by default")
	await _tap_action("pause")
	var menu := current_scene.get_node("PauseMenu")
	menu.get_node("CenterContainer/VBoxContainer/DeveloperButton").pressed.emit()
	var button: Button = menu.get_node("%DeveloperMenu").get_node("%FpsButton")
	_check(button.text == "FPS: Off", "button off: " + button.text)
	button.button_pressed = true
	_check(button.text == "FPS: On" and fps.visible, "shown at once")
	menu.get_node("%DeveloperMenu").play_button.pressed.emit()
	await _frames(2)
	_check(fps.text == "%d FPS" % Engine.get_frames_per_second(), "shows the engine's number: " + fps.text)

	# Kept after a reload.
	await _load(GAME)
	fps = current_scene.get_node("HUD/Fps")
	button = current_scene.get_node("PauseMenu").get_node("%DeveloperMenu").get_node("%FpsButton")
	_check(fps.visible and button.button_pressed, "kept after a reload")
	button.button_pressed = false
	_check(not fps.visible and not settings.show_fps, "hidden again")
	# The next pause would open the developer menu; leave it at the main page.
	await _tap_action("pause")
	current_scene.get_node("PauseMenu").get_node("%DeveloperMenu").get_node("Header/BackButton").pressed.emit()
	await _tap_action("pause")


func _test_touch_defaults() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	settings.set_floating_stick(false)  # Floating, its touch area is bigger.
	var touch := current_scene.get_node("TouchControls")
	var view: Vector2 = touch.get_viewport().get_visible_rect().size
	var centers := {}
	for id in ["Joystick", "Aim", "Jump"]:
		var c: CanvasItem = touch.get_node(id)
		centers[id] = c.position + touch.control_size(c) / 2.0
	_check(centers["Joystick"].is_equal_approx(Vector2(282, view.y - 242)), "move stick spot")
	_check(centers["Aim"].is_equal_approx(Vector2(view.x - 333, view.y - 242)), "magic button spot")
	_check(touch.control_size(touch.get_node("Aim")) == touch.control_size(touch.get_node("Jump")), "magic is as big as jump")
	_check(centers["Jump"].is_equal_approx(Vector2(view.x - 132, view.y - 242)), "jump spot")
	# Resizing keeps the center, so the three stay level.
	settings.set_touch("Jump", Vector2.ZERO, 1.3)
	var jump: CanvasItem = touch.get_node("Jump")
	_check((jump.position + touch.control_size(jump) / 2.0).is_equal_approx(centers["Jump"]), "resize keeps the center")
	settings.set_floating_stick(true)
	settings.reset_touch_layout()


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


func _test_floating_stick() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	_check(settings.floating_stick, "on by default")
	settings.set_floating_stick(false)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(900, 16))
	await _wait_until(func(): return player.is_on_floor())
	var speed: float = player.stats.speed
	var touch := current_scene.get_node("TouchControls")
	var view: Vector2 = touch.get_viewport().get_visible_rect().size
	var stick: Control = touch.get_node("Joystick")
	stick.visible = true  # Hidden without a touchscreen.
	await _frames(2)
	var rest: Vector2 = stick.position + stick.size / 2.0
	var usual := rest
	var compact := stick.size
	var spot := StickSpot.new()
	for style in ["normal_joystick", "pressed_joystick"]:
		stick.add_theme_stylebox_override(style, spot)
	var thumb := Vector2(view.x * 0.4, 150.0)  # Far from the resting spot.

	_screen_touch(thumb, true)
	_screen_drag(thumb + Vector2(60, 0))
	await _frames(20)
	_check(player.velocity.x == 0.0, "fixed: a touch elsewhere does nothing")
	_screen_touch(thumb + Vector2(60, 0), false)

	# The switch in the pause menu.
	await _tap_action("pause")
	var button: Button = current_scene.get_node("PauseMenu").get_node("%FloatingStickButton")
	button.button_pressed = true
	_check(settings.floating_stick and button.text == "Floating Stick: On", "turned on in the options")
	await _tap_action("pause")
	_check((await _stick_center(stick)).is_equal_approx(rest), "rests at the usual spot")

	_screen_touch(thumb, true)
	_check((await _stick_center(stick)).is_equal_approx(thumb), "jumps under the thumb")
	await _frames(10)
	_check(player.velocity.x == 0.0, "landing the thumb doesn't move him")
	_screen_drag(thumb + Vector2(30, 0))
	await _frames(20)
	_check(player.velocity.x == speed, "runs right")
	# The center stays put, even with the thumb far past the edge.
	_screen_drag(thumb + Vector2(-250, 0))
	await _frames(25)
	_check(player.velocity.x == -speed, "runs left")
	_check((await _stick_center(stick)).is_equal_approx(thumb), "the center doesn't follow the thumb")
	_screen_touch(thumb + Vector2(-250, 0), false)
	await _frames(12)
	_check(player.velocity.x == 0.0, "stops when released")
	_check((await _stick_center(stick)).is_equal_approx(thumb), "stays where it was touched")
	# A touch inside its circle uses it where it is.
	_screen_touch(thumb + Vector2(-80, 0), true)
	await _frames(25)
	_check(player.velocity.x == -speed, "a touch inside the circle already runs")
	_check((await _stick_center(stick)).is_equal_approx(thumb), "and doesn't move the center")
	_screen_drag(thumb + Vector2(60, 0))
	await _frames(25)
	_check(player.velocity.x == speed, "turns when dragged across the center")
	_screen_touch(thumb + Vector2(60, 0), false)
	_check((await _stick_center(stick)).is_equal_approx(thumb), "still there after it")
	await _frames(12)
	# The next touch outside takes it somewhere else, even just past the edge.
	_screen_touch(thumb + Vector2(100, 0), true)
	_check((await _stick_center(stick)).is_equal_approx(thumb + Vector2(100, 0)), "moves just outside the circle")
	_screen_touch(thumb + Vector2(100, 0), false)
	rest = Vector2(view.x * 0.2, 400.0)
	_screen_touch(rest, true)
	_check((await _stick_center(stick)).is_equal_approx(rest), "moves to the next touch")
	_screen_touch(rest, false)
	_check((await _stick_center(stick)).is_equal_approx(rest), "and stays there")

	# The other half of the screen is not the stick's, nor is a button on this half.
	var right := Vector2(view.x * 0.6, 150.0)
	_screen_touch(right, true)
	_check((await _stick_center(stick)).is_equal_approx(rest), "the right half is free")
	_screen_touch(right, false)
	var wind: TouchScreenButton = touch.get_node("Jump")
	var wind_center: Vector2 = wind.position + touch.control_size(wind) / 2.0
	settings.set_touch("Jump", thumb - wind_center, 1.0)
	_screen_touch(thumb, true)
	_check((await _stick_center(stick)).is_equal_approx(rest), "a button in its half keeps its touches")
	_screen_touch(thumb, false)
	settings.reset_touch_layout()

	# Adjust Buttons still moves the stick's first spot; the touch area comes back after.
	rest = usual
	paused = true
	touch.start_editing()
	_check(stick.size == compact, "own size while editing")
	_screen_touch(rest, true)
	_screen_drag(rest + Vector2(40, -60))
	_screen_touch(rest + Vector2(40, -60), false)
	touch.finish_editing()
	paused = false
	_check((await _stick_center(stick)).is_equal_approx(rest + Vector2(40, -60)), "rests where it was dragged")
	_check(stick.size.x > compact.x, "half the screen again")
	# A stick moved to the right half takes that half.
	settings.set_touch("Joystick", Vector2(view.x * 0.6, 0), 1.0)
	_check(stick.position.x == view.x / 2.0, "works on the right half too")
	settings.reset_touch_layout()

	# On a computer with both, a click on that half still casts.
	_mouse_button(thumb, MOUSE_BUTTON_LEFT, true)
	await _frames(3)
	_mouse_button(thumb, MOUSE_BUTTON_LEFT, false)
	_check(await _wait_event("spell", "cast"), "mouse clicks go through")

	_screen_touch(thumb, true)
	_screen_touch(thumb, false)
	await _load(GAME)
	touch = current_scene.get_node("TouchControls")
	stick = touch.get_node("Joystick")
	_check(stick.size.x == view.x / 2.0, "kept after a reload")
	_check((stick.position + stick.initial_offset_ratio * stick.size).is_equal_approx(thumb), "at the same spot")
	settings.set_floating_stick(false)
	_check(touch.get_node("Joystick").size == compact, "off restores the fixed stick")
	settings.set_floating_stick(true)


## Where the stick is drawn, on the screen. VirtualJoystick doesn't tell, so a
## style on it takes note.
func _stick_center(stick: Control) -> Vector2:
	await _frames(2)
	return stick.position + stick.get_theme_stylebox("normal_joystick").center


class StickSpot extends StyleBox:
	var center := Vector2.ZERO

	func _draw(_canvas_item: RID, rect: Rect2) -> void:
		center = rect.get_center()


func _test_cast() -> void:
	await _load(GAME)
	var player := _player()
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	await _tap_action("attack")
	_check(await _wait_event("spell", "cast dir (1.00, 0.00)"), "cast facing right")
	_check(await _wait_event("spell", "fizzled"), "spell fizzles")
	# Holding the aim only aims: the line shows, nothing is cast.
	var caster: Node2D = player.get_node("FireCaster")
	Input.action_press("aim_left")
	await _frames(50)
	_check(caster.is_aiming(), "aiming while held")
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell" and "cast" in e[1]), "no cast while aiming")
	# Letting go casts once, in the aimed direction.
	Input.action_release("aim_left")
	_check(await _wait_event("spell", "cast dir (-1.00, 0.00)"), "cast left on release")
	await _frames(30)
	_check(not caster.is_aiming(), "aim line gone after release")
	var casts := events.filter(func(e): return e[0] == "spell" and "cast dir (-1.00" in e[1]).size()
	_check(casts == 1, "exactly one cast per release (got %d)" % casts)
	_check(player.get_node("AnimatedSprite2D").flip_h, "knight turned left")


func _test_fire_button() -> void:
	await _load(GAME)
	var before := _cast_count()  # events pile up across scenarios
	var player := _player()
	var caster: Node2D = player.get_node("FireCaster")
	var touch := current_scene.get_node("TouchControls")
	var button: TouchScreenButton = touch.get_node("Aim")
	var center: Vector2 = button.position + touch.control_size(button) / 2.0
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	# A tap, even with the finger sliding inside the button, casts ahead.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(-50, 0))
	await _frames(5)
	_check(not caster.is_aiming(), "no aim inside the button")
	_check(not button.get_node("Ring").visible, "no aim disc on a tap")
	_check(_cast_count() - before == 0, "nothing cast while held")
	_screen_touch(center + Vector2(-50, 0), false)
	_check(await _wait_event("spell", "cast dir (1.00, 0.00)"), "tap casts ahead")
	await _fire_ready()
	# Dragging out aims from the center; lifting the finger casts there.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(0, -150))
	await _frames(5)
	_check(caster.is_aiming(), "aiming outside the button")
	_check(button.get_node("Ring").visible and button.get_node("Crosshair").visible, "aim disc and crosshair shown")
	var crosshair: Vector2 = button.get_node("Crosshair").global_position
	_check(crosshair.distance_to(center + Vector2(0, -150)) < 1.0, "crosshair under the finger")
	_screen_drag(center + Vector2(0, -400))
	crosshair = button.get_node("Crosshair").global_position
	_check(crosshair.distance_to(center + Vector2(0, -156)) < 1.0, "crosshair stays on the disc's edge")
	_check(_cast_count() - before == 1, "nothing cast while aiming")
	_screen_touch(center + Vector2(0, -150), false)
	_check(await _wait_event("spell", "cast dir (0.00, -1.00)"), "casts where it was aimed")
	_check(not button.get_node("Ring").visible and button.self_modulate.a == 1.0, "disc gone after the cast")
	await _fire_ready()
	# Back onto the button: the line goes away and it is a plain tap again.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(-150, 0))
	await _frames(5)
	_screen_drag(center)
	await _frames(5)
	_check(not caster.is_aiming() and _cast_count() - before == 2, "aim dropped without casting")
	_screen_touch(center, false)
	_check(await _wait_event("spell", "cast dir (-1.00, 0.00)"), "casts ahead (now facing left)")
	await _fire_ready()
	# Drag and release within one frame.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(150, 0))
	_screen_touch(center + Vector2(150, 0), false)
	_check(await _wait_event("spell", "cast dir (1.00, 0.00)"), "fast flick casts")
	await _fire_ready()
	_check(_cast_count() - before == 4, "one cast per touch (got %d)" % (_cast_count() - before))
	# Pausing while aiming drops the aim and casts nothing.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(0, -150))
	await _frames(5)
	await _tap_action("pause")
	_check(paused, "paused while aiming")
	_screen_touch(center + Vector2(0, -150), false)
	await _tap_action("pause")
	await _frames(10)
	_check(not caster.is_aiming() and _cast_count() - before == 4, "pause drops the aim")
	_check(not button.get_node("Ring").visible, "pause hides the disc")


func _test_fire_cooldown() -> void:
	await _load(GAME)
	var player := _player()
	var fire: Node2D = player.get_node("FireCaster")
	var wind: Node2D = player.get_node("WindCaster")
	var button: Node2D = current_scene.get_node("TouchControls/Aim")
	await _wait_until(func(): return player.is_on_floor())
	_check(fire.cooldown_left() == 0.0, "ready at first")
	# As many taps as he can in 3 seconds.
	var before := _cast_count()
	for i in 45:
		fire.press()
		await _frames(2)
		fire.release(Vector2.RIGHT)
		await _frames(2)
	var casts := _cast_count() - before
	_check(casts == 6, "one shot each 0.5 s (got %d in 3 s)" % casts)
	# Held from right after a shot, it charges only from the end of the cooldown.
	await _fire_ready()
	fire.cast(Vector2.RIGHT)
	fire.press()
	await _frames(30)
	_check(fire.hold_time() == 0.0 and fire.cooldown_left() > 0.0, "not charging yet")
	_check(button._cooldown_drawn > 0.0 and button._drawn[3] > 0, "the button shows the wait")
	await _frames(40)
	_check(fire.charge() > 0.0 and fire.charge() < 0.6, "then it does (%.2f)" % fire.charge())
	_check(fire.cooldown_left() == 0.0 and button._cooldown_drawn == 0.0, "the button is clear again")
	fire.drop_button()
	# The wind is as it was.
	wind.cast(Vector2.DOWN)
	wind.press()
	await _frames(5)
	_check(wind.hold_time() > 0.0 and wind.cooldown_left() == 0.0, "the wind charges at once")
	wind.drop_button()
	# The Developer menu changes it.
	var settings := root.get_node("Settings")
	settings.set_tuning("fire/cooldown", 0.0)
	_check(fire.cooldown_left() == 0.0, "no cooldown")
	fire.cast(Vector2.RIGHT)
	_check(fire.cast(Vector2.RIGHT), "one right after the other")
	settings.reset_tuning(["fire/cooldown"] as Array[String])


## Three still slimes far from the level: one near on the right, one farther up on
## the left and one behind a wall, the nearest of all.
func _test_auto_aim() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var player := _player()
	var fire: Node2D = player.get_node("FireCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	var slimes := _level().get_node("Enemies").get_children().filter(func(e): return "speed" in e)
	var near: Node2D = slimes[0]
	var far: Node2D = slimes[1]
	var hidden: Node2D = slimes[2]
	for slime: Node2D in [near, far, hidden]:
		slime.speed = 0.0
	near.global_position = start + Vector2(70, 0)
	far.global_position = _add_block(start + Vector2(-90, -32), Vector2(24, 8))
	hidden.global_position = _add_block(start + Vector2(0, -52), Vector2(40, 8))
	player.global_position = start
	player.velocity = Vector2.ZERO
	player.get_node("Camera2D").limit_top = -10000000
	await _frames(60)  # the camera catches up
	var to := func(slime: Node2D) -> Vector2:
		return (slime.global_position + Vector2(0, -6) - fire.global_position).normalized()
	fire.sprite.flip_h = true
	settings.set_fire_auto_aim(false)
	_check(fire.cast_direction() == Vector2.LEFT, "off: the way he faces")
	settings.set_fire_auto_aim(true)
	_check(fire.cast_direction().is_equal_approx(to.call(near)), "the nearest that isn't behind a wall")
	_check(player.get_node("WindCaster").cast_direction() == Vector2.DOWN, "the wind still goes down")

	# Quick: a key and the touch button.
	await _tap_action("attack")
	_check(await _wait_event("spell", "burst at") and "hit 1" in events[cursor - 1][1], "quick fire hits")
	_check(near.health == near.max_health - 25, "the near slime was hit")
	await _wait_until(func(): return not near.is_stunned())
	near.global_position = start + Vector2(70, 0)
	fire.sprite.flip_h = true
	await _fire_ready()
	fire.press()
	fire.release(Vector2.ZERO)
	_check(await _wait_event("spell", "cast dir") and _cast_dir(events[cursor - 1][1]).x > 0.9, "touch tap: to the slime")
	await _wait_until(func(): return near.health == near.max_health - 50)
	await _wait_until(func(): return not near.is_stunned())

	# Aiming by hand wins.
	await _fire_ready()
	_press_vector("aim", Vector2.UP)
	await _frames(3)
	_check(fire.cast_direction() == Vector2.UP, "the player's aim wins")
	_press_vector("aim", Vector2.ZERO)
	await _frames(40)

	# Charging: the line follows the target, which changes when the near one goes.
	Input.action_press("attack")
	await _frames(30)
	_check(fire.shows_line() and fire._line_dir.is_equal_approx(to.call(near)), "the line shows the target")
	near.global_position = start + Vector2(400, 0)  # off the screen
	await _frames(50)
	_check(fire._line_hits and fire._line_dir.angle_to(to.call(far)) < -0.01,
		"off the screen it doesn't count: the far one, over the edge that covers its middle")
	cursor = events.size()
	Input.action_release("attack")
	_check(await _wait_event("spell", "burst at"), "charged fire bursts")
	_check(far.is_dead or far.health < far.max_health, "the far slime was hit")

	# Nobody to hit: the way he faces.
	far.global_position = start + Vector2(-400, 0)
	await _fire_ready()
	fire.sprite.flip_h = false
	_check(fire.cast_direction() == Vector2.RIGHT, "nobody in reach: ahead")
	settings.load_settings()


func _test_auto_aim_option() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	await _tap_action("pause")
	var menu := current_scene.get_node("PauseMenu")
	menu.get_node("CenterContainer/VBoxContainer/OptionsButton").pressed.emit()
	var button: Button = menu.get_node("%AutoAimButton")
	_check(button.text == "Fire Auto-Aim: On" and button.button_pressed and settings.fire_auto_aim, "on by default")
	button.button_pressed = false
	_check(button.text == "Fire Auto-Aim: Off" and not settings.fire_auto_aim, "switched off")
	menu.get_node("%BackButton").pressed.emit()
	_check(await _wait_event("settings", "saved"), "saved on back")
	await _load(GAME)
	button = current_scene.get_node("PauseMenu").get_node("%AutoAimButton")
	_check(not settings.fire_auto_aim and not button.button_pressed and button.text == "Fire Auto-Aim: Off",
		"kept after a reload")
	button.button_pressed = true
	_check(settings.fire_auto_aim, "switched back on")


func _test_wind_button() -> void:
	await _load(GAME)
	var before := _cast_count()
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	var ground := player.global_position.y
	var caster: Node2D = player.get_node("WindCaster")
	var touch := current_scene.get_node("TouchControls")
	var button: TouchScreenButton = touch.get_node("Jump")
	var center: Vector2 = button.position + touch.control_size(button) / 2.0
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	await _frames(5)
	# A tap casts at the ground when the finger lifts; the press does nothing.
	_screen_touch(center, true)
	_check(await _jump_top(ground, 20) < 1.0, "no jump on the press")
	_check(_cast_count() == before, "nothing cast while held")
	_screen_touch(center, false)
	_check(await _wait_event("spell", "cast dir (0.00, 1.00) WindSpell"), "tap casts wind down")
	var lift := await _jump_top(ground, 30)
	_check(lift > 42.0, "which lifts him like a jump (%.1f)" % lift)
	await _wait_until(func(): return player.is_on_floor())
	await _frames(5)
	# Dragging out aims, with his feet on the ground.
	_screen_touch(center, true)
	_screen_drag(center + Vector2(-150, 0))
	_check(await _jump_top(ground, 10) < 1.0, "no hop when aiming")
	_check(caster.is_aiming() and not player.get_node("FireCaster").is_aiming(), "aims the wind only")
	_check(button.get_node("Ring").visible, "aim disc shown")
	_screen_touch(center + Vector2(-150, 0), false)
	_check(await _wait_event("spell", "cast dir (-1.00, 0.00) WindSpell"), "casts wind on release")
	await _frames(25)
	# The wind is how he gets up on touch: running, down and far enough for the
	# gaps the levels have.
	Input.action_press("move_right")
	await _frames(20)
	var x := player.global_position.x
	_screen_touch(center, true)
	_screen_drag(center + Vector2(0, 150))
	await _frames(2)
	x = player.global_position.x
	_screen_touch(center + Vector2(0, 150), false)
	_check(await _wait_event("player", "pushed"), "shot at the ground lifts him")
	_check(player.velocity.x > 120.0, "without losing his run (%.0f)" % player.velocity.x)
	var top := await _jump_top(ground, 30)
	_check(top > 42.0, "as high as a jump (%.1f)" % top)
	await _wait_until(func(): return player.is_on_floor())
	Input.action_release("move_right")
	var dx := player.global_position.x - x
	_check(dx > 75.0, "far enough for the level (%.0f)" % dx)
	_check(_cast_count() - before == 3, "one cast per touch")


## The highest point above `ground` over the next frames.
func _jump_top(ground: float, frames: int) -> float:
	var top := 0.0
	for i in frames:
		await physics_frame
		top = maxf(top, ground - _player().global_position.y)
	return top


func _test_wind_push() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	# A long flat strip of its own.
	var start := _add_block(Vector2(0, -2000), Vector2(800, 16))
	slime.global_position = start
	player.global_position = start + Vector2(-40, 0)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	await _charged_cast("wind_aim_right")
	_check(await _wait_event("spell", "WindSpell"), "wind cast")
	_check(await _wait_event("slime", "Slime knocked back (4"), "strong push")
	_check(await _wait_event("slime", "Slime landed"), "lands")
	var dx := slime.global_position.x - start.x
	_check(dx > 120.0, "thrown far away (dx=%.1f)" % dx)
	_check(slime.health == slime.max_health and not slime.health_bar.visible, "not hurt")
	# No damage: it never shows the hurt reaction, which has red frames...
	var sprite: AnimatedSprite2D = slime.get_node("AnimatedSprite2D")
	_check(sprite.animation == &"default", "no hurt animation (%s)" % sprite.animation)
	# ...and a hurt slime thrown by the wind gets over it once it lands.
	slime.global_position = start
	slime.take_hit(34)
	slime.take_hit(0, null, Vector2(200, -300))
	_check(sprite.animation == &"hit", "hurt by the fire")
	_check(await _wait_event("slime", "Slime landed"), "lands again")
	await _frames(3)
	_check(not slime.is_stunned() and sprite.animation == &"default", "back to normal after landing")


func _test_burst_area() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	# A row of slimes: 0 is hit, 1 and 2 are near it, 3 is far. `below` is near,
	# but under the ground.
	var slimes: Array[Node2D] = []
	var scene: PackedScene = load("res://enemies/slime/slime.tscn")
	for i in 5:
		var slime: Node2D = scene.instantiate()
		slime.speed = 0.0
		_level().add_child(slime)
		slimes.append(slime)
	var below: Node2D = slimes.pop_back()
	var spots := [60, 82, 98, 150]
	for action: String in ["attack"]:
		for charged: bool in [false, true]:
			for i in 4:
				slimes[i].global_position = start + Vector2(spots[i], 0)
				slimes[i].health = 100
			below.global_position = start + Vector2(60, 34)
			below.health = 100
			player.global_position = start + Vector2(-60, 0)
			player.animated_sprite.flip_h = false
			await _wait_until(func(): return player.is_on_floor())
			await _frames(5)
			if charged:
				await _charged_cast(action)
			else:
				await _tap_action(action)
			var what := "%s %s" % ["charged" if charged else "quick", action]
			_check(await _wait_event("spell", "hit %d" % (3 if charged else 1)), what + ": how many are in the burst")
			# The dead ones are gone after half a second.
			await _frames(20)
			var hurt: Array = slimes.map(func(s): return s.max_health - s.health)
			var moved: Array = []
			for i in 4:
				moved.append(slimes[i].global_position.x - start.x - spots[i])
			_check(hurt == ([75, 75, 75, 0] if charged else [25, 0, 0, 0]), "%s damage %s" % [what, hurt])
			_check(moved[3] == 0.0 and below.health == 100 and below.global_position.x == start.x + 60,
				what + ": not the far one, nor through the ground")
			_check(player.can_act() and player.health == player.stats.max_health, what + ": the knight is out of reach")


## Switches off what happens to a thrown slime when it hits a wall or another slime.
func _harmless_slams(on: bool) -> void:
	var settings := root.get_node("Settings")
	if on:
		settings.set_tuning("wind/slam_min_speed", 9999.0)
	else:
		settings.reset_tuning(["wind/slam_min_speed"] as Array[String])


func _add_slime(at: Vector2) -> Node2D:
	var slime: Node2D = load("res://enemies/slime/slime.tscn").instantiate()
	slime.speed = 0.0
	slime.position = at
	_level().add_child(slime)
	return slime


func _test_wind_slam() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(600, 16))
	_add_block(start + Vector2(100, -40), Vector2(20, 80))  # its face at x = 90
	# Charged or not, where the slime is, and the damage.
	for case: Array in [[false, 65, 34], [true, 65, 67], [false, -20, 0]]:
		var what := "%s at %d" % ["charged" if case[0] else "quick", case[1]]
		var slime := _add_slime(start + Vector2(case[1], 0))
		player.global_position = start + Vector2(case[1] - 25, 0)
		player.velocity = Vector2.ZERO
		await _frames(30)
		if case[0]:
			await _charged_cast("wind_aim_right")
		else:
			await _tap_action("wind_aim_right")
		_check(await _wait_event("slime", "landed"), what + ": lands")
		_check(slime.max_health - slime.health == case[2], "%s: %d damage" % [what, slime.max_health - slime.health])
		await _frames(8)
		_check(slime.is_stunned() == (case[2] > 0), what + ": stays stunned only if it hit the wall")
		_check(slime.global_position.x < start.x + 85.0, what + ": outside the wall")
		slime.free()
	# The fire's push does nothing of this.
	var burnt := _add_slime(start + Vector2(75, 0))
	await _frames(2)
	burnt.take_hit(34, null, Vector2(300, -160))
	_check(await _wait_event("slime", "landed"), "lands after the fire")
	_check(burnt.health == 66, "only the fire's own damage (hp %d)" % burnt.health)
	burnt.free()
	# Thorns kill what the wind throws on them.
	var thorns: Node2D = load("res://objects/thorns.tscn").instantiate()
	thorns.position = start + Vector2(-150, 0)
	thorns.scale.x = 4.0
	_level().add_child(thorns)
	var pricked := _add_slime(start + Vector2(-100, 0))
	player.global_position = start + Vector2(-75, 0)
	await _frames(30)
	await _tap_action("wind_aim_left")
	_check(await _wait_event("slime", "fell on thorns"), "falls on the thorns")
	_check(pricked.is_dead, "and dies")
	_check(await _wait_event("slime", "popped"), "with the usual death")


func _test_wind_bump() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	player.global_position = start
	await _frames(30)
	# The first two are in the cone, the others beyond it.
	var slimes: Array[Node2D] = []
	for x: int in [30, 70, 135, 200]:
		slimes.append(_add_slime(start + Vector2(x, 0)))
	await _frames(5)
	await _charged_cast("wind_aim_right")
	await _frames(120)
	var hurt := slimes.map(func(s): return s.max_health - s.health)
	print("  hurt: ", hurt)
	# The third is hit once, and once more is hurt by hitting the last one.
	_check(hurt[2] == 68 and hurt[3] == 34, "the ones beyond the cone fall like bowling pins: %s" % [hurt])
	_check(hurt[0] + hurt[1] == 34, "and the one that hit them is hurt once: %s" % [hurt])
	_check(slimes[2].global_position.x > start.x + 175.0, "and thrown too (%.0f)" % (slimes[2].global_position.x - start.x))
	for slime in slimes:
		slime.free()
	# A group that the same wind throws flies together, without hurting each other.
	slimes.clear()
	for x: int in [20, 32, 44, 60, 75, 90]:
		slimes.append(_add_slime(start + Vector2(x, 0)))
	await _frames(5)
	await _charged_cast("wind_aim_right")
	await _frames(120)
	hurt = slimes.map(func(s): return s.max_health - s.health)
	_check(hurt.max() == 0, "together: %s" % [hurt])


func _test_wind_deflect() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	player.global_position = start
	await _frames(30)
	# Aim, where the projectile is, and where it goes.
	for case: Array in [
			["wind_aim_right", Vector2(28, -6), Vector2.RIGHT],
			["wind_aim_right", Vector2(-28, -6), null],
			["attack_wind", Vector2(-14, -4), Vector2(-1.0, -0.2).normalized()]]:
		var shot := FakeShot.new()
		shot.position = start + case[1]
		shot.add_to_group("enemy_projectiles")
		_level().add_child(shot)
		await _tap_action(case[0])
		await _frames(40)
		var expected: Array = [case[2]] if case[2] else []
		_check(shot.ways.size() == expected.size() and (expected.is_empty() or shot.ways[0].is_equal_approx(expected[0])),
			"%s at %s: %s" % [case[0], case[1], shot.ways])
		shot.free()
		await _wait_until(func(): return player.is_on_floor())


## Slimes around him, on the floor and in the air: which ones each cone gets.
func _test_wind_cone() -> void:
	await _load(GAME)
	_harmless_slams(true)  # only what the wind itself reaches
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	_add_block(start + Vector2(-50, -20), Vector2(8, 40))
	var scene: PackedScene = load("res://enemies/slime/slime.tscn")
	var spots := {
		near = Vector2(24, 0), middle = Vector2(60, 0), end = Vector2(90, 0), far = Vector2(125, 0),
		high = Vector2(45, -50), behind = Vector2(-24, 0), walled = Vector2(-70, 0),
	}
	for case: Array in [
			["wind_aim_right", false, ["near"]],
			["wind_aim_right", true, ["near", "middle", "end"]],
			["wind_aim_left", true, ["behind"]]]:
		var slimes := {}
		for spot: String in spots:
			var slime: Node2D = scene.instantiate()
			slime.speed = 0.0
			slime.position = start + spots[spot]
			_level().add_child(slime)
			slimes[spot] = slime
		player.global_position = start
		player.velocity = Vector2.ZERO
		player._invulnerable_left = 99.0
		await _wait_until(func(): return player.is_on_floor())
		await _frames(20)
		if case[1]:
			await _charged_cast(case[0])
		else:
			await _tap_action(case[0])
		await _frames(12)  # until the wind gets to the end
		var pushed := spots.keys().filter(func(spot): return slimes[spot].is_stunned()).map(func(spot): return String(spot))
		var what := "%s %s" % ["charged" if case[1] else "quick", case[0]]
		_check(pushed == case[2], "%s pushes %s" % [what, pushed])
		await _frames(40)
		for spot: String in case[2]:
			var dx: float = slimes[spot].global_position.x - start.x - spots[spot].x
			_check(dx * signf(spots[spot].x) > (10.0 if spot == "behind" else 35.0), "%s: %s thrown away (%.0f)" % [what, spot, dx])
			_check(slimes[spot].health == slimes[spot].max_health, what + ": not hurt")
		for slime: Node2D in slimes.values():
			slime.free()
	_harmless_slams(false)


## Neither all at once nor behind the drawing: near ones first, each when the
## front touches it, on the cone and on the ground.
func _test_wind_pace() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	var scene: PackedScene = load("res://enemies/slime/slime.tscn")
	# How it is aimed, how high he is, and where the slimes are.
	for case: Array in [
			["wind_aim_right", 0.0, [20, 50, 90]],
			["attack_wind", 0.0, [16, 35, 54]],
			# From up here, all three are beside the cone.
			["attack_wind", 60.0, [50, 54, 57]]]:
		var what := "%s from %.0f px" % [case[0], case[1]]
		player.global_position = start
		player.velocity = Vector2.ZERO
		player._invulnerable_left = 99.0
		await _frames(30)
		var slimes: Array[Node2D] = []
		for x: int in case[2]:
			var slime: Node2D = scene.instantiate()
			slime.speed = 0.0
			slime.position = start + Vector2(x, 0)
			_level().add_child(slime)
			slimes.append(slime)
		Input.action_press(case[0])
		await _frames(90)
		if case[1]:
			player.global_position = start - Vector2(0, case[1])
			player.velocity = Vector2.ZERO
		Input.action_release(case[0])
		var times: Array[int] = []
		times.resize(slimes.size())
		times.fill(-1)
		var ground: bool = case[0] == "attack_wind"
		var spread_from := -1
		for i in 40:
			await physics_frame
			var cones := player.get_parent().find_children("*", "WindCone", false, false)
			var splashes := player.get_parent().find_children("*", "WindSplash", false, false)
			if spread_from < 0 and splashes:
				spread_from = i
			var drawn := 0.0
			if ground and splashes:
				drawn = splashes[-1].reach * splashes[-1].front(splashes[-1]._age)
			elif not ground and cones:
				drawn = 96.0 * cones[-1].front(cones[-1]._age)
			for k in slimes.size():
				if times[k] < 0 and slimes[k].is_stunned():
					times[k] = i
					# One frame of the game is up to 14 px of wind at the start.
					_check(absf(case[2][k] - 6.0 - drawn) < 16.0 or drawn > case[2][k] - 6.0 and k == 0,
						"%s: slime at %d thrown with the wind at %.0f" % [what, case[2][k], drawn])
		print("  %s: thrown at frames %s, spread from %d" % [what, times, spread_from])
		_check(times[0] >= 0 and times[0] <= times[1] and times[1] < times[2], "%s: one after the other %s" % [what, times])
		if case[1]:
			_check(spread_from > 0 and times[0] >= spread_from, what + ": spreads once the wind is down there")
		for slime in slimes:
			slime.free()
		await _wait_until(func(): return player.is_on_floor())


## Down at the ground, without aiming: the slimes beside him are thrown away too.
func _test_wind_spread() -> void:
	await _load(GAME)
	_harmless_slams(true)  # only what the wind itself reaches
	var settings := root.get_node("Settings")
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(400, 16))  # -200 to 200
	_add_block(start + Vector2(130, -20), Vector2(8, 40))
	_add_block(start + Vector2(-240, 8), Vector2(50, 16))  # -265 to -215
	var scene: PackedScene = load("res://enemies/slime/slime.tscn")
	# Where he stands, charged, the slimes around him and which ones are thrown;
	# then how far the strip gets to the left and to the right.
	for case: Array in [
			[0.0, false, {-20: true, 20: true, 32: false}, 18.0, 18.0],
			[0.0, true, {-50: true, -20: true, 20: true, 50: true, 66: false}, 52.0, 52.0],
			[100.0, true, {-40: true, 15: true, 42: false}, 52.0, 26.0],
			# Past the ledge, onto the platform across the gap.
			[-180.0, true, {-45: true, -14: true, 40: true}, 52.0, 52.0]]:
		var slimes := {}
		player.global_position = start + Vector2(case[0], 0)
		player.velocity = Vector2.ZERO
		player._invulnerable_left = 99.0
		for x: int in case[2]:
			var slime: Node2D = scene.instantiate()
			slime.speed = 0.0
			slime.position = player.global_position + Vector2(x, 0)
			_level().add_child(slime)
			slimes[x] = slime
		await _frames(20)
		var what := "at %.0f, charged %s" % [case[0], case[1]]
		Input.action_press("attack_wind")
		await _frames(90 if case[1] else 3)
		if case[1]:
			_check(caster._line_strip.is_empty(), "its outline is hidden by default")
			settings.set_tuning("wind/show_spread", 1.0)
			await _frames(2)
			var strip: PackedVector2Array = caster.global_transform * caster._line_strip
			_check(strip.size() == 4 and absf(player.global_position.x - strip[0].x - case[3]) < 1.5
				and absf(strip[3].x - player.global_position.x - case[4]) < 1.5, "%s: strip %s" % [what, strip])
			settings.reset_tuning(["wind/show_spread"] as Array[String])
		Input.action_release("attack_wind")
		_check(await _wait_event("player", "pushed (0.0, -%s" % ("450" if case[1] else "300")), what + ": jumps as before")
		await _frames(2)
		var splash: Node = player.get_parent().find_children("*", "WindSplash", false, false).back()
		_check(splash != null and absf(splash.left - case[3]) < 1.5 and absf(splash.right - case[4]) < 1.5, what + ": drawn as far")
		await _frames(10)
		for x: int in slimes:
			_check(slimes[x].is_stunned() == case[2][x], "%s: slime at %d thrown %s" % [what, x, slimes[x].is_stunned()])
		await _frames(8)
		for x: int in slimes:
			if case[2][x]:
				_check((slimes[x].global_position.x - player.global_position.x - x) * signf(x) > 3.0, "%s: slime at %d away from him" % [what, x])
				_check(slimes[x].health == slimes[x].max_health, "not hurt")
		await _wait_until(func(): return player.is_on_floor())
		for slime: Node2D in slimes.values():
			slime.free()
	# Turned off in the Developer menu.
	settings.set_tuning("wind/spread_reach", 0.0)
	_check(caster._probe.spread(caster.get_world_2d(), {contact = start, normal = Vector2.UP}, 0.0).is_empty(), "0 = no spread")
	settings.reset_tuning(["wind/spread_reach"] as Array[String])
	_harmless_slams(false)


## The preview is what will happen: the same outline, end and recoil.
func _test_wind_preview() -> void:
	await _load(GAME)
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	_add_block(start + Vector2(50, -34), Vector2(16, 28))
	_add_block(start + Vector2(-60, -8), Vector2(16, 16))
	var recoils := {}
	for degrees: float in [0, 8, 15, 30, 45, 90, 135, 172, 180, 200, 270, 325]:
		for charged: bool in [false, true]:
			player.global_position = start
			player.velocity = Vector2.ZERO
			await _frames(35)
			var way := Vector2.from_angle(deg_to_rad(degrees))
			_press_vector("wind_aim", way)
			await _frames(90 if charged else 3)
			var area: PackedVector2Array = caster.global_transform * caster._line_area
			var origin := caster.global_position
			var recoil: Vector2 = caster._line_recoil
			_check(area.size() > 3 and area[0].distance_to(origin) < 0.1, "a cone from the knight")
			for point in area:
				_check(point.y < start.y + 0.1, "cut by the ground")
			_press_vector("wind_aim", Vector2.ZERO)
			var from := events.size()
			var drawn: Array[Node] = []
			for i in 3:
				await physics_frame
				if drawn.is_empty():
					drawn = player.get_parent().find_children("*", "WindCone", false, false)
			_check(drawn.size() == 1, "one cone drawn")
			if drawn.size() == 1 and charged:
				var off := 0.0
				for i in area.size():
					off = maxf(off, (drawn[0].position + drawn[0]._points[i]).distance_to(area[i]))
				_check(off < 1.0, "%d degrees: drawn where the preview was (off by %.1f)" % [degrees, off])
			var pushes := events.slice(from).filter(func(e): return e[0] == "player" and "pushed" in e[1])
			_check(pushes.size() == (1 if recoil else 0), "%d degrees: thrown only if the preview says so" % degrees)
			_check(recoil == Vector2.ZERO or recoil.normalized().is_equal_approx(-way), "the opposite way")
			recoils["%d %s" % [degrees, charged]] = recoil != Vector2.ZERO
	# Grazing the ground doesn't throw him; the block 52 px behind him is too far to,
	# even when the cone gets there.
	for flat in ["0 true", "8 true", "15 true", "180 false", "172 false", "180 true", "270 true"]:
		_check(not recoils[flat], flat + ": not thrown")
	for hit in ["30 false", "45 false", "90 false", "90 true", "135 true"]:
		_check(recoils[hit], hit + ": thrown")


## Slimes about to touch him, blown away: no damage and no knockback, wherever
## they are and even with a wall behind them.
func _test_wind_no_contact() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(400, 16))
	_add_block(start + Vector2(48, -20), Vector2(16, 40))
	var scene: PackedScene = load("res://enemies/slime/slime.tscn")
	for charged: bool in [false, true]:
		for distance: float in [14.0, 16.0, 20.0, 26.0]:
			for action: String in ["wind_aim_right", "attack_wind"]:
				player.global_position = start
				player.velocity = Vector2.ZERO
				await _frames(20)
				Input.action_press(action)
				await _frames(90 if charged else 3)
				var slime: Node2D = scene.instantiate()
				slime.direction = -1
				slime.position = start + Vector2(distance, 0)
				_level().add_child(slime)
				Input.action_release(action)
				var least := 0.0
				for i in 25:
					await physics_frame
					least = minf(least, player.global_position.x - start.x)
				var what := "%s, charged %s, slime at %.0f" % [action, charged, distance]
				_check(player.health == player.stats.max_health, what + ": not hurt")
				_check(least > -1.0, "%s: not thrown back (%.1f)" % [what, least])
				slime.free()
				player.health = player.stats.max_health
				player._invulnerable_left = 0.0
				await _frames(30)
	# Once it lands it hurts again.
	var slime: Node2D = scene.instantiate()
	slime.speed = 0.0
	slime.position = start + Vector2(-60, 0)
	_level().add_child(slime)
	await _frames(3)
	slime.take_hit(0, null, Vector2(-50, -100))
	player.global_position = slime.global_position
	_check(await _wait_event("slime", "landed"), "lands")
	_check(await _wait_event("player", "took 15 damage"), "a landed slime hurts")


## Flies for real and compares every frame with the preview: in the open, against
## walls and ceilings, off ledges, running, and shot from the air.
func _test_wind_flight() -> void:
	await _load(GAME)
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(400, 16))
	_add_block(start + Vector2(130, -40), Vector2(16, 80))  # a wall
	_add_block(start + Vector2(-110, -66), Vector2(60, 16))  # a ceiling, and a ledge over it
	_add_block(start + Vector2(-400, 60), Vector2(300, 16))  # lower ground
	var worst := 0.0
	var landed := 0
	for x: float in [0.0, -60.0, 95.0, -185.0]:
		for degrees: float in [90, 60, 40, 125, 150, 270]:
			for charged: bool in [false, true]:
				for run: float in [0.0, 1.0, -1.0]:
					_bot_move(0.0)
					player.global_position = start + Vector2(x, 0)
					player.velocity = Vector2.ZERO
					await _frames(20)
					_press_vector("wind_aim", Vector2.from_angle(deg_to_rad(degrees)))
					# The charge is set, not waited for.
					await _frames(2)
					if charged:
						caster._hold_time = 5.0
					_bot_move(run)
					await _frames(2)
					var flight: PackedVector2Array = player.predict_flight(caster._line_recoil) if caster._line_recoil else PackedVector2Array()
					var recoil: Vector2 = caster._line_recoil
					caster.cancel()
					_press_vector("wind_aim", Vector2.ZERO)
					if flight.size() < 10:
						await _frames(5)
						continue
					# Thrown right now: a real cast leaves a frame or two later, which near
					# a corner can be the difference between clearing it and not.
					player.push(recoil)
					var off := 0.0
					for i in range(1, flight.size()):
						await process_frame  # after this frame's physics
						off = maxf(off, player.global_position.distance_to(flight[i]))
					if flight.size() < 180:
						landed += 1
						if not player.is_on_floor():
							await process_frame  # it stops where he starts to slide
						_check(player.is_on_floor() or player.slide_side(), "x %.0f, %.0f degrees, run %.0f: lands when predicted" % [x, degrees, run])
					_check(off < 2.0, "x %.0f, %.0f degrees, charged %s, run %.0f: off by %.1f px" % [x, degrees, charged, run, off])
					worst = maxf(worst, off)
	_bot_move(0.0)
	print("  %d flights, off by %.1f px at most" % [landed, worst])
	_check(landed > 60, "%d flights" % landed)
	# Off a moving platform he keeps its speed.
	var platform: Node2D = load("res://objects/platform.tscn").instantiate()
	current_scene.add_child(platform)
	platform.set_script(null)
	platform.position = start + Vector2(-20, -200)
	player.global_position = platform.position + Vector2(0, -5)
	player.velocity = Vector2.ZERO
	for i in 40:
		platform.position.x += 1.0
		await physics_frame
	_check(player.is_on_floor() and player.get_platform_velocity().x > 50.0, "rides it")
	var ride: PackedVector2Array = player.predict_flight(Vector2(0, -300))
	player.push(Vector2(0, -300))
	for i in range(1, 12):
		platform.position.x += 1.0
		await process_frame
		_check(player.global_position.distance_to(ride[i]) < 2.0, "off the platform, frame %d: %s, not %s" % [i, player.global_position, ride[i]])
	platform.free()
	# And a real cast, standing still, from letting go to landing.
	for degrees: float in [90, 45, 135]:
		player.global_position = start
		player.velocity = Vector2.ZERO
		await _frames(20)
		_press_vector("wind_aim", Vector2.from_angle(deg_to_rad(degrees)))
		await _frames(90)
		var drawn: PackedVector2Array = caster.global_transform * caster._flight
		_press_vector("wind_aim", Vector2.ZERO)
		await _wait_event("player", "pushed")
		await _frames(5)
		await _wait_until(func(): return player.is_on_floor() or player.slide_side())
		var miss := (player.global_position + Vector2(0, -6)).distance_to(drawn[-1])
		_check(miss < 3.0, "%.0f degrees: lands in the ring (off by %.1f)" % [degrees, miss])
	player.global_position = start
	await _frames(5)
	var from := Time.get_ticks_usec()
	for i in 100:
		player.predict_flight(Vector2(318, -318))
	print("  prediction takes %.2f ms" % ((Time.get_ticks_usec() - from) / 100000.0))


## In the air only the ground within reach throws him in full; the rest is `air_recoil`. And from the very edge of a platform it still works.
func _test_wind_air() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var player := _player()
	settings.set_tuning("wind/air_recoil", 0.0)
	var start := _add_block(Vector2(0, -2000), Vector2(200, 16))
	for case: Array in [[8.0, false, true], [20.0, false, false], [8.0, true, true], [20.0, true, false], [80.0, true, false]]:
		player.global_position = start - Vector2(0, 300)
		player.velocity = Vector2.ZERO
		if case[1]:
			Input.action_press("attack_wind")
			for i in 90:
				player.global_position = start - Vector2(0, 300)
				player.velocity = Vector2.ZERO
				await physics_frame
		player.global_position = start - Vector2(0, case[0])
		player.velocity = Vector2.ZERO
		# Not a step off a ledge: no coyote time.
		await _frames(2)
		player._off_floor_time = INF
		player.global_position = start - Vector2(0, case[0])
		player.velocity = Vector2.ZERO
		await _tap_action("attack_wind")
		await _frames(2)
		_check((player.velocity.y < -200.0) == case[2], "%.0f px up, charged %s: thrown %s (%.0f)" % [
			case[0], case[1], case[2], player.velocity.y])
		await _wait_until(func(): return player.is_on_floor())
		await _frames(20)
	# By default, half of it anywhere in the air.
	settings.reset_tuning(["wind/air_recoil"] as Array[String])
	for case: Array in [[0.0, 150.0], [1.0, 225.0]]:
		player.global_position = start - Vector2(0, 300)
		player.velocity = Vector2.ZERO
		player._air_pushes = 0
		await _frames(20)
		player.get_node("WindCaster").cast(Vector2.DOWN, case[0])
		_check(await _wait_event("player", "pushed (0.0, -%.1f)" % case[1]), "charge %.0f: half the push in the air" % case[0])
	await _frames(20)
	# Once until he lands: after a jump with the wind, one more push and no other.
	player.global_position = start
	player.velocity = Vector2.ZERO
	await _frames(20)
	player.get_node("WindCaster").cast(Vector2.DOWN, 0.0)
	_check(await _wait_event("player", "pushed (0.0, -300.0)"), "jumps with the wind")
	for again: bool in [true, false]:
		await _frames(18)
		var from := events.size()
		player.get_node("WindCaster").cast(Vector2.DOWN, 0.0)
		await _frames(3)
		_check(not player.is_on_floor(), "still in the air")
		_check(events.slice(from).any(func(e): return "pushed (0.0, -150.0)" in e[1]) == again,
			"%s in the air" % ("one push" if again else "no more pushes"))
	_check(player._air_pushes == 1, "used up")
	await _wait_until(func(): return player.is_on_floor())
	await _frames(20)
	_check(player._air_pushes == 0, "back once he lands")
	settings.set_tuning("wind/air_recoil", 1.0)
	player.global_position = start - Vector2(0, 300)
	player.velocity = Vector2.ZERO
	await _tap_action("attack_wind")
	await _frames(2)
	_check(player.velocity.y < -200.0, "with air recoil he flies anywhere (%.0f)" % player.velocity.y)
	settings.reset_tuning(["wind/air_recoil"] as Array[String])
	for side: float in [-1.0, 1.0]:
		player.global_position = start + Vector2(side * 104.0, 0)
		player.velocity = Vector2.ZERO
		await _frames(20)
		_check(player.is_on_floor(), "standing on the edge (x %.1f)" % player.global_position.x)
		await _tap_action("attack_wind")
		_check(await _jump_top(start.y, 30) > 42.0, "jumps from the edge")


## Off a ledge with nothing under him: in time the wind throws him, once, almost as
## high as from the floor. Too late, aimed ahead or after a jump, it doesn't.
func _test_wind_coyote() -> void:
	await _load(GAME)
	root.get_node("Settings").set_tuning("wind/air_recoil", 0.0)
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(100, 16))
	var ahead_down := Vector2.from_angle(deg_to_rad(45))
	# Frames after the ledge, direction, charge, thrown.
	for case: Array in [[1, Vector2.DOWN, 0.0, true], [7, Vector2.DOWN, 0.0, true], [7, Vector2.DOWN, 1.0, true],
			[7, ahead_down, 1.0, true], [12, Vector2.DOWN, 0.0, false], [12, Vector2.DOWN, 1.0, false],
			[3, Vector2.RIGHT, 1.0, false], [3, Vector2.from_angle(deg_to_rad(15)), 1.0, false]]:
		player.global_position = start + Vector2(30, 0)
		player.velocity = Vector2.ZERO
		await _frames(20)
		_bot_move(1.0)
		_check(await _wait_event("player", "left floor"), "walked off the ledge")
		await _frames(case[0])
		var from := player.global_position.y
		caster.cast(case[1], case[2])
		await _frames(2)
		_check((player.velocity.y < -200.0) == case[3], "%s: %.0f" % [case, player.velocity.y])
		if case[3] and case[1] == Vector2.DOWN:
			var top := await _jump_top(from, 40)
			_check(top > (90.0 if case[2] else 38.0), "%s: rises %.1f px" % [case, top])
			# Falling again, a second one finds no floor.
			await _wait_until(func(): return player.velocity.y > 0.0)
			caster.cast(Vector2.DOWN, 0.0)
			await _frames(2)
			_check(player.velocity.y > 0.0, "%s: only once" % [case])
		_bot_move(0.0)
	# The preview knows it: the flight shows in time, not later.
	player.global_position = start + Vector2(30, 0)
	player.velocity = Vector2.ZERO
	await _frames(20)
	Input.action_press("attack_wind")
	await _frames(40)
	_bot_move(1.0)
	await _wait_event("player", "left floor")
	await _frames(3)
	_check(caster._line_recoil != Vector2.ZERO, "the preview shows the flight")
	await _frames(12)
	_check(caster._line_recoil == Vector2.ZERO, "and stops when it is too late")
	caster.cancel()
	Input.action_release("attack_wind")
	# A jump uses it up.
	_bot_move(0.0)
	player.global_position = start
	player.velocity = Vector2.ZERO
	await _frames(20)
	await _tap_action("jump")
	_check(player.off_floor_time() == INF, "no coyote time after a jump")
	root.get_node("Settings").reset_tuning(["wind/air_recoil"] as Array[String])


func _test_charge() -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -2000), Vector2(1000, 16))
	await _wait_until(func(): return player.is_on_floor())
	var caster: Node2D = player.get_node("FireCaster")
	var touch := current_scene.get_node("TouchControls")
	var button: TouchScreenButton = touch.get_node("Aim")
	var center: Vector2 = button.position + touch.control_size(button) / 2.0
	# Holding without aiming.
	_screen_touch(center, true)
	await _frames(12)
	_check(caster.charge() == 0.0, "no charge on a quick press")
	_check(not caster.shows_line(), "no line on a quick press")
	await _frames(30)
	_check(caster.shows_line() and not caster.is_aiming(), "line shown while charging ahead")
	_check(not button.get_node("Ring").visible, "but no aim disc")
	_check(caster.charge() > 0.3 and caster.charge() < 0.8, "charging (%.2f)" % caster.charge())
	_check(button._drawn[0] >= 0 and button._drawn[0] < button.LEVELS - 1, "it moves under the finger, no ring yet")
	_check(button._drawn[2] > 0 and button._drawn[2] < button.STEPS, "part of the button's rim is lit")
	_check(await _wait_event("spell", "FireCaster fully charged"), "full charge")
	await _frames(2)
	_check(button._drawn[0] == button.LEVELS - 1, "the ring beats around it")
	_screen_touch(center, false)
	_check(await _wait_event("spell", "cast dir (1.00, 0.00) FireSpell charge 1.00"), "charged cast ahead")
	_check(caster.charge() == 0.0, "charge spent")
	await _frames(2)
	_check(button._drawn[0] == -1, "the button is at rest again")
	var still: Array = button._drawn
	await _frames(12)
	_check(button._drawn[1] == still[1], "and doesn't move")
	_check(not caster.shows_line(), "line gone after the cast")
	await _frames(25)
	# Aiming keeps the charge, and so does going back onto the button.
	_screen_touch(center, true)
	await _frames(40)
	_screen_drag(center + Vector2(0, -150))
	await _frames(40)
	_check(caster.is_aiming() and caster.charge() == 1.0, "still charging while aiming")
	_screen_drag(center)
	await _frames(3)
	_check(not caster.is_aiming() and caster.charge() == 1.0, "aim dropped, charge kept")
	_check(caster.shows_line() and is_zero_approx(caster._line_end.y), "the line points ahead again")
	_screen_drag(center + Vector2(0, -150))
	await _frames(3)
	_screen_touch(center + Vector2(0, -150), false)
	_check(await _wait_event("spell", "cast dir (0.00, -1.00)"), "cast where it was aimed")
	var casts := events.filter(func(e): return e[0] == "spell" and "cast dir" in e[1])
	_check("charge 1.00" in casts[-1][1], "with the whole charge")
	await _frames(25)
	# Getting hurt loses the charge.
	_screen_touch(center, true)
	await _frames(80)
	player.take_damage(20)
	await _frames(3)
	_check(caster.charge() == 0.0, "lost when hurt")
	_check(not caster.shows_line(), "and so is the line")
	var before := _cast_count()
	_screen_touch(center, false)
	await _frames(5)
	_check(_cast_count() == before, "nothing cast while hurt")


## The sheet and the numbers come from tools/hero/bake.py.
func _test_hero_poses() -> void:
	var poses: Dictionary = load("res://player/hero_frames.gd").get_script_constant_map()["POSES"]
	var sheet := Rect2(Vector2.ZERO, load("res://assets/sprites/hero_body.png").get_size())
	for title: String in poses:
		for data: Array in poses[title]:
			for at in [0, 6]:
				var part := Rect2(data[at], data[at + 1], data[at + 2], data[at + 3])
				_check(sheet.encloses(part), "%s outside the sheet" % title)
				_check("push" in title or data[at + 5] + data[at + 3] <= 37, "%s goes into the ground" % title)
	# Whatever his legs do, he can charge and cast in any direction.
	for legs: String in ["stand", "run0", "run1", "run2", "run3", "run4", "run5", "run6", "run7", "push", "tuck", "apex", "fall", "slide"]:
		_check(poses["charge_" + legs].size() == (5 if legs.begins_with("run") else 19), "charge " + legs)
		for direction: String in ["front", "up", "up_front", "down", "down_front", "down_back", "back", "up_back"]:
			_check(poses["%s_%s" % [direction, legs]].size() == 7, "%s %s" % [direction, legs])


func _hero_ready() -> Node2D:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -2000), Vector2(3000, 16))
	await _wait_until(func(): return player.is_on_floor())
	await _frames(20)
	return player.get_node("AnimatedSprite2D/Hero")


func _test_hero_hands() -> void:
	var hero: Node2D = await _hero_ready()
	var player := _player()
	var fire: Node2D = player.get_node("FireCaster")
	var wind: Node2D = player.get_node("WindCaster")
	_check(hero.hands() == [1, 0], "one element in each hand: %s" % [hero.hands()])
	fire.press()
	await _frames(6)
	_check(hero.pose() == "idle" and hero.hands() == [1, 0], "nothing on a quick press")
	await _frames(24)
	_check(hero.pose() == "charge_stand" and hero.hands() == [0, 0], "charging fire: %s %s" % [hero.pose(), hero.hands()])
	# With both, the last one pressed.
	wind.press()
	await _frames(30)
	_check(hero.hands() == [1, 1], "then wind: %s" % [hero.hands()])
	wind.drop_button()
	fire.release(Vector2.UP)
	await _frames(3)
	_check(hero.pose() == "up_stand" and hero.hands() == [0, 0], "casting up: %s %s" % [hero.pose(), hero.hands()])
	await _frames(40)
	_check(hero.pose() == "idle" and hero.hands() == [1, 0], "back to one in each hand")
	# Quickly, one hand is enough and none changes its element.
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(1, -1).normalized()]:
		fire.cast(way)
		var spell: Node2D = player.get_parent().get_child(-1)
		var from: Vector2 = spell.to_global(spell._drawn_at())
		_check(from.distance_to(hero.cast_hand(Vector2.ZERO)) < 0.1, "%s: the fire leaves his hand (%s)" % [way, from])
		_check((from - player.cast_origin()).dot(way) > 5.0, "%s: which is on that side of him" % way)
		await _frames(3)
		_check(hero.pose().begins_with("fire_") and hero.hands() == [1, 0], "%s: one hand: %s %s" % [way, hero.pose(), hero.hands()])
		await _frames(5)
		_check(spell._drawn_at() == Vector2.ZERO, "%s: then on its way" % way)
		await _frames(40)
	wind.cast(Vector2.DOWN)
	await _frames(3)
	_check(hero.pose().begins_with("wind_down_") and hero.hands() == [1, 0], "the wind with the other: %s %s" % [hero.pose(), hero.hands()])
	await _frames(20)
	_check(not player.is_on_floor(), "in the air")
	fire.cast(Vector2.RIGHT)
	await _frames(3)
	_check(hero.pose().begins_with("fire_front_") and hero.hands() == [1, 0], "there too, one hand: %s %s" % [hero.pose(), hero.hands()])
	await _wait_until(func(): return player.is_on_floor())
	await _frames(30)
	fire.press()
	await _frames(30)
	player.take_damage(20)
	await _frames(3)
	_check(hero.hands() == [-1, -1], "out while hurt")
	await _wait_until(func(): return player.can_act())
	await _frames(3)
	_check(hero.hands() == [1, 0], "and lit again")


func _test_hero_facing() -> void:
	var hero: Node2D = await _hero_ready()
	var player := _player()
	var start := player.position
	var fire: Node2D = player.get_node("FireCaster")
	Input.action_press("move_right")
	await _frames(20)
	Input.action_press("wind_aim_left")
	Input.action_press("wind_aim_down")
	for i in 40:
		await process_frame
		if hero.side() < 0.0:
			break
	_check(hero.side() > 0.0 and hero.pose().begins_with("charge_run"), "charges looking ahead: " + hero.pose())
	Input.action_release("wind_aim_left")
	Input.action_release("wind_aim_down")
	await _wait_event("spell", "WindSpell")
	var turned := false
	var poses := {}
	for i in 40:
		await process_frame
		turned = turned or hero.side() < 0.0
		poses[hero.pose().get_slice("_", 1)] = true
	_check(not turned and "back" in poses, "blows the wind behind him without turning: %s" % [poses.keys()])
	await _wait_until(func(): return player.is_on_floor())
	await _frames(10)
	# Back at every angle, from straight up to straight down, on both sides.
	var wind: Node2D = player.get_node("WindCaster")
	var wrong: Array[String] = []
	for turn: Array in [[wind, 1.0], [wind, -1.0], [fire, 1.0], [fire, -1.0]]:
		var going: float = turn[1]
		var key := "move_right" if going > 0.0 else "move_left"
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_press(key)
		for angle in range(90, 271, 9):
			player.position.x = start.x
			player.position.y = start.y
			player.velocity = Vector2(going * 130.0, 0.0)
			await _frames(16)
			turn[0].cast(Vector2(cos(deg_to_rad(angle)) * going, sin(deg_to_rad(angle))), 1.0)
			for i in 12:
				await process_frame
				if hero.side() != going and player.velocity.x * going > 20.0:
					wrong.append("%s %d deg: %s" % [turn[0].name, angle, hero.pose()])
					break
	_check(wrong.is_empty(), "never runs backwards, whatever the angle: %s" % [wrong])
	Input.action_release("move_left")
	Input.action_press("move_right")
	player.position = start
	await _frames(40)
	fire.cast(Vector2.LEFT)
	await _frames(3)
	_check(hero.side() > 0.0 and hero.pose().begins_with("fire_back_run"), "fire too: %s" % hero.pose())
	# Turning meanwhile, he goes on casting to the same side.
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _frames(3)
	_check(hero.side() < 0.0 and hero.pose().begins_with("fire_front_"), "turned to it, it is ahead of him: %s" % hero.pose())
	Input.action_release("move_left")
	Input.action_press("move_right")
	await _frames(30)
	fire.cast(Vector2.LEFT, 1.0)
	await _frames(3)
	_check(hero.side() > 0.0 and hero.pose().begins_with("back_run"), "charged as well: %s" % hero.pose())
	await _frames(30)
	_check(hero.side() > 0.0 and hero.pose().begins_with("run"), "and runs on")
	Input.action_release("move_right")


func _test_hero_states() -> void:
	var hero: Node2D = await _hero_ready()
	var player := _player()
	_check(player.animated_sprite.self_modulate.a == 0.0 and hero.is_visible_in_tree(), "drawn instead of the knight")
	var seen := {}
	var watch := func(): seen[hero.pose()] = true
	process_frame.connect(watch)
	Input.action_press("jump")
	await _frames(20)
	Input.action_release("jump")
	await _wait_until(func(): return player.is_on_floor())
	await _frames(30)
	for title in ["air_push", "air_rise", "air_top", "air_fall", "land", "idle"]:
		_check(title in seen, "jump shows " + title)
	seen.clear()
	Input.action_press("move_right")
	Input.action_press("jump")
	await _wait_until(func(): return not player.is_on_floor())
	await _wait_until(func(): return player.is_on_floor())
	Input.action_release("jump")
	var speed := player.velocity.x
	await _frames(12)
	_check("land_run" in seen and not "land" in seen and player.velocity.x >= speed, "lands running, as fast: %s" % [seen.keys()])
	Input.action_release("move_right")
	await _frames(40)
	seen.clear()
	player.get_node("WindCaster").cast(Vector2.DOWN)
	await _frames(20)
	await _wait_until(func(): return player.is_on_floor())
	for title in ["wind_down_push", "cast_rise", "cast_top", "air_fall"]:
		_check(title in seen, "wind shows " + title)
	seen.clear()
	player.take_damage(20)
	await _wait_until(func(): return player.can_act())
	await _frames(20)
	_check("hurt" in seen and "recover_stand" in seen, "hurt: %s" % [seen.keys()])
	await _wait_until(func(): return not player.is_invulnerable())
	player.take_damage(999)
	await _wait_until(func(): return hero.pose() == "dying")
	_check(hero.hands() == [1, 0], "on his knees, his hands still lit")
	await _wait_until(func(): return hero.pose() == "dead")
	_check(hero.pose() == "dead" and hero.hands() == [-1, -1], "lies dead, his hands out")
	process_frame.disconnect(watch)
	await _wait_event("scene", "game.tscn")


func _test_aim_matches() -> void:
	await _load(GAME)
	var player := _player()
	var caster: Node2D = player.get_node("FireCaster")
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	# A corner over his head, a block on the floor and a slime past them.
	_add_block(start + Vector2(50, -34), Vector2(16, 28))
	_add_block(start + Vector2(-60, -8), Vector2(16, 16))
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	slime.max_health = 9999  # the charged fire must not kill it
	var worst := 0.0
	var kinds := {}
	for degrees: float in [0, -8, -11, -14, -17, -20, -25, -40, 4, 10, 30, 90, 180, 184, 194, 200, 215]:
		for charged: bool in [false, true]:
			slime.global_position = start + Vector2(120, 0)
			player.global_position = start
			player.velocity = Vector2.ZERO
			slime.health = slime.max_health
			player._invulnerable_left = 99.0  # the slime and he can be thrown together
			await _frames(35)
			_press_vector("aim", Vector2.from_angle(deg_to_rad(degrees)))
			await _frames(70 if charged else 3)
			var line_end: Vector2 = caster.to_global(caster._line_end)
			var line_hits: bool = caster._line_hits
			_press_vector("aim", Vector2.ZERO)
			var from := events.size()
			await _frames(60)
			var bursts := events.slice(from).filter(func(e): return e[0] == "spell" and "burst at" in e[1])
			_check(bursts.size() == (1 if line_hits else 0), "%d degrees: bursts only if the line hits" % degrees)
			if bursts.is_empty():
				kinds["nothing"] = true
				continue
			kinds["slime" if "hit 0" not in bursts[0][1] else "level"] = true
			var text: String = bursts[0][1].get_slice("(", 1).get_slice(")", 0)
			var burst := Vector2(text.get_slice(",", 0).to_float(), text.get_slice(",", 1).to_float())
			worst = maxf(worst, burst.distance_to(line_end))
	# Charging without aiming: the fire line is ahead of him and turns with him,
	# the wind cone goes down to the ground whichever way he faces. The fire to the
	# right goes last because it kills the slime.
	for test: Array in [["wind", "move_right"], ["wind", "move_left"], ["fire", "move_left"], ["fire", "move_right"]]:
		var wind: bool = test[0] == "wind"
		var side: String = test[1]
		var action := "attack_wind" if wind else "attack"
		caster = player.get_node("WindCaster" if wind else "FireCaster")
		player._invulnerable_left = 99.0
		slime.global_position = start + Vector2(120, 0)
		player.global_position = start
		player.velocity = Vector2.ZERO
		await _frames(35)
		Input.action_press(action)
		await _frames(30)
		await _tap_action(side)
		await _frames(40)
		var line_end: Vector2 = caster.to_global(caster._line_end)
		_check(caster.shows_line() and caster._line_hits, side + ": line shown up to what it hits")
		if wind:
			_check(absf(line_end.x - player.global_position.x) < 1.0 and line_end.y > caster.global_position.y,
				side + ": wind line down to the ground")
		else:
			_check((line_end.x > player.global_position.x) == (side == "move_right"), side + ": fire line ahead of him")
		var from := events.size()
		Input.action_release(action)
		await _frames(60)
		var bursts := events.slice(from).filter(func(e): return e[0] == "spell" and "burst at" in e[1])
		_check(bursts.size() == (0 if wind else 1), side + ": one burst")
		if bursts.size() == 1:
			var text: String = bursts[0][1].get_slice("(", 1).get_slice(")", 0)
			var burst := Vector2(text.get_slice(",", 0).to_float(), text.get_slice(",", 1).to_float())
			worst = maxf(worst, burst.distance_to(line_end))
	_check(kinds.size() == 3, "hits the level, the slime and nothing (%s)" % [kinds.keys()])
	# The event rounds the position to whole pixels.
	_check(worst < 2.0, "bursts where the line ended (off by %.1f px at most)" % worst)


func _press_vector(prefix: String, v: Vector2) -> void:
	for a: Array in [["_left", -v.x], ["_right", v.x], ["_up", -v.y], ["_down", v.y]]:
		if a[1] > 0.0:
			Input.action_press(prefix + a[0], a[1])
		else:
			Input.action_release(prefix + a[0])


func _test_fire_self() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	player.global_position = start
	await _wait_until(func(): return player.is_on_floor())
	# Quick and fully charged, at his own feet.
	for frames: int in [3, 80]:
		Input.action_press("aim_down")
		await _frames(frames)
		Input.action_release("aim_down")
		_check(await _wait_event("spell", "burst at"), "bursts at his feet")
		_check(await _jump_top(start.y, 20) < 1.0, "not thrown")
		_check(player.health == player.stats.max_health and player.can_act(), "unhurt and in control")


func _test_wind_player() -> void:
	await _load(GAME)
	var player := _player()
	var start := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	player.global_position = start
	await _wait_until(func(): return player.is_on_floor())
	# Down, aimed or not: straight up. A quick cast is like a jump, a full charge
	# much higher.
	for cast: Array in [["wind_aim_down", false], ["wind_aim_down", true], ["attack_wind", false], ["attack_wind", true]]:
		var charged: bool = cast[1]
		Input.action_press(cast[0])
		await _frames(90 if charged else 3)
		Input.action_release(cast[0])
		_check(await _wait_event("player", "pushed"), "pushed by the ground")
		var top := await _jump_top(start.y, 70)
		if charged:
			_check(top > 95.0 and top < 125.0, "charged: twice as high (%.1f)" % top)
		else:
			_check(top > 45.0 and top < 55.0, "quick: like a jump (%.1f)" % top)
		_check(absf(player.global_position.x - start.x) < 1.0, "straight up")
		await _wait_until(func(): return player.is_on_floor())
		await _frames(20)
	# Point-blank at a slime in the open: only the slime is thrown, quick or
	# charged, and also when he runs at it or aims a little down.
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	for charged: bool in [false, true]:
		for degrees: float in [0.0, 12.0]:
			player.global_position = start
			player.velocity = Vector2.ZERO
			slime.global_position = start + Vector2(24, 0)
			await _wait_until(func(): return player.is_on_floor())
			await _frames(20)
			_press_vector("wind_aim", Vector2.from_angle(deg_to_rad(degrees)))
			await _frames(90 if charged else 3)
			_press_vector("wind_aim", Vector2.ZERO)
			_check(await _wait_event("slime", "Slime knocked back"), "slime thrown")
			_check(await _jump_top(start.y, 40) < 1.0 and absf(player.global_position.x - start.x) < 1.0,
				"he stays where he was (%s)" % player.global_position)
			_check(slime.global_position.x > start.x + 60, "slime thrown away")
	# At a wall close to him he is thrown back, even while running at it.
	_add_block(start + Vector2(22, -20), Vector2(16, 40))
	slime.global_position = start + Vector2(300, 0)
	player.global_position = start
	await _wait_until(func(): return player.is_on_floor())
	Input.action_press("move_right")
	await _tap_action("wind_aim_right")
	_check(await _wait_event("player", "pushed (-"), "pushed back")
	await _frames(18)
	Input.action_release("move_right")
	await _wait_until(func(): return player.is_on_floor())
	var dx := player.global_position.x - start.x
	_check(dx < -25.0, "thrown back (dx=%.1f)" % dx)
	_check(player.health == player.stats.max_health and player.can_act(), "unhurt and in control")
	# At the start of the level the step ahead throws him back, once he is next to
	# it: the wall on the left keeps him from being thrown into the pit.
	await _load(GAME)
	player = _player()
	await _wait_until(func(): return player.is_on_floor())
	var start_x := player.global_position.x
	await _charged_cast("wind_aim_right")
	await _frames(10)
	_check(absf(player.global_position.x - start_x) < 1.0, "the step is too far to throw him")
	Input.action_press("move_right")
	await _frames(60)
	Input.action_release("move_right")
	await _frames(10)
	print("  step reached at x=%.1f" % player.global_position.x)
	await _charged_cast("wind_aim_right")
	_check(await _wait_event("player", "pushed (-"), "thrown back by the step")
	await _frames(60)
	_check(player.is_on_floor() and player.global_position.y < 40.0, "still on the ground")


func _test_spell_sounds(element: String, caster: String, aim: String, cast: String) -> void:
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	var charging: AudioStreamPlayer = player.get_node(caster + "/ChargeSound")
	var heard: Array[String] = []
	# Spells and their sounds go next to the knight.
	player.get_parent().child_entered_tree.connect(func(node: Node):
		if node is AudioStreamPlayer2D:
			heard.append(node.stream.resource_path.get_file())
			_check(node.bus == &"SFX", "follows the effects volume"))
	# A quick cast into the open: no charging sound, no burst.
	await _tap_action(aim + "_right")
	_check(not charging.playing, "a quick cast has no charging sound")
	_check(await _wait_event("spell", "in the air" if element == "wind" else "fizzled (out of range)"), "hits nothing")
	if element == "fire":
		var end := float(events.filter(func(e): return "out of range" in e[1])[-1][1].get_slice("(", 2)) - player.global_position.x
		_check(absf(end - 260.0) < 6.0, "the shot goes 260 px, farther than the enemies (%.0f)" % end)
	_check(heard == [element + "_cast.wav"], "only the cast sounds: %s" % [heard])
	# Charged, at the ground.
	heard.clear()
	Input.action_press(aim + "_down")
	await _frames(30)
	_check(charging.playing, "sounds while charging")
	var pitch := charging.pitch_scale
	await _frames(40)
	_check(charging.pitch_scale > pitch, "the pitch rises with the charge")
	Input.action_release(aim + "_down")
	_check(await _wait_until(func(): return heard.size() == 2), "cast and burst sound")
	_check(heard == [element + "_cast.wav", element + "_burst.wav"], "in order: %s" % [heard])
	_check(await _wait_until(func(): return not charging.playing), "charging sound stops")
	# Losing the charge to a hit stops it too.
	_check(await _wait_until(func(): return player.can_act() and not player.is_invulnerable()), "recovers")
	_check(await _wait_until(func(): return player.is_on_floor()), "lands")
	await _fire_ready()
	Input.action_press(cast)
	await _frames(40)
	_check(charging.playing, "charging again")
	player.take_damage(20)
	_check(await _wait_until(func(): return not charging.playing), "a hit stops it")
	Input.action_release(cast)
	await _frames(2)


## Holds the key until the charge is full and lets go.
func _charged_cast(action: String) -> void:
	Input.action_press(action)
	await _frames(90)  # The wind needs 0.25 + 1.1 s.
	Input.action_release(action)
	await _frames(2)


func _cast_count() -> int:
	return events.filter(func(e): return e[0] == "spell" and "cast dir" in e[1]).size()


func _test_spell_kills_slime() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	# Freeze the slime where it walks and put the knight on the same ground,
	# a little to its left (the start has a step that would block the shots).
	slime.speed = 0.0
	player.global_position = slime.global_position + Vector2(-50, -4)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	for hp in [[100, 75], [75, 50], [50, 25], [25, 0]]:
		await _cast_at(slime)
		_check(await _wait_event("slime", "took 25 damage from FireSpell hp %d -> %d" % hp), "slime hp %d -> %d" % hp)
	_check(await _wait_event("slime", "Slime died"), "slime died")
	# Capture the id, not the node: a lambda holding a freed node logs an error.
	var slime_id := slime.get_instance_id()
	_check(await _wait_until(func(): return not is_instance_id_valid(slime_id)), "slime removed from the level")
	_check(player.health == player.stats.max_health, "knight unharmed")


func _test_slime_knockback() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	var mat: ShaderMaterial = slime.get_node("AnimatedSprite2D").material
	slime.speed = 0.0
	# Both on the flat stretch, the slime with room behind it and the knight on
	# its right.
	var start := Vector2(228, slime.global_position.y)
	slime.global_position = start
	player.global_position = start + Vector2(36, -4)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	await _cast_at(slime)
	_check(await _wait_event("slime", "Slime took 25 damage"), "hit")
	var top := start.y
	var reds := 0
	var was_red := false
	for i in 40:
		await physics_frame
		top = minf(top, slime.global_position.y)
		var amount = mat.get_shader_parameter("amount")
		var is_red: bool = amount != null and amount > 0.0
		if is_red and not was_red:
			reds += 1
		was_red = is_red
	_check(top == start.y, "stays on the ground (%.1f px)" % (start.y - top))
	_check(reds == 3, "flashes red 3 times (got %d)" % reds)
	_check(not was_red, "back to the normal color")
	var dx := slime.global_position.x - start.x
	_check(is_equal_approx(dx, -slime.fire_nudge), "only a touch, away from the knight (dx=%.1f)" % dx)
	_check(not slime.is_stunned(), "recovers")
	slime.speed = 60.0
	var x := slime.global_position.x
	# Any frame counts: it may turn at the wall and pass by x again.
	_check(await _wait_until(func(): return absf(slime.global_position.x - x) > 3.0, 30), "walks again")
	# As much fire as he can cast doesn't keep it away.
	var ground := _add_block(Vector2(0, -2000), Vector2(1000, 16))
	slime.max_health = 9999
	slime.health = 9999
	slime.direction = -1
	slime.global_position = ground + Vector2(120, 0)
	player.global_position = ground
	await _frames(5)
	for i in 5:
		await _cast_at(slime, true)
	print("  under fire it came %.0f px nearer" % (120.0 - slime.global_position.x + ground.x))
	_check(slime.global_position.x < ground.x + 105.0, "keeps coming under fire")


## What each kind has of its own, and the tab of the Developer menu that changes it.
func _test_enemy_magic() -> void:
	await _load(GAME)
	var settings := root.get_node("Settings")
	var start := _add_block(Vector2(0, -2000), Vector2(1600, 16))
	_player().global_position = start + Vector2(-700, 0)
	var flights := {}
	var seen := {}
	for kind: String in ["slime", "maw", "bones", "tar", "wraith"]:
		var foe: Node2D = load("res://enemies/%s/%s.tscn" % [kind, kind]).instantiate()
		foe.speed = 0.0
		foe.position = start
		_level().add_child(foe)
		await _frames(2)
		foe.take_hit(0, null, foe.pushed(Vector2(480, -200)))
		await _wait_until(func(): return not foe._knocked)
		flights[kind] = foe.global_position.x - start.x
		var values: Array = foe.TUNABLE.map(func(property): return foe.get(property))
		_check(not values in seen.values(), kind + " has values of its own")
		seen[kind] = values
		# Coming closer, the fire doesn't make it stop to rest.
		if "phase" in foe:
			foe.health = 999
			foe._on_hit_recovered()
			foe._stunned = false
			foe.set_phase(foe.Phase.ROAM)
			foe.take_light_hit(34, _player(), 1.0)
			await _wait_until(func(): return not foe.is_stunned())
			_check(foe.phase == foe.Phase.ROAM, kind + " goes on after the fire")
			foe.set_phase(foe.Phase.WINDUP)
			var at := foe.global_position
			var hp: int = foe.health
			foe.take_light_hit(34, _player(), 1.0)
			_check(foe.health == hp - 34 and foe.phase == foe.Phase.WINDUP and not foe.is_stunned()
				and foe.global_position == at, kind + "'s attack goes on under fire")
			foe.take_light_hit(34, _player(), 1.0, 1.0, true)  # turned on in the Developer menu
			await _wait_until(func(): return not foe.is_stunned())
			_check(foe.phase == foe.Phase.RECOVER, kind + "'s attack is broken if the fire can")
			foe.set_phase(foe.Phase.WINDUP)
			foe.take_hit(0, null, Vector2(100, -100))
			_check(foe.phase == foe.Phase.RECOVER, kind + "'s attack is broken by the wind")
		foe.free()
	print("  charged wind throws them: ", flights)
	_check(flights.wraith > flights.bones and flights.bones > flights.slime and flights.slime > flights.maw
		and flights.maw > flights.tar, "the light ones fly farther: %s" % flights)
	# The menu.
	var menu := current_scene.get_node("PauseMenu")
	var dev: Control = menu.get_node("%DeveloperMenu")
	await _tap_action("pause")
	menu.get_node("CenterContainer/VBoxContainer/DeveloperButton").pressed.emit()
	dev.get_node("%EnemiesTab").pressed.emit()
	_check(dev.get_node("Scroll/Rows/tar_wind_push").is_visible_in_tree() and not dev.get_node("Scroll/Rows/fire_radius").visible,
		"the tab shows only the enemies")
	for kind: String in seen:
		for i in 8:
			var key := "%s/%s" % [kind, ["max_health", "attack_damage", "wind_push", "slam_damage", "charged_slam_damage", "bump_damage", "fire_nudge", "fire_stagger"][i]]
			_check(is_equal_approx(dev._sliders[key].value, float(seen[kind][i])), "%s shows %s" % [key, dev._sliders[key].value])
	var slime: Node2D = _level().get_node("Enemies/Slime")
	dev._sliders["slime/wind_push"].value = 2.0
	dev._sliders["slime/slam_damage"].value = 50.0
	_check(slime.wind_push == 2.0 and slime.slam_damage == 50, "changes the ones that are there")
	_check("Slime wind push 2" in dev.get_node("%ChangedInfo").text, "listed: " + dev.get_node("%ChangedInfo").text)
	dev.get_node("%ResetButton").pressed.emit()
	_check(slime.wind_push == 1.0 and settings.tuning.is_empty(), "and back")
	dev.get_node("%MovementTab").pressed.emit()
	await _tap_action("pause")


func _test_slime_death() -> void:
	await _load(GAME)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	var start := _add_block(Vector2(0, -2000), Vector2(800, 16))
	slime.global_position = start
	await _frames(2)
	slime.health = 1
	var source := Node2D.new()
	_level().add_child(source)
	source.global_position = start - Vector2(10, 0)
	slime.take_hit(34, source)
	_check(slime.is_dead and Engine.time_scale < 1.0, "dead, with a freeze")
	await _frames(10)
	_check(Engine.time_scale == 1.0, "the freeze is over")
	_check(slime.global_position.y < start.y - 5.0, "thrown up (%.1f)" % (start.y - slime.global_position.y))
	_check(slime.global_position.x > start.x + 5.0, "and away (%.1f)" % (slime.global_position.x - start.x))
	_check(await _wait_event("slime", "Slime landed"), "lands")
	_check(await _wait_event("slime", "Slime popped"), "pops")
	# The slime is replaced by its burst, and its drops stay a little longer.
	var enemies := _level().get_node("Enemies")
	var nodes := enemies.get_child_count()
	_check(await _wait_until(func(): return enemies.get_child_count() == nodes - 3, 240),
		"slime, puddle and drops are gone")
	# Freezes that overlap: the short one must not end the long one.
	var impact := root.get_node("Impact")
	impact.freeze(0.25)
	impact.freeze(0.05)
	for i in 8:
		await process_frame
	_check(Engine.time_scale < 1.0, "still frozen by the longer one")
	for i in 12:
		await process_frame
	_check(Engine.time_scale == 1.0, "back to normal speed")


## The sheets come from tools/spell_fx/render.mjs, with the cells of the scripts.
func _test_slime_goo() -> void:
	var splat_script: Script = load("res://enemies/slime/slime_splat.gd")
	var drops_script: Script = load("res://enemies/slime/slime_drops.gd")
	var goos: Dictionary = load("res://enemies/goo.gd").SHEETS
	for goo in goos:
		for sheet in [["burst", splat_script.BURST_CELL], ["melt", splat_script.MELT_CELL], ["drop", drops_script.DROP_CELL],
				["splat", drops_script.SPLAT_CELL], ["drip", drops_script.DRIP_CELL]]:
			var size: Vector2 = goos[goo][sheet[0]].get_size()
			_check(size.posmodv(sheet[1]) == Vector2.ZERO, "%s %s: %s in cells of %s" % [goo, sheet[0], size, sheet[1]])
	await _load(GAME)
	# A floor with its edge 10 px to the left and a wall 16 px to the right.
	var start := _add_block(Vector2(190, -2000), Vector2(400, 16))
	start.x = 0.0
	_add_block(Vector2(116, -2060), Vector2(200, 160))
	await _frames(2)
	var splat: Node2D = splat_script.new()
	splat.position = start
	_level().add_child(splat)
	_check(splat._left >= 8.0 and splat._left <= 10.0, "the puddle ends at the edge (%.0f)" % splat._left)
	_check(splat._right >= 12.0 and splat._right <= 16.0, "and at the wall (%.0f)" % splat._right)
	_check(splat._open[0].end.x == 16.0 and not splat._open[2].has_area(), "nothing of the burst in the wall (%s)" % [splat._open])
	var drops: Node2D = drops_script.new()
	_level().add_child(drops)
	for i in 24:
		drops.throw(start + Vector2(0, -4), Vector2.from_angle(-PI * i / 23.0) * 180.0)
	drops.finish()
	var on_wall := 0
	for i in 40:
		await physics_frame
		for drop in drops._drops:
			if drop.position.x > start.x + 17.0 and drop.position.y > start.y - 100.0:
				_check(false, "a drop inside the wall (%s)" % drop.position)
	for drop in drops._drops:
		if drop.normal.x < -0.7:
			on_wall += 1
			_check(drop.position.y + drop.room <= start.y + 1.0, "runs down no further than the floor")
	_check(on_wall > 2, "%d drops on the wall" % on_wall)
	var ids := [drops.get_instance_id(), splat.get_instance_id()]
	_check(await _wait_until(func(): return not ids.any(is_instance_id_valid), 240), "all gone")


## The shader knows it by its colors, which come from tools/spell_fx/slime_body.mjs.
func _test_slime_eye() -> void:
	var sheet := (load("res://assets/sprites/slime_body.png") as Texture2D).get_image()
	var code: String = (load("res://components/flash.gdshader") as Shader).code
	for eye: String in ["EYE", "EYE_CORE"]:
		var rgb := code.get_slice("const vec3 %s = vec3(" % eye, 1).get_slice(")", 0).split_floats(",")
		var color := Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
		for row in 3:
			var found := false
			for y in 28:
				for x in 32:
					# The 4th drawing: in the second row the eye is half open.
					found = found or sheet.get_pixel(3 * 32 + x, row * 28 + y) == color
			_check(found, "%s is in row %d" % [eye, row])


func _test_slime_knockback_limits() -> void:
	await _load(GAME)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	# A platform of its own, far from the level: ledge on the left, wall on the
	# right.
	var origin := Vector2(0, -2000)
	_add_block(origin + Vector2(0, 10), Vector2(100, 20))
	_add_block(origin + Vector2(45, -20), Vector2(10, 40))
	_add_block(origin + Vector2(-100, 70), Vector2(100, 20))
	await _frames(2)
	for side in [-1, 1]:
		slime.global_position = origin + (Vector2(-44, 0) if side < 0 else Vector2(25, 0))
		await _frames(2)
		slime.health = 100
		var source := Node2D.new()  # no `direction`: pushed away from its position
		_level().add_child(source)
		source.global_position = slime.global_position - Vector2(10 * side, 0)
		slime.take_hit(34, source)
		_check(await _wait_event("slime", "landed"), "lands (side %d)" % side)
		var x: float = slime.global_position.x * side
		if side < 0:
			_check(x > 50.0, "past the ledge (x=%.1f)" % x)
			_check(absf(slime.global_position.y - origin.y - 60.0) < 1.0, "on the floor below")
			_check(slime.health == 66, "only the hit hurts, not the fall")
		else:
			_check(x > 25.0 and x < 40.0, "stops before the wall (x=%.1f)" % x)
		await _frames(20)


func _test_wind_ledge() -> void:
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	# Two steps: a platform and a lower, longer floor with a wall at its end.
	var origin := Vector2(0, -2000)
	_add_block(origin + Vector2(0, 10), Vector2(100, 20))
	_add_block(origin + Vector2(150, 70), Vector2(400, 20))
	_add_block(origin + Vector2(300, 30), Vector2(20, 60))
	# A real quick cast, from the platform.
	slime.global_position = origin + Vector2(30, 0)
	player.global_position = origin + Vector2(-5, 0)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the floor")
	await _tap_action("wind_aim_right")
	_check(await _wait_event("slime", "Slime landed"), "lands")
	_check(slime.global_position.x > 50.0, "past the ledge (x=%.1f)" % slime.global_position.x)
	_check(absf(slime.global_position.y - (origin.y + 60.0)) < 1.0, "on the floor below (y=%.1f)" % slime.global_position.y)
	_check(slime.health == slime.max_health and not slime.is_dead, "not hurt by the fall")
	# Walls still stop it.
	slime.global_position = origin + Vector2(250, 60)
	slime.take_hit(0, null, Vector2(480, -100))
	_check(await _wait_event("slime", "Slime landed"), "lands by the wall")
	_check(slime.global_position.x > 270.0 and slime.global_position.x < 290.0,
		"stopped by the wall (x=%.1f)" % slime.global_position.x)
	# It walks again where it fell.
	slime.speed = 60.0
	var x := slime.global_position.x
	_check(await _wait_until(func(): return slime.global_position.x < x - 10.0, 60), "walks away from the wall")
	slime.speed = 0.0
	# Thrown off a platform with only the killzone below. The level's
	# ground is far to the right of it.
	var died := [0]
	slime.died.connect(func(_enemy): died[0] += 1)
	_add_block(Vector2(-1000, -200), Vector2(100, 20))
	slime.global_position = Vector2(-1045, -210)
	await _frames(2)
	slime.take_hit(0, null, Vector2(-210, -160))
	_check(await _wait_event("slime", "Slime fell out", 400), "falls out of the level")
	_check(slime.is_dead and died[0] == 1, "dead, once")
	var gone: WeakRef = weakref(slime)
	_check(await _wait_until(func(): return gone.get_ref() == null, 60), "and gone")
	# The fire doesn't: that is up to the wind. It only slides to the ledge.
	await _load(GAME)
	player = _player()
	slime = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	slime.max_health = 999
	slime.health = 999
	_add_block(Vector2(-1000, -200), Vector2(100, 20))
	slime.global_position = Vector2(-1040, -210)
	player.global_position = Vector2(-990, -210)
	_check(await _wait_until(func(): return player.is_on_floor()), "knight on the platform")
	for i in 5:
		await _cast_at(slime)
		_check(await _wait_event("slime", "Slime took 25 damage"), "hit by the fire")
	await _frames(20)
	_check(slime.global_position.y == -210.0 and slime.global_position.x > -1050.0, "still on the platform %s" % slime.global_position)


## A long fall: its broken health bar is freed before it gets to the killzone. An error here
## (it fails the scenario) is a crash on the Web.
func _test_dead_fall() -> void:
	await _load(GAME)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	_add_block(Vector2(-1000, -600), Vector2(100, 20))
	slime.global_position = Vector2(-1045, -610)
	await _frames(2)
	slime.take_hit(slime.max_health, null, Vector2(-210, -160))
	var bar: WeakRef = weakref(slime.health_bar)
	var gone: WeakRef = weakref(slime)
	_check(await _wait_event("slime", "Slime fell out", 400), "falls out of the level")
	_check(bar.get_ref() == null, "after its health bar is gone")
	_check(await _wait_until(func(): return gone.get_ref() == null, 60), "and is freed")


func _test_slime_ride() -> void:
	await _load(GAME)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	var platform: Node2D = load("res://objects/platform.tscn").instantiate()
	platform.position = Vector2(0, -2000)
	platform.offset = Vector2(100, -40)
	platform.pause = 0.1
	current_scene.add_child(platform)
	await _frames(2)
	slime.speed = 0.0
	slime.global_position = platform.global_position + Vector2(0, -30)
	slime._has_ground = true
	slime._knocked = true  # as if thrown there
	_check(await _wait_event("slime", "Slime landed"), "lands on it")
	slime.speed = 60.0
	var worst := Vector2.ZERO
	for i in 260:
		await physics_frame
		worst = worst.max((slime.global_position - platform.global_position - Vector2(0, -4)).abs())
	_check(worst.x < 16.0 and worst.y < 2.0, "stays on it (worst %s)" % worst)


func _test_enemy_health_bar() -> void:
	await _load(GAME)
	for enemy in get_nodes_in_group("enemies"):
		_check(not enemy.health_bar.visible, "%s bar hidden before any damage" % enemy.name)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	var bar: Node2D = slime.health_bar
	slime.take_hit(34)
	_check(bar.visible, "bar shown after the first hit")
	_check(is_equal_approx(bar.ratio, 0.66), "bar at 2/3 (%.2f)" % bar.ratio)
	_check(not _level().get_node("Enemies/Slime2").health_bar.visible, "other enemies keep theirs hidden")
	slime.take_hit(34)
	slime.take_hit(34)
	_check(bar.ratio == 0.0, "empty when it dies")
	var bar_id := bar.get_instance_id()
	_check(bar.get_parent() == slime.get_parent(), "its pieces stay behind")
	_check(await _wait_until(func(): return not is_instance_id_valid(bar_id)), "and disappear")


func _test_health_bar() -> void:
	await _load(GAME)
	var player := _player()
	var bar: Control = current_scene.get_node("HUD/Health")
	# Wide ground, so the knockback doesn't throw him into a pit.
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	_check(player.health == 100 and bar.fill == 1.0, "starts full, with 100")
	player.take_damage(13)
	await _frames(12)
	_check(is_equal_approx(bar.fill, 0.87) and bar.lost > 0.95, "any amount; what was lost stays a moment (%.2f %.2f)" % [bar.fill, bar.lost])
	_check(await _wait_until(func(): return bar.lost == bar.fill), "and drains away")
	player.heal(7)
	_check(await _wait_until(func(): return is_equal_approx(bar.fill, 0.94) and bar.lost == bar.fill), "healing fills it")
	# A longer bar for more health, and a tiny rest can still be seen.
	bar.set_health(1, 150, false)
	_check(bar.custom_minimum_size.x == 440.0 and bar._pixels(bar.fill) == 1.0, "as long as his health (%.0f)" % bar.custom_minimum_size.x)
	player.take_damage(999, null, true)
	_check(await _wait_until(func(): return bar.fill == 0.0 and bar.lost == 0.0), "empty when dead")
	_check(await _wait_event("player", "reloading level", 240), "level restarts")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	_check(current_scene.get_node("HUD/Health").fill == 1.0, "full again after the restart")


## A blow that would kill him leaves him with a little, once.
func _test_last_stand() -> void:
	var settings := root.get_node("Settings")
	await _load(GAME)
	var player := _player()
	player.global_position = _add_block(Vector2(0, -400), Vector2(600, 16))
	for hp: int in [80, 60, 40, 20, 5]:
		player.take_damage(20)
		player._invulnerable_left = 0.0
		_check(player.health == hp, "%d left (%d)" % [hp, player.health])
	player.take_damage(20)
	_check(player.health == 0 and player.player_state == player.PlayerState.DEATH, "the next one kills")
	# Not from almost nothing, not a fall, and not switched off.
	for case: Array in [[14, false, 5.0], [80, true, 5.0], [20, false, 0.0]]:
		settings.set_tuning("last_stand_health", case[2])
		await _load(GAME)
		_player().health = case[0]
		_player().take_damage(99 if case[1] else 20, null, case[1])
		_check(_player().health == 0, "kills: %s" % [case])
	settings.load_settings()
	# Back above the limit, it works again.
	await _load(GAME)
	_player().health = 5
	_player().heal(40)
	_player().take_damage(60)
	_check(_player().health == 5, "again after healing")


## The numbers of the Developer menu while he plays, and what was saved with the old ones.
func _test_health_tuning() -> void:
	var settings := root.get_node("Settings")
	await _load(GAME)
	var player := _player()
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	slime.take_hit(50)
	settings.set_tuning("slime/max_health", 200.0)
	_check(slime.max_health == 200 and slime.health == 100, "as hurt as it was (%d)" % slime.health)
	settings.set_tuning("max_health", 150.0)
	_check(player.stats.max_health == 150 and player.health == 150, "his: what is added comes full")
	settings.set_tuning("slime/attack_damage", 37.0)
	_touch_slime()
	_check(await _wait_event("player", "took 37 damage from Slime hp 150 -> 113"), "the damage of each enemy")
	settings.load_settings()
	_check(slime.max_health == 100 and player.health == 100, "and back")
	# A bone hurts as much as who threw it.
	settings.set_tuning("bones/attack_damage", 11.0)
	await _foe("bones", 110, 0)
	_check(await _wait_event("player", "took 11 damage from Bone"), "also from afar")
	settings.load_settings()


func _test_no_cast_when_hurt() -> void:
	await _load(GAME)
	_touch_slime()
	_check(await _wait_event("player", "state NORMAL -> DAMAGE"), "enters DAMAGE")
	await _tap_action("attack")
	await _frames(5)
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell"), "no spell while hurt")


func _test_w_jumps() -> void:
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	_check(InputMap.action_has_event(&"jump", w), "W is bound to jump")


func _test_space_is_wind() -> void:
	var player := await _mouse_ready()
	var wind: Node2D = player.get_node("WindCaster")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space)
	Input.flush_buffered_events()
	await _frames(2)
	_check(Input.is_action_pressed("attack_wind") and not Input.is_action_pressed("jump"), "Space is wind, not jump")
	await _frames(60)
	_check(wind.charge() > 0.3, "holding Space charges the wind (%.2f)" % wind.charge())
	# The mouse joins in and lets go first: still charging until Space goes up.
	_mouse_button(Vector2(500, 300), MOUSE_BUTTON_LEFT, true)
	await _frames(5)
	_mouse_button(Vector2(500, 300), MOUSE_BUTTON_LEFT, false)
	await _frames(5)
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell" and "cast" in e[1]), "no cast while Space is held")
	space = space.duplicate()
	space.pressed = false
	Input.parse_input_event(space)
	Input.flush_buffered_events()
	_check(await _wait_event("spell", "cast dir (0.00, 1.00) WindSpell"), "letting go of Space casts the wind down")
	_check(events[cursor - 1][1].get_slice("charge ", 1).to_float() > 0.3, "charged")


## Mouse tests stand still on the level 1 floor, facing right.
func _mouse_ready() -> CharacterBody2D:
	await _load(GAME)
	var player := _player()
	_check(await _wait_until(func(): return player.is_on_floor()), "starts on the floor")
	return player


func _test_mouse_click() -> void:
	var player := await _mouse_ready()
	root.get_node("Settings").set_fire_auto_aim(false)
	var at := root.get_canvas_transform() * player.global_position + Vector2(100, -150)
	_mouse_move(at)
	_mouse_button(at, MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_mouse_button(at, MOUSE_BUTTON_RIGHT, false)
	# The cursor is up and to the right of the knight.
	var fire: Node2D = player.get_node("FireCaster")
	var expected: Vector2 = (fire.get_global_mouse_position() - fire.global_position).normalized()
	_check(await _wait_event("spell", "FireSpell charge 0.00"), "right click: quick fire")
	_check(_cast_dir(events[cursor - 1][1]).distance_to(expected) < 0.02, "toward the cursor (%s)" % events[cursor - 1][1])
	_check(expected.x > 0.5 and expected.y < -0.1, "the cursor was up and right")
	await _fire_ready()
	var behind := at + Vector2(-250, 50)
	_mouse_move(behind)
	_mouse_button(behind, MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_mouse_button(behind, MOUSE_BUTTON_RIGHT, false)
	_check(await _wait_event("spell", "cast dir") and "Fire" in events[cursor - 1][1], "second quick fire")
	_check(_cast_dir(events[cursor - 1][1]).x < -0.5, "cursor behind: fire backward")
	await _frames(20)
	_mouse_button(at, MOUSE_BUTTON_LEFT, true)
	await _frames(3)
	_mouse_button(at, MOUSE_BUTTON_LEFT, false)
	_check(await _wait_event("spell", "cast dir (0.00, 1.00) Wind"), "left click: wind down")
	# With auto-aim, a quick click goes to the enemy, not to the cursor.
	await _wait_until(func(): return player.is_on_floor())
	await _frames(30)
	var slime: Node2D = _level().get_node("Enemies/Slime")
	slime.speed = 0.0
	slime.global_position = player.global_position + Vector2(-60, 0)
	root.get_node("Settings").set_fire_auto_aim(true)
	await _frames(3)
	_mouse_move(at)
	_mouse_button(at, MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_mouse_button(at, MOUSE_BUTTON_RIGHT, false)
	_check(await _wait_event("spell", "cast dir") and _cast_dir(events[cursor - 1][1]).x < -0.9, "auto-aim: to the slime")
	root.get_node("Settings").load_settings()


func _test_mouse_drag() -> void:
	var player := await _mouse_ready()
	var fire: Node2D = player.get_node("FireCaster")
	var start := Vector2(500, 300)
	_mouse_move(start)
	_mouse_button(start, MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	_mouse_move(start + Vector2(20, 0))
	await _frames(2)
	_check(not fire.is_aiming(), "a small drag doesn't aim")
	# Up and to the left.
	_mouse_move(start + Vector2(-60, -60))
	await _frames(20)
	_check(fire.is_aiming(), "a long drag aims")
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell" and "cast" in e[1]), "no cast while held")
	_mouse_button(start + Vector2(-60, -60), MOUSE_BUTTON_RIGHT, false)
	_check(await _wait_event("spell", "cast dir (-0.71, -0.71) Fire"), "cast where it was dragged")
	await _frames(3)
	_check(not fire.is_aiming(), "aim gone after letting go")
	# Dragging back near the start drops the aim.
	await _frames(20)
	_mouse_button(start, MOUSE_BUTTON_LEFT, true)
	_mouse_move(start + Vector2(0, -80))
	await _frames(5)
	_mouse_move(start + Vector2(5, 0))
	await _frames(5)
	_mouse_button(start + Vector2(5, 0), MOUSE_BUTTON_LEFT, false)
	_check(await _wait_event("spell", "cast dir (0.00, 1.00) Wind"), "back at the start: wind down")


func _test_mouse_ignored() -> void:
	var player := await _mouse_ready()
	var at := Vector2(500, 300)
	_mouse_button(at, MOUSE_BUTTON_LEFT, true, InputEvent.DEVICE_ID_EMULATION)
	await _frames(10)
	_mouse_button(at, MOUSE_BUTTON_LEFT, false, InputEvent.DEVICE_ID_EMULATION)
	await _frames(10)
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell"), "no spell from emulated clicks")
	# Held when the game pauses: let go during the pause, nothing is cast.
	_mouse_button(at, MOUSE_BUTTON_RIGHT, true)
	await _frames(5)
	await _tap_action("pause")
	_mouse_button(at, MOUSE_BUTTON_RIGHT, false)
	await _tap_action("pause")
	await _frames(20)
	_check(not paused, "resumed")
	_check(not events.slice(cursor).any(func(e): return e[0] == "spell" and "cast" in e[1]), "no spell after the pause")
	_check(player.get_node("FireCaster").charge() == 0.0, "not charging")


func _test_slime_ledge() -> void:
	await _load(GAME)
	# Slime2 walks on a hill with no walls, only ledges.
	var slime: Node2D = _level().get_node("Enemies/Slime2")
	var y := slime.global_position.y
	_check(await _wait_event("slime", "Slime2 turned left"), "turns at the right ledge")
	_check(await _wait_event("slime", "Slime2 turned right", 400), "turns at the left ledge")
	_check(slime.global_position.y == y, "still on the hill")


func _reach_goal() -> void:
	_player().global_position = _level().get_node("Goal").global_position + Vector2(0, -4)


func _test_goal() -> void:
	await _load(GAME)
	var player := _player()
	var screen := current_scene.get_node("LevelComplete")
	_check(not screen.visible, "screen hidden while playing")
	game_state.add_coins(2)
	_reach_goal()
	_check(await _wait_event("goal", "Goal reached by Player"), "goal event")
	_check(await _wait_event("player", "state NORMAL -> WIN"), "enters WIN")
	player.take_damage(20)
	_check(player.health == player.stats.max_health, "can't be hurt after winning")
	var total := get_nodes_in_group("coins").size()
	_check(await _wait_event("menu", "level complete 2/%d" % total), "screen opened with the coins")
	_check(screen.visible and paused, "screen visible, game paused")
	await _tap_action("pause")
	_check(paused and not current_scene.get_node("PauseMenu").visible, "pause menu stays closed")
	_check(not screen.get_node("%NextButton").visible, "no next level yet")
	_check(await _wait_until(func(): return screen.get_node("%AgainButton").has_focus()), "play again focused")
	screen.get_node("%MainMenuButton").pressed.emit()
	_check(await _wait_event("scene", "main_menu.tscn"), "back to the main menu")


func _test_play_again() -> void:
	await _load(GAME)
	game_state.add_coins(3)
	_reach_goal()
	_check(await _wait_event("menu", "level complete"), "screen opened")
	current_scene.get_node("LevelComplete/%AgainButton").pressed.emit()
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	await _frames(2)
	_check(not paused, "game running")
	_check(game_state.score == 0, "coins back to 0 (got %d)" % game_state.score)
	_check(_player().can_act(), "knight can move")


func _test_goal_dead() -> void:
	await _load(GAME)
	_player().take_damage(999)
	_check(await _wait_event("player", "state NORMAL -> DEATH"), "enters DEATH")
	_reach_goal()
	await _frames(20)
	_check(not events.slice(cursor).any(func(e): return e[0] == "goal"), "goal ignored")


func _checkpoints() -> Array[Node]:
	return _level().get_node("Checkpoints").get_children()


## Puts the knight on a checkpoint, a little above the ground.
func _reach_checkpoint(checkpoint: Node2D) -> void:
	_player().velocity = Vector2.ZERO
	_player().global_position = checkpoint.global_position + Vector2(0, -2)
	_check(await _wait_event("checkpoint", "%s reached" % checkpoint.name), "%s reached" % checkpoint.name)


func _die_and_wait() -> void:
	_player().take_damage(999)
	_check(await _wait_event("player", "reloading level", 240), "death timer")
	_check(await _wait_event("scene", "game.tscn"), "level reloaded")
	await _frames(2)


func _test_checkpoint() -> void:
	await _load(GAME)
	var total: int = current_scene._coins_total
	var flag: Vector2 = _checkpoints()[1].global_position
	_level().get_node("Enemies/Slime2").take_hit(999)
	_player().global_position = _level().get_node("Coins/Coin").global_position
	_check(await _wait_event("score", "0 -> 1"), "coin before the checkpoint")
	await _reach_checkpoint(_checkpoints()[1])
	_check(_checkpoints()[1].flag.animation == &"up", "flag up")
	_player().global_position = _level().get_node("Coins/Coin2").global_position
	_check(await _wait_event("score", "1 -> 2"), "coin after the checkpoint")
	_level().get_node("Enemies/Slime3").take_hit(999)
	# Twice: the second try begins the same way.
	for i in 2:
		await _die_and_wait()
		_check(_player().global_position.distance_to(flag) < 4.0, "back at the checkpoint (%s)" % _player().global_position)
		_check(_player().health == _player().stats.max_health, "full health")
		_check(game_state.score == 1, "keeps the first coin only (%d)" % game_state.score)
		_check(not _level().has_node("Coins/Coin") and _level().has_node("Coins/Coin2"), "only that coin is gone")
		_check(not _level().has_node("Enemies/Slime2") and _level().has_node("Enemies/Slime3"), "only that slime is gone")
		_check(current_scene._coins_total == total, "same total of coins")
		_check(_checkpoints()[1].is_active and not _checkpoints()[2].is_active, "flag still up")
		_check(not events.slice(cursor).any(func(e): return e[0] == "checkpoint"), "not reached again")
	# The next one takes over.
	await _reach_checkpoint(_checkpoints()[2])
	flag = _checkpoints()[2].global_position
	await _die_and_wait()
	_check(_player().global_position.distance_to(flag) < 4.0, "back at the next one")
	# A dead knight doesn't activate one.
	_player().take_damage(999)
	_player().global_position = _checkpoints()[3].global_position + Vector2(0, -2)
	await _frames(20)
	_check(not _checkpoints()[3].is_active, "ignored when dead")


func _test_checkpoint_forgotten() -> void:
	for way: String in ["Restart", "Play Again", "menu"]:
		await _load(GAME)
		await _reach_checkpoint(_checkpoints()[0])
		match way:
			"Restart":
				await _tap_action("pause")
				current_scene.get_node("PauseMenu")._on_restart_button_pressed()
			"Play Again":
				_reach_goal()
				_check(await _wait_event("menu", "level complete"), "screen opened")
				current_scene.get_node("LevelComplete/%AgainButton").pressed.emit()
			"menu":
				game_state.start_level(TEST_LEVEL)
		_check(await _wait_event("scene", "game.tscn"), "level loaded")
		await _frames(2)
		var spawn: Vector2 = _level().get_node("PlayerSpawn").global_position
		_check(_player().global_position.distance_to(spawn) < 20.0, "%s: from the start" % way)
		_check(not _checkpoints()[0].is_active, "%s: flag down" % way)


## The screen of the iPhone, wider than the default window: more enemies are in view, and attack.
func _wide_screen(on := true) -> void:
	root.size = Vector2i(1404, 648) if on else Vector2i(1152, 648)
	_check(is_equal_approx(root.get_visible_rect().size.x, root.size.x), "the view is %s" % root.size)


func _test_checkpoints_safe() -> void:
	_wide_screen()
	for path: String in [LEVEL_1, LEVEL_2, LEVEL_3, LEVEL_4, LEVEL_5, TUTORIAL]:
		game_state.start_level(path)
		await _wait_event("scene", "game.tscn")
		await _frames(60 * 12)
		_check(_player().health == _player().stats.max_health, "%s start is safe" % path.get_file())
		for checkpoint: Node2D in _checkpoints():
			await _reach_checkpoint(checkpoint)
			await _frames(60 * 8)
			_check(_player().is_on_floor() \
				and _player().global_position.distance_to(checkpoint.global_position) < 2.0,
				"%s %s is on the ground (%s)" % [path.get_file(), checkpoint.name, _player().global_position])
			_check(_player().health == _player().stats.max_health, "%s %s is safe" % [path.get_file(), checkpoint.name])
	_wide_screen(false)
	await _back_to_test_level()


func _test_checkpoint_gate() -> void:
	await _start_tutorial()
	_level().get_node("Enemies/FireSlime").take_hit(999)
	_check(await _wait_event("gate", "FireGate open"), "gate open")
	# One of the next group is killed from afar, before the checkpoint.
	_level().get_node("Enemies/Group1").take_hit(999)
	await _reach_checkpoint(_checkpoints()[1])
	await _frames(60)
	var open_y := _tutorial_gate("FireGate").position.y
	await _die_and_wait()
	var gate := _tutorial_gate("FireGate")
	_check(gate.is_open and absf(gate.position.y - open_y) < 0.1, "still open, already up")
	_check(gate.collision.disabled, "nothing in the way")
	_check(not _tutorial_gate("ChargeGate").is_open, "the next one is closed")
	for i in range(2, 5):
		_level().get_node("Enemies/Group%d" % i).take_hit(999)
	_check(await _wait_event("gate", "ChargeGate open"), "opens with the ones that were left")
	await _end_tutorial()


# The tutorial. Positions are in tiles, heights in tiles above its first ground.

const TUTORIAL := "res://levels/tutorial.tscn"
## Height of the ground from the first enemy on.
const TUTORIAL_TOP := 9


## `touch`: as on a phone (gates that need aiming closed, touch texts).
func _start_tutorial(touch := true) -> void:
	Input.emulate_touch_from_mouse = touch  # is_touchscreen_available() follows it
	game_state.start_level(TUTORIAL)
	await _wait_event("scene", "game.tscn")
	await _frames(2)


func _end_tutorial() -> void:
	_bot_move(0.0)
	Input.emulate_touch_from_mouse = false
	await _back_to_test_level()


## Puts the knight on the ground at a tile and height.
func _stand(x: float, level: int) -> void:
	_bot_move(0.0)
	_player().velocity = Vector2.ZERO
	_player().global_position = Vector2(x * 16.0, -level * 16.0 - 1.0)
	await _frames(20)


func _height() -> float:
	return -_player().global_position.y / 16.0


func _tutorial_gate(gate_name: String) -> Node2D:
	return _level().get_node("Tiles/Gates/" + gate_name)


## Holds the aim (or `action`, not aimed) and lets go.
func _shoot(prefix: String, direction: Vector2, frames: int) -> void:
	for a: Array in [["_left", -direction.x], ["_right", direction.x], ["_up", -direction.y], ["_down", direction.y]]:
		if a[1] > 0.0:
			Input.action_press(prefix + a[0], a[1])
	await _frames(frames)
	for side in ["_left", "_right", "_up", "_down"]:
		Input.action_release(prefix + side)


## Casts wind without aiming, runs right and waits to land; returns his height.
func _wind_hop(frames: int) -> float:
	Input.action_press("attack_wind")
	await _frames(frames)
	Input.action_release("attack_wind")
	_bot_move(1.0)
	await _frames(20)
	await _wait_until(func(): return _player().is_on_floor())
	_bot_move(0.0)
	await _frames(20)
	return _height()


func _test_tutorial_climb() -> void:
	await _start_tutorial()
	var player := _player()
	var hint: Label = _level().get_node("Labels/WalkHint")
	_check("analógico" in hint.text, "touch text")
	for label: Label in _level().get_node("Labels").get_children():
		var font := label.get_theme_font("font")
		for c in label.text + label.touch_text:
			_check(font.has_char(c.unicode_at(0)), "the font has '%s'" % c)
	_bot_move(1.0)
	await _frames(240)
	_check(absf(player.global_position.x - (24 * 16 - 6)) < 2.0 and _height() < 0.1, "walks up to the first step")
	_bot_move(0.0)
	_check(absf(await _wind_hop(3) - 2.0) < 0.1, "quick wind climbs the first step")
	await _stand(31.5, 2)
	_check(absf(await _wind_hop(3) - 4.0) < 0.1, "quick wind climbs the second step")
	await _stand(43.5, 4)
	_check(await _wind_hop(3) < 4.1, "quick wind doesn't climb the wall")
	await _stand(43.5, 4)
	_check(absf(await _wind_hop(90) - TUTORIAL_TOP) < 0.1, "charged wind does (%.1f)" % _height())
	await _end_tutorial()


func _test_tutorial_fire() -> void:
	await _start_tutorial()
	var player := _player()
	var enemies := _level().get_node("Enemies")
	# One enemy: it never gets to him, four quick shots kill it.
	await _stand(47.6, TUTORIAL_TOP)
	await _frames(60 * 10)
	_check(player.health == player.stats.max_health, "the enemy doesn't reach him")
	var gate := _tutorial_gate("FireGate")
	for i in 4:
		_check(not gate.is_open, "closed after %d hits" % i)
		await _tap_action("attack")
		await _frames(70)
	_check(gate.is_open, "four quick shots open the gate")
	_check(await _wind_hop(3) > 8.9, "over the ditch")
	_bot_move(1.0)
	_check(await _wait_until(func(): return player.global_position.x > 57.5 * 16, 300), "through the gate")
	# The group: two full charges kill them all, wherever they are walking.
	for wait in [0, 25, 50, 75, 100, 125]:
		await _start_tutorial()
		player = _player()
		enemies = _level().get_node("Enemies")
		await _stand(60.6, TUTORIAL_TOP)
		await _frames(wait)
		for i in 2:
			await _charged_cast("attack")
			await _frames(70)
		var alive := range(1, 5).filter(func(i): 
			var slime := enemies.get_node_or_null("Group%d" % i)
			return slime != null and not slime.is_dead)
		_check(alive.is_empty(), "two charged shots kill the group (wait %d: %s left)" % [wait, alive])
		_check(_tutorial_gate("ChargeGate").is_open, "second gate open")
		_check(player.health == player.stats.max_health, "unhurt")
	await _end_tutorial()


## From the edge of each ledge (or the middle of the third stretch) even a 16:9 screen shows it all, and a phone
## already from two tiles behind it (the camera looks ahead of the knight, to the right).
func _test_tutorial_view() -> void:
	await _start_tutorial()
	var level := _level()
	for part: Array in [
			[48.0, "FireGate", "FireHint", ["FireSlime"]],
			[61.0, "ChargeGate", "ChargedFireHint", ["Group1", "Group2", "Group3", "Group4"]],
			[78.3, "AimGate", "AimHint", ["LeftSlime", "RightSlime"]]]:
		for view: Array in [[0.3, 648.0 * 16 / 9 / 8], [2.0, 648.0 * 19.5 / 9 / 8]]:
			var ahead: float = _player().get_node("Camera2D").look_ahead
			var x: float = (part[0] - view[0]) * 16.0 + ahead
			var half: float = view[1]
			var hint: Label = level.get_node("Labels/" + part[2])
			_check(absf(_tutorial_gate(part[1]).global_position.x - x) < half, "%s in view" % part[1])
			_check(hint.position.x > x - half and hint.position.x + hint.size.x * hint.scale.x < x + half,
				"%s in view" % part[2])
			for enemy: String in part[3]:
				# On a 16:9 screen the one on his left only comes into view when he turns to it.
				var middle := x - 2.0 * ahead if enemy == "LeftSlime" and view[0] < 1.0 else x
				_check(absf(level.get_node("Enemies/" + enemy).global_position.x - middle) < half, "%s in view" % enemy)
			_check(hint.size.y * hint.scale.y <= 37.0, "%s has up to 3 lines" % part[2])
	await _end_tutorial()


func _test_tutorial_aim() -> void:
	# Auto-aim is on, but not for these two: the stretch teaches how to aim.
	_check(root.get_node("Settings").fire_auto_aim, "auto-aim on")
	# From the middle and from closer to either side.
	for x: float in [78.0, 75.5, 79.5]:
		await _start_tutorial()
		var player := _player()
		var gate := _tutorial_gate("AimGate")
		var left: Node2D = _level().get_node("Enemies/LeftSlime")
		var right: Node2D = _level().get_node("Enemies/RightSlime")
		_check(absf(left.global_position.y - right.global_position.y) >= 16.0, "at different heights")
		await _stand(x, TUTORIAL_TOP)
		for side: String in ["move_left", "move_right"]:
			await _tap_action(side)  # Turns that way.
			await _tap_action("attack")
			await _frames(60)
			await _charged_cast("attack")
			await _frames(60)
		_check(left.health == left.max_health and right.health == right.max_health,
			"shots straight ahead miss both from %.1f" % x)
		for slime: Node2D in [left, right]:
			for i in 6:
				if not is_instance_valid(slime) or slime.is_dead:
					break
				await _cast_at(slime)
				await _frames(60)
			_check(not is_instance_valid(slime) or slime.is_dead, "six aimed shots from %.1f kill it" % x)
		_check(player.health == player.stats.max_health, "unhurt")
		_check(gate.is_open, "third gate open")
	await _end_tutorial()


## Where he ends up from the edge of a ledge: "over" or in the pit.
func _crosses(edge: float, back: float, direction: Vector2, frames: int) -> bool:
	await _stand(edge - back, TUTORIAL_TOP)
	await _shoot("wind_aim", direction, frames)
	_bot_move(1.0)
	await _frames(20)
	await _wait_until(func(): return _player().is_on_floor())
	_bot_move(0.0)
	return _height() > 8.9 and _player().global_position.x > (edge + 7.5) * 16.0


func _test_tutorial_diagonal() -> void:
	await _start_tutorial()
	var player := _player()
	for edge: float in [108.0, 120.0]:
		for back: float in [0.0, 0.5, 1.0]:
			for degrees: int in [40, 45, 50, 55]:  # from straight down, backwards
				if degrees == 40 and back == 1.0:
					continue  # A steep shot needs him nearer to the edge.
				var way := Vector2(-sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))
				_check(await _crosses(edge, back, way, 90), "charged at %d degrees, %.1f from edge %d (x %.1f)" % [
					degrees, back, edge, player.global_position.x / 16.0])
		for degrees: int in range(0, 90, 10):
			var way := Vector2(-sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))
			_check(not await _crosses(edge, -0.2, way, 3), "not quick at %d degrees" % degrees)
		for degrees: int in [0, 10, 90]:
			var way := Vector2(-sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))
			_check(not await _crosses(edge, -0.2, way, 90), "not charged at %d degrees" % degrees)
		# Running and charged straight down.
		await _stand(edge - 3.0, TUTORIAL_TOP)
		Input.action_press("attack_wind")
		await _frames(90)
		_bot_move(1.0)
		await _wait_until(func(): return player.global_position.x > edge * 16.0 - 2.0)
		Input.action_release("attack_wind")
		await _frames(20)
		await _wait_until(func(): return player.is_on_floor())
		_check(_height() < 8.9, "not running with a charge straight down")
		# Nor at the last moment of the coyote time.
		for late: int in [3, 6, 8, 9]:
			await _stand(edge - 3.0, TUTORIAL_TOP)
			_bot_move(1.0)
			await _wait_until(func(): return not player.is_on_floor())
			await _frames(late)
			player.get_node("WindCaster").cast(Vector2.DOWN, 1.0)
			await _frames(20)
			await _wait_until(func(): return player.is_on_floor())
			_bot_move(0.0)
			_check(_height() < 8.9, "not with a charge straight down %d frames after the ledge (x %.1f)" % [
				late, player.global_position.x / 16.0])
	await _end_tutorial()


func _test_tutorial_end() -> void:
	await _start_tutorial()
	var player := _player()
	# From the ledges the pit's floor and texts are out of sight.
	for text_name: String in ["PitHint", "PitHint2"]:
		var top: float = _level().get_node("Labels/" + text_name).global_position.y
		var bottom_of_view := -TUTORIAL_TOP * 16.0 - 5.0 + 648.0 / 8
		_check(top > bottom_of_view + 8.0, "%s only shows after a fall" % text_name)
	# From the bottom of the pit, back up the column of blocks on the left, passing
	# through each one from below, only with quick wind.
	await _stand(123.0, -1)
	_bot_move(-1.0)  # All the way to the wall, which the blocks touch.
	await _wait_until(func(): return player.global_position.x < 97.5 * 16.0, 400)
	_bot_move(0.0)
	await _frames(20)
	for level: int in [1, 3, 5, 7, 9]:
		await _tap_action("attack_wind")
		await _frames(20)
		await _wait_until(func(): return player.is_on_floor())
		await _frames(20)
		_check(absf(_height() - level) < 0.1, "through the block and onto it at %d (%.1f)" % [level, _height()])
	# From the top one to the ledge of the long jump.
	_check(absf(await _wind_hop(3) - TUTORIAL_TOP) < 0.1 and player.global_position.x > 101 * 16, "onto the ledge")
	# Coming from the gate: a quick hop goes over the column.
	await _stand(96.7, TUTORIAL_TOP)
	_check(absf(await _wind_hop(3) - TUTORIAL_TOP) < 0.1 and player.global_position.x > 101 * 16, "a hop from the ground reaches the ledge")
	await _stand(133.0, TUTORIAL_TOP)
	_bot_move(1.0)
	_check(await _wait_event("menu", "level complete"), "goal reached")
	_bot_move(0.0)
	var next: Button = current_scene.get_node("LevelComplete/%NextButton")
	_check(next.visible, "there is a next level")
	next.pressed.emit()
	_check(await _wait_event("scene", "next level: level_01"), "level 1 comes next")
	_check(await _wait_event("scene", "game.tscn"), "loaded")
	await _frames(2)
	_check(_level().scene_file_path == LEVEL_1, "in level 1")
	await _end_tutorial()


func _test_tutorial_keyboard() -> void:
	await _start_tutorial(false)
	_check(not _tutorial_gate("AimGate").is_open, "third gate closed: the mouse aims")
	_check("setas" in _level().get_node("Labels/WalkHint").text, "keyboard text")
	_check("arraste" in _level().get_node("Labels/AimHint").text, "mouse aim text")
	await _end_tutorial()


## A simple bot plays the real level with the real controls: it runs right,
## jumps walls and gaps, waits for moving platforms and shoots the slimes in
## its way. If this fails after a level change, some jump is probably
## impossible: the failure message says where the bot stopped.
## With `wind` it never jumps: it shoots quick wind at the ground, the only way up
## on touch.
## Every tile that he can touch is drawn, and nothing that looks like the slab he walks on
## is over the gaps: tools/scenery/moonlight.py and the others make both from the same map.
func _test_level_picture(path: String) -> void:
	await _start(path)
	var ground: TileMapLayer = _level().get_node("Ground")
	var sprite: Sprite2D = _level().get_node("GroundPicture")
	var picture := sprite.texture.get_image()
	# In a dark level the picture is data: its red is how pale the stone is.
	var is_data := sprite.material != null
	var missing := 0
	for cell in ground.get_used_cells():
		var at := Vector2i(ground.to_global(ground.map_to_local(cell)) - sprite.global_position)
		if at.x < 0 or at.x >= picture.get_width():  # past the limits of the camera
			continue
		if picture.get_pixelv(at).a < 1.0:
			missing += 1
	_check(ground.get_used_cells().size() > 500 and missing == 0, "%d tiles without a picture" % missing)
	var pale := 0
	for x in range(int(_level().camera_limit_right / 16.0)):
		for y in range(ground.get_used_rect().position.y + 1, 6):
			var cell := Vector2i(x, y)
			if ground.get_cell_source_id(cell) >= 0 and ground.get_cell_source_id(cell + Vector2i.UP) < 0:
				var corner := Vector2i(cell * 16) - Vector2i(sprite.position)
				for i in 16:
					var pixel := picture.get_pixelv(corner + Vector2i(i, 0))
					if (pixel.r if is_data else pixel.get_luminance()) > 0.2:
						pale += 1
				_check(pale >= 8, "pale edge on the tile %s" % cell)
				pale = 0


func _test_backdrops(path: String) -> void:
	await _start(path)
	var player := _player()
	var size := root.size
	for screen: Vector2i in [Vector2i(1152, 648), Vector2i(1408, 648), Vector2i(1152, 864), Vector2i(2304, 648)]:
		root.size = screen
		for x: float in [60.0, 1500.0, _level().camera_limit_right - 50.0]:
			player.global_position = Vector2(x, -40.0)
			current_scene.camera.reset_smoothing()
			await _frames(3)
			for strip: Sprite2D in _level().get_node("Background").get_children():
				var view: Rect2 = strip.get_canvas_transform().affine_inverse() * strip.get_viewport_rect()
				var area := Rect2(strip.global_position, strip.region_rect.size * strip.scale)
				_check(area.position.x <= view.position.x + 0.1 and area.end.x >= view.end.x - 0.1 \
					and area.end.y >= view.end.y - 0.1, "%s covers %s at x=%d" % [strip.name, screen, x])
				if strip.is_sky:
					_check(area.position.y <= view.position.y + 0.1, "sky from the top, %s" % screen)
	root.size = size
	await _back_to_test_level()


func _test_lamps(path: String) -> void:
	await _start(path)
	var hero: Node2D = _player().get_node("AnimatedSprite2D/Hero")
	var sprite: Sprite2D = _level().get_node("GroundPicture")
	var picture := sprite.texture.get_image()
	var lamps := get_nodes_in_group("lamps")
	_check(lamps.size() > 5, "%d lamps" % lamps.size())
	for lamp: Node2D in lamps:
		var flame := picture.get_pixelv(Vector2i(lamp.global_position - sprite.global_position))
		_check(flame.get_luminance() > 0.8, "%s is on a painted flame (%s)" % [lamp.name, flame])
	for side: float in [-1.0, 1.0]:
		var lamp: Node2D = lamps[0]
		_player().global_position = lamp.global_position + Vector2(-20.0 * side, 36.0)
		_bot_move(side)
		await _frames(3)
		_bot_move(0.0)
		await _frames(2)
		var place: Vector2 = hero.material.get_shader_parameter("lamp_place")
		_check(hero.material.get_shader_parameter("lamp_glow").x > 0.0, "it shines on him")
		_check(place.x > 5.0 and place.y < -10.0, "in front of him, above, looking to %d (%s)" % [side, place])
	for enemy in get_nodes_in_group("enemies").slice(0, 1):
		_check(enemy.get_node("AnimatedSprite2D").material.get_shader_parameter("lamp_glow").x > 0.0, "and on the enemies")
	await _back_to_test_level()


func _test_darkness() -> void:
	await _start(LEVEL_4)
	var scenery: ShaderMaterial = _level().scenery_material
	for sprite: Sprite2D in [_level().get_node("GroundPicture"), _level().get_node("Background/Wall"), _level().get_node("Blocks/Block/Sprite2D")]:
		_check(sprite.material == scenery, "%s is in the dark" % sprite.name)
	var sprite: Sprite2D = _level().get_node("GroundPicture")
	var picture := sprite.texture.get_image()
	for lamp: Node2D in _level().get_node("Lamps").get_children():
		_check(picture.get_pixelv(Vector2i(lamp.global_position - sprite.global_position)).b > 0.8, "%s is on a painted flame" % lamp.name)
	# Far from the candles, only his hands shine: one with fire, one with wind.
	var player := _player()
	player.global_position = Vector2(1720, -48)
	current_scene.camera.reset_smoothing()
	await _frames(30)
	var near := _lights_near(player.global_position)
	_check(near.size() == 2, "two hands (%s)" % [near])
	_check(near.any(func(l): return l.w > 0.5) and near.any(func(l): return l.w < -0.3), "fire and wind (%s)" % [near])
	Input.action_press("attack_wind")
	await _frames(40)
	near = _lights_near(player.global_position)
	_check(near.size() == 1 and near[0].w < -0.5, "only wind while he charges it (%s)" % [near])
	Input.action_release("attack_wind")
	await _frames(90)
	await _tap_action("attack")
	await _frames(12)
	_check(_lights_near(player.global_position + Vector2(50, -10), 30.0).size() == 1, "his fire shines on its way")
	await _frames(240)
	_check(_lights_near(player.global_position).size() == 2, "and goes out")
	await _start(LEVEL_3)
	await _tap_action("attack")
	await _frames(5)
	_check(get_nodes_in_group("lamps").size() == _level().get_node("Lamps").get_child_count(), "no such lights in the other levels")
	await _back_to_test_level()


## No coin depends on the arc of one jump: he gets it by standing or riding under it, or by
## jumping straight up from the ground.
func _test_coins_in_reach(path: String, riding: int) -> void:
	await _start(path)
	var player := _player()
	var rides := 0
	for coin: Node2D in get_nodes_in_group("coins"):
		var from := coin.global_position
		var ground := _ray(from, from + Vector2(0, 60))
		_check(not ground.is_empty(), "%s has ground under it" % coin.get_path())
		if ground.is_empty():
			continue
		var height: float = ground.position.y - from.y
		if ground.collider is AnimatableBody2D:
			rides += 1
			_check(coin.get_parent() == ground.collider, "%s moves with its platform" % coin.get_path())
			player.global_position = from + Vector2(0, height - 2.0)
			player.velocity = Vector2.ZERO
			var before: int = game_state.score
			var coin_name := coin.get_path()
			await _wait_until(func(): return game_state.score > before, 30)
			_check(game_state.score == before + 1, "riding gets %s" % coin_name)
		else:
			_check(height <= 14.0 or height <= 45.0 and _ray(from, from + Vector2(0, -16)).is_empty(), "%s is %d px high" % [coin.name, height])
	_check(rides == riding, "%d coins on platforms" % rides)
	await _back_to_test_level()


func _test_thorns(path: String) -> void:
	await _start(path)
	var sprite: Sprite2D = _level().get_node("GroundPicture")
	var picture := sprite.texture.get_image()
	var is_data := sprite.material != null  # see _test_level_picture()
	var thorns := _level().get_node("Thorns").get_children()
	for thorn: Node2D in thorns:
		for side: float in [-1.0, 1.0]:  # Always in a hole, from wall to wall.
			for up: float in [8.0, 24.0]:
				var inside := thorn.global_position + Vector2(side * (thorn.scale.x * 8.0 - 2.0), -up)
				_check(not _ray(inside, inside + Vector2(side * 4.0, 0)).is_empty(), "%s: wall on the side %d, %d px up" % [thorn.name, side, up])
		for i in int(thorn.scale.x):
			var tile := Vector2i(thorn.global_position - sprite.global_position) + Vector2i(int((i - thorn.scale.x / 2.0) * 16), -16)
			var pale := 0
			for x in 16:
				for y in 13:
					var pixel := picture.get_pixelv(tile + Vector2i(x, y))
					pale += int((pixel.r if is_data else pixel.get_luminance()) > 0.7)
			_check(pale >= 4, "%s is painted on its tile %d (%d)" % [thorn.name, i, pale])
	for i in thorns.size():
		await _start(path)
		get_nodes_in_group("enemies").map(func(slime): slime.free())
		var thorn: Node2D = _level().get_node("Thorns").get_child(i)
		var player := _player()
		player.global_position = thorn.global_position + Vector2(0, -20)
		player.velocity = Vector2.ZERO
		await _frames(30)
		_check(player.health == player.stats.max_health - 20, "%s hurts once (hp %d)" % [thorn.name, player.health])
		var side := 1.0  # Forward, or back to the left if there is only a tall wall ahead.
		var above := thorn.global_position + Vector2(0, -40)
		if _ray(above, above + Vector2(thorn.scale.x * 8.0 + 8.0, 0)):
			side = -1.0
		var edge := thorn.scale.x * 8.0 + 12.0  # From its middle.
		await _wait_until(player.can_act, 60)
		for frame in 60 * 2:  # He jumps out before it hurts again.
			_bot_move(side)
			if player.is_on_floor():
				Input.action_press("jump")
			elif player.velocity.y >= 0.0:
				Input.action_release("jump")
			if (player.global_position.x - thorn.global_position.x) * side > edge:
				break
			await physics_frame
		_bot_move(0.0)
		Input.action_release("jump")
		_check((player.global_position.x - thorn.global_position.x) * side > edge and player.health == player.stats.max_health - 20,
			"%s lets him out (x %.0f, hp %d)" % [thorn.name, player.global_position.x, player.health])
	await _back_to_test_level()


## Levels made for the touch stick: nothing moves, there is ground under everything, and what he has
## to land on is at least 5 tiles wide, unless a wall stops him there.
func _test_wide_ground(path: String) -> void:
	await _start(path)
	_check(_level().find_children("*", "AnimatableBody2D", true, false).is_empty(), "no moving platforms")
	var ground: TileMapLayer = _level().get_node("Ground")
	var heights: Array[int] = []  # The row of the floor, from the left: the lowest ground of each column.
	for x in int(_level().camera_limit_right / 16.0):
		var row := ground.get_used_rect().end.y - 1
		_check(ground.get_cell_source_id(Vector2i(x, row)) >= 0, "a floor on the tile %d" % x)
		while ground.get_cell_source_id(Vector2i(x, row - 1)) >= 0:
			row -= 1
		heights.append(row)
	var start := 0
	for x in range(1, heights.size()):
		if heights[x] == heights[start]:
			continue
		var is_ledge := start > 0 and heights[start - 1] > heights[start] and heights[x] > heights[start]
		_check(not is_ledge or x - start >= 5, "room to land on the tiles %d to %d" % [start, x - 1])
		start = x
	await _back_to_test_level()


## The rows of the map: floors as [from tile, to tile, row], from the left.
func _floors() -> Array:
	var ground: TileMapLayer = _level().get_node("Ground")
	var out := []
	for x in int(_level().camera_limit_right / 16.0):
		var row := ground.get_used_rect().end.y - 1
		while ground.get_cell_source_id(Vector2i(x, row - 1)) >= 0:
			row -= 1
		if out and out[-1][2] == row:
			out[-1][1] = x + 1
		else:
			out.append([x, x + 1, row])
	return out


## The owner's rule: no patterns repeated. Measures what can be measured: every big climb and every
## big drop has a height of its own, and every group of enemies its own mix or kind of place.
func _test_no_repeats(path: String) -> void:
	await _start(path)
	var floors := _floors()
	var steps := {}
	for i in range(1, floors.size() - 1):  # The last one is the wall at the end.
		var rise: int = floors[i - 1][2] - floors[i][2]
		if absi(rise) >= 5:
			_check(not rise in steps, "a step of %d tiles only once (tiles %s and %d)" % [rise, steps.get(rise), floors[i][0]])
			steps[rise] = floors[i][0]
	var groups := {}
	for i in range(1, floors.size() - 1):
		var kinds := []
		for enemy: Node2D in get_nodes_in_group("enemies"):
			if enemy.position.x >= floors[i][0] * 16 and enemy.position.x < floors[i][1] * 16:
				kinds.append(enemy.debug_category)
		if kinds:
			kinds.sort()
			var in_hole: bool = floors[i - 1][2] < floors[i][2] - 2 and floors[i + 1][2] < floors[i][2] - 2
			var is_ledge: bool = floors[i - 1][2] > floors[i][2] and floors[i + 1][2] > floors[i][2]
			var group := "%s%s" % [", ".join(kinds), " in a pit" if in_hole else " on a ledge" if is_ledge else ""]
			_check(not group in groups, "only one group of %s (tiles %s and %d)" % [group, groups.get(group), floors[i][0]])
			groups[group] = floors[i][0]
	print("  steps %s\n  groups %s" % [steps, groups])
	await _back_to_test_level()


## With the three tars of the well after him, he climbs to the niche: no leap gets there.
func _test_climb_refuge() -> void:
	await _start(LEVEL_4)
	var player := _player()
	await _drop_on_floor(179)
	await _bot_climb()
	_bot_move(0.0)
	_check(player.global_position.y < 32.0 - 16.0 * 7, "in the niche (%s)" % player.global_position.round())
	var health: int = player.health
	var cursor := events.size()
	await _frames(60 * 8)
	_check(player.health == health, "safe there")
	_check(not events.slice(cursor).any(func(e): return e[0] == "player" and "damage" in e[1]), "nothing touches him")
	await _drop_on_floor(186)  # The top, over the den: he sees the two tars, and they don't get to him.
	await _frames(60 * 8)
	_check(player.health == health, "safe over the den")
	await _back_to_test_level()


## Every hop of level 1 that isn't a plain step, from standing still, with quick wind alone:
## over its holes, and out of them when he falls in.
func _test_level_1_hops() -> void:
	await _start(LEVEL_1)
	get_nodes_in_group("enemies").map(func(slime): slime.free())
	for hop: Array in [  # What it is, from x and height in tiles, to x and height.
			["onto the loft", 808, 2, 880, 3], ["from the loft over the enemies", 1098, 3, 1162, 3],
			["onto the bridge", 1274, 3, 1338, 3], ["to its lower half", 1434, 3, 1516, 1],
			["out of the river", 1622, -3, 1642, -1], ["and up its bank", 1686, -1, 1706, 1],
			["over the open grave", 2762, 1, 2826, 1], ["out of the grave", 2806, -1, 2826, 1],
			["over the moat", 3306, 2, 3372, 0], ["out of the moat", 3350, -2, 3370, 0],
			["to the castle", 3450, 0, 3498, 2], ["back to the island", 3466, -2, 3446, 0]]:
		var player := _player()
		player.global_position = Vector2(hop[1], 31 - 16 * hop[2])
		player.velocity = Vector2.ZERO
		await _frames(20)
		await _bot_hop(true, hop[3])
		_check(player.is_on_floor() and absf(player.global_position.y - (32 - 16 * hop[4])) < 3.0, "%s (%s)" % [hop[0], player.global_position.round()])
	await _back_to_test_level()


## Climbs that forgive: a third and two thirds of a second after he gets to each wall, holding on.
func _test_shafts() -> void:
	for late: int in [20, 40]:
		await _start(LEVEL_4)
		get_nodes_in_group("enemies").map(func(slime): slime.free())
		for climb: Array in [[55, 12], [113, 12], [125, 18], [179, 8], [177, 16]]:  # From that tile, to that height.
			if climb[0] == 177:
				await _walk_to_edge()  # The niche halfway up the last one, where he is now.
			else:
				await _drop_on_floor(climb[0])
			await _bot_climb(late)
			_bot_move(0.0)
			_check(_player().global_position.y < 33.0 - 16.0 * climb[1], "%d frames late, he gets to the top from the tile %d (%s)" % [late, climb[0], _player().global_position.round()])
	await _drop_on_floor(207)  # Fallen in the abyss, he climbs its walls back to where he came from.
	await _bot_climb(20)
	_bot_move(0.0)
	for tile: int in [100, 205]:  # Out of the wide pit, and up over the abyss: a full charge.
		await _drop_on_floor(tile)
		var from := _player().global_position.y
		await _bot_charge()
		await _frames(10)
		await _wait_until(func(): return _player().is_on_floor())
		_bot_move(0.0)
		_check(_player().global_position.y < from - 40.0, "up from the tile %d" % tile)
	await _back_to_test_level()


## The way through level 5, one mechanic after another, against its enemies. The bot of
## _test_playthrough() only knows how to go right; here he also goes back. `late`: how many
## frames after he gets to a wall he shoots at it.
func _test_level_5(late: int, fight: bool) -> void:
	await _start(LEVEL_5)
	if not fight:
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
	var player := _player()
	await _bot_walk(56.0)  # The breach, the gatehouse, the foot of the wall.
	await _bot_leap(1.0)  # There and back: to the wall, off it to the ledge behind him, and over the wall.
	await _bot_wall(late)
	await _bot_kick_off(-1.0)
	_check(_is_at(47, 54, 10), "on the ledge behind him (%s)" % _tile())
	await _bot_walk(53.0)
	await _bot_leap(1.0)
	await _bot_land()
	_check(_is_at(58, 64, 15), "on top of the wall (%s)" % _tile())
	await _bot_walk(95.5)  # The gallery, and the drop: off the wall into the floor below, before the thorns.
	_bot_move(1.0)
	await _frames(20)
	await _wait_until(func(): return player.global_position.y > 32.0 - 9.6 * 16.0)
	var hurt: int = player.health
	await _frames(late)
	await _bot_kick_off(-1.0)
	_check(_is_at(86, 95, 8) and player.health == hurt, "off the wall into the floor below (%s)" % _tile())
	await _bot_walk(71.0)
	await _bot_land()
	_check(_is_at(64, 78, 1), "in the cellar (%s)" % _tile())
	await _bot_walk(77.4)
	await _bot_leap(1.0, Vector2(-1, 1).normalized())
	await _bot_land()
	_check(_is_at(86, 99, 1), "over the pit, under a low ceiling (%s)" % _tile())
	for i in 6:  # The wraith may break the charge: then he fights it, and tries again, also from inside the crater.
		await _bot_walk(111.4 if player.global_position.x < 112 * 16.0 else 115.0)
		await _bot_leap(1.0)
		await _bot_land()
		if player.global_position.x > 118 * 16.0:
			break
	await _wait_until(func(): return _is_at(118, 136, 1), 120)  # A wraith may have thrown him.
	_check(_is_at(118, 136, 1), "over the crater (%s)" % _tile())
	await _bot_walk(147.0)
	await _bot_leap(1.0)  # The wide shaft: charging on the wall, holding on to it.
	var side := 1.0
	for i in 8:
		await _bot_wall(late)
		if player.is_on_floor():
			break
		player.get_node("WindCaster").press()
		await _frames(85)
		player.get_node("WindCaster").release(Vector2.ZERO)
		side = -side
		_bot_move(side)
	_bot_move(0.0)
	_check(_is_at(150, 158, 13), "up the wide shaft (%s)" % _tile())
	await _bot_walk(157.0)
	await _bot_leap(1.0)  # The abyss: a full charge, and one more tap in the air.
	await _frames(25 + late)
	player.get_node("WindCaster").press()
	player.get_node("WindCaster").release(Vector2.ZERO)
	await _bot_land()
	_check(_is_at(166, 171, 12), "over the abyss (%s)" % _tile())
	await _bot_walk(170.2)  # A hop over the top of the chimney.
	await _bot_jump(true)
	_bot_move(1.0)
	await _bot_land()
	_check(_is_at(174, 183, 11), "past the chimney (%s)" % _tile())
	await _bot_walk(208.0)
	_bot_move(1.0)
	_check(await _wait_until(func(): return player.player_state == player.PlayerState.WIN, 200), "goal reached (%s, hp %d)" % [_tile(), player.health])
	_bot_move(0.0)
	_check(_checkpoints().all(func(c): return c.is_active), "every checkpoint is on the way")
	await _back_to_test_level()


## What happens to whoever fails in level 5: every pit has a way out, forward.
func _test_level_5_falls() -> void:
	await _start(LEVEL_5)
	get_nodes_in_group("enemies").map(func(enemy): enemy.free())
	var player := _player()
	for leap: Array in [[84, 86, 99, 1], [115, 118, 136, 1]]:  # The low pit and the crater: from that tile, to where.
		await _drop_on_floor(leap[0])
		await _bot_leap(1.0)
		await _bot_land()
		_check(_is_at(leap[1], leap[2], leap[3]), "out of the pit at the tile %d (%s)" % [leap[0], _tile()])
	await _drop_on_floor(172)  # The bottom of the abyss leads to a chimney.
	var side := 1.0
	_bot_move(side)
	await _bot_jump(true)
	for i in 12:
		await _bot_wall(20)
		if player.is_on_floor():
			break
		player.get_node("WindCaster").press()
		player.get_node("WindCaster").release(Vector2.ZERO)
		side = -side
		_bot_move(side)
	_bot_move(0.0)
	_check(player.global_position.y < 32.0 - 10.5 * 16.0, "up the chimney (%s)" % _tile())
	# Without its mechanic, nothing gets him through: a straight leap over the abyss, steering back in the drop.
	await _bot_place(156, 13)
	await _bot_leap(1.0)
	await _bot_land()
	_check(_is_at(158, 174, 4), "the abyss asks for one more push (%s)" % _tile())
	await _bot_place(95, 14)
	_bot_move(1.0)
	await _wait_until(func(): return not player.is_on_floor())
	await _frames(6)
	_bot_move(-1.0)
	await _wait_until(func(): return player.health < 100)
	_check(player.health == 80, "the drop asks for a kick (%s)" % _tile())
	_bot_move(0.0)
	await _back_to_test_level()


func _tile() -> String:
	var at := _player().global_position
	return "tile %.1f, height %.1f" % [at.x / 16.0, (32.0 - at.y) / 16.0]


## On the floor of that height, between those tiles.
func _is_at(from: int, to: int, height: int) -> bool:
	var at := _player().global_position
	return _player().is_on_floor() and at.x > from * 16.0 - 8.0 and at.x < to * 16.0 + 8.0 and absf(32.0 - height * 16.0 - at.y) < 3.0


func _bot_place(tile: int, height: int) -> void:
	_bot_move(0.0)
	_player().global_position = Vector2(tile * 16 + 8, 30 - height * 16)
	_player().velocity = Vector2.ZERO
	await _frames(20)


## Walks to that tile, either way, up steps with quick wind, and stops to fight whoever is near.
func _bot_walk(tile: float) -> void:
	var player := _player()
	var side := signf(tile * 16.0 - player.global_position.x)
	for frame in 60 * 90:
		if (tile * 16.0 - player.global_position.x) * side <= 0.0 or not player.can_act() and player.health <= 0:
			break
		var foe: Node2D = null
		for enemy: Node2D in get_nodes_in_group("enemies"):
			var eye := Vector2(0, -9)
			if not enemy.is_dead and player.global_position.distance_to(enemy.global_position) < 135.0 \
					and not _ray(player.global_position + eye, enemy.global_position + eye) \
					and (foe == null or player.global_position.distance_to(enemy.global_position) < player.global_position.distance_to(foe.global_position)):
				foe = enemy
		var diver := _diver()
		if diver and player.is_on_floor():  # It dives at where he was: he runs out of the way.
			_bot_move(signf(player.global_position.x - diver.global_position.x))
			await physics_frame
			continue
		if foe and player.is_on_floor():
			_bot_move(0.0)
			await _fight(foe)
			continue
		_bot_move(side)
		var pos := player.global_position
		if player.is_on_floor() and _ray(pos + Vector2(0, -8), pos + Vector2(14 * side, -8)):
			player.get_node("WindCaster").press()
			player.get_node("WindCaster").release(Vector2.ZERO)
			await _frames(6)
		await physics_frame
	_bot_move(0.0)
	await _frames(8)


## A wraith that is coming down on him, if any.
func _diver() -> Node2D:
	for enemy: Node2D in get_nodes_in_group("enemies"):
		if enemy.debug_category == "wraith" and enemy.phase == 2 and not enemy.is_dead \
				and enemy._dive.dot(_player().global_position - enemy.global_position) > 0.0:
			return enemy
	return null


## A full charge, shot down or that way, and off to that side.
func _bot_leap(side: float, way := Vector2.ZERO) -> void:
	var caster: Node2D = _player().get_node("WindCaster")
	_bot_move(0.0)
	await _frames(10)
	caster.press()
	await _frames(90)
	caster.release(way)
	_bot_move(side)
	await _frames(6)


## Until he is next to a wall in the air, and `late` frames more. Or on the ground.
func _bot_wall(late: int) -> void:
	var player := _player()
	await _frames(9)
	await _wait_until(func(): return player.is_on_floor() or absf(player.get_node("WindCaster")._default_dir().x) > 0.1, 120)
	if not player.is_on_floor():
		await _frames(late)


## Quick wind at the wall he is on, and off to that side until he lands.
func _bot_kick_off(side: float) -> void:
	_player().get_node("WindCaster").press()
	_player().get_node("WindCaster").release(Vector2.ZERO)
	_bot_move(side)
	await _bot_land()


func _bot_land() -> void:
	await _frames(4)
	await _wait_until(func(): return _player().is_on_floor(), 300)
	_bot_move(0.0)
	await _frames(2)


## Right, until there is no more ground ahead.
func _walk_to_edge() -> void:
	var player := _player()
	_bot_move(1.0)
	await _wait_until(func(): return _ray(player.global_position + Vector2(9, -4), player.global_position + Vector2(9, 12)).is_empty())
	_bot_move(0.0)
	await _frames(10)


## Late by a sixth to half a second after he gets to the wall, he still gets up. A quick hop
## alone never does, or the level wouldn't teach the kick.
func _test_kicks() -> void:
	await _start(LEVEL_3)
	get_nodes_in_group("enemies").map(func(enemy): enemy.free())
	for kick: Array in KICKS + KICKS_OUT:
		for late: int in [-1, 10, 20, 30]:
			var player := _player()
			player.global_position = Vector2(kick[3] * 16.0 + 8.0, 31.0 - 16.0 * kick[2])
			player.velocity = Vector2.ZERO
			await _frames(30)
			await _bot_kick(kick[4], late)
			_bot_move(0.0)
			var up: float = (32.0 - player.global_position.y) / 16.0 - kick[2]
			_check(up < 2.5 if late < 0 else up > 2.5, "%s from the tile %d: %.1f tiles up" % [
				"only a hop" if late < 0 else "kick %d frames late" % late, kick[3], up])
	await _back_to_test_level()


func _is_on(kick: Array) -> bool:
	var at := _player().global_position
	return at.x > kick[0] * 16.0 and at.x < kick[1] * 16.0 and absf(at.y - 32.0 + 16.0 * kick[2]) < 4.0


## A quick hop to the wall on that side and, `late` frames after he gets there, a tap of wind
## off it. Until he lands. Negative: only the hop.
func _bot_kick(side: float, late := 12) -> void:
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	_bot_move(0.0)
	await _frames(25)  # the cooldown
	_bot_move(side)
	caster.press()
	caster.release(Vector2.ZERO)
	await _frames(8)
	await _wait_until(func(): return player.is_on_floor() or absf(caster._default_dir().x) > 0.1, 90)
	if late >= 0:
		await _frames(late)
		caster.press()
		caster.release(Vector2.ZERO)
		_bot_move(-side)
		await _frames(4)
	await _wait_until(func(): return player.is_on_floor(), 300)


## Every obstacle of level 2: quick wind fails, a full charge gets there.
func _test_charged_jumps() -> void:
	await _start(LEVEL_2)
	get_nodes_in_group("enemies").map(func(enemy): enemy.free())
	var down := Vector2.ZERO  # Not aimed.
	var diagonal := Vector2(-1.0, 1.3).normalized()
	# What, from that x, how high (in tiles), where he should get to: x and height.
	for jump: Array in [
			["the first wall", 326.0, 0, 345.0, 4, down],
			["the gallery", 490.0, 4, 580.0, 6, down],
			["the hole in the roof", 1050.0, 0, 1095.0, 5, down],
			["the pit of the bell", 1340.0, 5, 1444.0, 5, down],
			["out of the pit of the bell", 1430.0, 0, 1445.0, 5, down],
			["the floor of the tower", 1776.0, 7, 1720.0, 12, down],
			["the top of the tower", 1830.0, 12, 1845.0, 16, down],
			["the leap down", 1980.0, 16, 2100.0, 13, down],
			["out of the pit after the tower", 2086.0, 9, 2101.0, 13, down],
			["out of the chapel", 2534.0, 11, 2549.0, 16, down],
			["the aimed leap", 2684.0, 16, 2820.0, 16, diagonal],
			["out of the last pit", 2806.0, 12, 2821.0, 16, down]]:
		_check(not await _wind_leap(jump, 2), "quick wind isn't enough for %s" % jump[0])
		_check(await _wind_leap(jump, 80), "charged wind is enough for %s" % jump[0])
	_check(not await _wind_leap(["", 2684.0, 16, 2820.0, 16, down], 80), "the last leap has to be aimed")
	await _back_to_test_level()


## Whether wind held for `hold` frames takes him there (see _test_charged_jumps()).
func _wind_leap(jump: Array, hold: int) -> bool:
	var player := _player()
	_bot_move(0.0)
	player.global_position = Vector2(jump[1], 31.0 - 16.0 * jump[2])
	player.velocity = Vector2.ZERO
	await _frames(20)
	await _wait_until(func(): return player.is_on_floor())
	var caster: Node2D = player.get_node("WindCaster")
	caster.press()
	await _frames(hold)
	var side := signf(jump[3] - jump[1])
	_bot_move(side)
	caster.release(jump[5])
	await _frames(12)
	for i in 180:
		if (jump[3] - player.global_position.x) * side <= 0.0:
			_bot_move(0.0)
		if player.is_on_floor():
			break
		await physics_frame
	_bot_move(0.0)
	return absf(player.global_position.y - (32.0 - 16.0 * jump[4])) < 3.0 and (jump[3] - player.global_position.x) * side < 4.0


## The places of level 2 made for charging, or to look before going down: 15 s there cost nothing.
func _test_maw_refuges() -> void:
	_wide_screen()
	for place: Array in [["over the nave", 490.0, 4.0], ["before the aisle", 842.0, 2.0], ["before the guarded choir", 1336.0, 5.0],
			["the foot of the tower", 1700.0, 7.0], ["before the chapel", 2216.0, 13.0], ["the ledge of the chapel", 2384.0, 13.5], ["over the last pit", 2680.0, 16.0]]:
		await _start(LEVEL_2)
		var player := _player()
		player.global_position = Vector2(place[1], 31.0 - 16.0 * place[2])
		await _frames(60 * 15)
		_check(player.health == player.stats.max_health and absf(player.global_position.x - place[1]) < 2.0, "%s is safe" % place[0])
	_wide_screen(false)
	await _back_to_test_level()


## Puts him on the lowest ground of that column.
func _drop_on_floor(tile: int) -> void:
	var player := _player()
	var y := 100.0
	while _level().get_node("Ground").get_cell_source_id(Vector2i(tile, floori(y / 16))) >= 0:
		y -= 16.0
	player.global_position = Vector2(tile * 16 + 8, y)
	player.velocity = Vector2.ZERO
	await _frames(20)
	await _wait_until(func(): return player.is_on_floor())


## The lights of a dark level that are close to `point`: place, reach and strength.
func _lights_near(point: Vector2, distance := 40.0) -> Array:
	var scenery: ShaderMaterial = _level().scenery_material
	var lights: PackedVector4Array = scenery.get_shader_parameter("lights")
	return Array(lights.slice(0, scenery.get_shader_parameter("light_count"))).filter(func(light: Vector4):
		return Vector2(light.x, light.y).distance_to(point) < distance)


func _test_level_light(path: String) -> void:
	await _start(path)
	var hero := _player().get_node("AnimatedSprite2D/Hero")
	_check(hero.material != null and hero.material.get_shader_parameter("has_light"), "light on the hero")
	for enemy in get_nodes_in_group("enemies"):
		_check(enemy.get_node("AnimatedSprite2D").material.get_shader_parameter("has_light") == true, "light on %s" % enemy.name)
	# The shader knows his body from the hands and effects by the size of the sheet.
	for sheet: Texture2D in hero.TEXTURES:
		_check(sheet == hero.BODY or sheet.get_size() != hero.BODY.get_size(), "his body has a size of its own")
	await _back_to_test_level()
	_check(_player().get_node("AnimatedSprite2D/Hero").material == null, "no light in a level without it")
	_check(get_nodes_in_group("enemies")[0].get_node("AnimatedSprite2D").material.get_shader_parameter("has_light") != true, "nor on its enemies")


func _start(path: String) -> void:
	game_state.start_level(path)
	await _wait_event("scene", "game.tscn")
	await _frames(2)


## `charged`: where a jump or quick wind doesn't get, he may use charged wind.
func _test_playthrough(path: String, wind: bool, charged := false) -> void:
	await _start(path)
	var player := _player()
	var jump_target: Node2D = null  # what the knight is jumping to...
	var jump_offset := Vector2.ZERO  # ...and the landing point relative to it
	var waited := 0  # frames at an edge, for an enemy below to leave
	var done := false
	# He never dodges nor parries, so where enemies attack he may die once, and go on from the checkpoint.
	var lives := 1 if get_nodes_in_group("enemies").any(func(enemy): return "phase" in enemy) else 0
	for frame in 60 * 180:
		done = player.player_state == player.PlayerState.WIN
		if player.player_state == player.PlayerState.DEATH and lives > 0:
			lives -= 1
			_bot_move(0.0)
			await _wait_event("player", "reloading level", 400)
			await _wait_event("scene", "game.tscn", 400)
			await _frames(30)
			player = _player()
			jump_target = null
		if done or player.player_state == player.PlayerState.DEATH:
			break
		var move := 1.0
		if not player.is_on_floor():
			if player.velocity.y >= 0.0:  # Held on the way up: a full jump.
				Input.action_release("jump")
			if jump_target:
				var dx := jump_target.global_position.x + jump_offset.x - player.global_position.x
				move = signf(dx) if absf(dx) > 3.0 else 0.0
		else:
			jump_target = null
			var pos := player.global_position
			var leap := _dodge_leap(pos)
			if leap != Vector2.INF:
				_bot_move(leap.x)
				await physics_frame
				continue
			if path == LEVEL_1 and await _bot_level_1(pos, wind):
				continue
			var slime := _slime_ahead(pos)
			if slime:
				_bot_move(0.0)
				await _fight(slime)
				continue
			var kicks := (KICKS + KICKS_OUT).filter(func(k): return path == LEVEL_3 and _is_on(k))
			if kicks:
				var way: float = kicks[0][3] * 16.0 + 8.0 - pos.x
				if absf(way) > 8.0:
					_bot_move(signf(way))
					await physics_frame
				else:
					await _bot_kick(kicks[0][4])
				continue
			if not _ray(pos + Vector2(9, -4), pos + Vector2(9, 12)) and _slime_below(pos) \
					and not (charged and _find_landing(pos, true)):  # Over it, he can go.
				_bot_move(0.0)  # Don't drop on its head.
				waited += 1
				if charged and waited > 300:
					waited = 0
					await _bot_charge()  # Tars don't walk away from him: he leaps over them.
				await physics_frame
				continue
			var wall := _ray(pos + Vector2(0, -8), pos + Vector2(14, -8))
			if wall:
				# Land on top of it instead of flying past.
				if charged and _ray(pos + Vector2(0, -8), pos + Vector2(0, -90)).get("collider") is StaticBody2D:
					await _bot_charge()  # Up through a wooden floor.
					continue
				if charged and _is_wall(pos + Vector2(14, 0), [48, 72, 96]):
					await _bot_climb()
					continue
				jump_target = wall.collider
				jump_offset = wall.position + Vector2(14, 0) - jump_target.global_position
				if charged and _ray(pos + Vector2(0, -56), pos + Vector2(14, -56)):
					await _bot_charge()
				else:
					await _bot_jump(wind)
			elif charged and _is_wall(pos + Vector2(40, 0), [56, 72]) and not _is_wall(pos + Vector2(40, 0), [90]) \
					and not _is_wall(pos + Vector2(40, 0), [8]):
				await _bot_charge()  # Up onto a roof, before he is under it.
			elif not _ray(pos + Vector2(9, -4), pos + Vector2(9, 76 if charged else 60)) or _over_thorns(pos + Vector2(14, 0)):
				var landing := _find_landing(pos)
				if landing and not _slime_near(landing.position) \
						and not await _is_leaving(landing.collider, pos):
					jump_target = landing.collider
					jump_offset = landing.position - jump_target.global_position
					await _bot_jump(wind)
				elif charged and landing.is_empty() and _find_landing(pos, true):
					_bot_move(0.0)
					landing = await _bot_charge(true)
					if landing:
						jump_target = landing.collider
						jump_offset = landing.position - jump_target.global_position
				elif charged and _is_wall(pos + Vector2(80, 0), [24]) and not _is_wall(pos + Vector2(80, 0), [88]):
					await _bot_charge()  # A higher ledge on the other side.
				elif charged and _in_niche(pos):
					await _bot_climb()  # Halfway up a shaft: the rest of it.
					continue
				elif charged and landing.is_empty() and _ray(pos + Vector2(14, 0), pos + Vector2(14, 400)):
					pass  # A shaft: he drops in, against its far wall.
				else:
					move = 0.0  # Wait for a platform, or for a slime to walk away.
		_bot_move(move)
		await physics_frame
	_bot_move(0.0)
	Input.action_release("jump")
	_check(_checkpoints().all(func(c): return c.is_active), "every checkpoint is on the way")
	_check(done, "goal reached (stopped at %s, tile %d, hp %d)" % [
		player.global_position.round(), int(player.global_position.x / 16), player.health])


## A script error stops a scenario halfway without failing any check, so it counts as a failure.
class ScriptErrors extends Logger:
	var tests: SceneTree

	func _init(run: SceneTree) -> void:
		tests = run

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			tests.failures.append("%s: script error at %s:%d: %s" % [tests.current, file, line, rationale if rationale else code])


# --- the roguelite (autoload Run, run/) ------------------------------------------

## Goes to a room made of these blocks. `plan` and `more` are put over its plan and the state of the run.
func _go_to_room(blocks: Array, plan := {}, more := {}) -> void:
	paused = false
	run.start()
	await _wait_event("scene", "game.tscn")
	run.state.merge({prize = "coins", doors = [{prize = "heart", risky = false}, {prize = "shop", risky = false}, {prize = "upgrade", risky = true}]}, true)
	run.state.merge(more, true)
	run.state.plan = {biome = 0, blocks = blocks, is_finale = false, risky = false, locked = false, difficulty = 0, treasure = {}}
	run.state.plan.merge(plan, true)
	run._go(false)
	await _wait_event("scene", "game.tscn")
	await _frames(20)


func _room() -> Node2D:
	return _level().get_node("Room")


## Until nothing more comes, killed at once.
func _kill_waves() -> void:
	for i in 60 * 25:
		for enemy in get_nodes_in_group("enemies"):
			if not enemy.is_dead:
				enemy.take_hit(999)
		if _room().is_clear:
			return
		await physics_frame


## Whatever the first block, he can look around where he comes in.
func _test_room_starts() -> void:
	_wide_screen()
	for id: StringName in MAIN_WAYS:
		for difficulty in 4:
			await _go_to_room([id], {difficulty = difficulty})
			var from := events.size()
			var safe := 0
			while safe < 60 * 8 and _player().health == _player().stats.max_health:
				safe += 1
				await physics_frame
			var by := events.slice(from).filter(func(e): return "WINDUP" in e[1] or "damage from" in e[1]).map(func(e): return e[0] + " " + e[1])
			_check(safe >= 60 * 8, "%s, level %d: unhurt for a while (%.1f s; %s)" % [id, difficulty, safe / 60.0, by.slice(0, 3)])
	_wide_screen(false)


## He waits by the doors, at both ends, and calls all of the last block; then they are thrown there.
func _test_doors_safe() -> void:
	_wide_screen()
	for id: StringName in MAIN_WAYS:
		await _go_to_room([id], {difficulty = 3})
		var piece: Dictionary = _room().pieces[-1]
		var border: float = piece.x * 16.0
		var foes := get_nodes_in_group("enemies")
		var reached := {}
		for door: Node2D in _room()._doors + [_room()._prize]:
			door.process_mode = Node.PROCESS_MODE_DISABLED  # he stays
		for i in 60 * 24:
			var player := _player()
			player.health = player.stats.max_health
			if i % 480 == 0:
				player.global_position = _room().place(piece, [1.0, 10.0, 0.5][i / 480], 0) - Vector2(0, 1)
				_show_knight()
			if i == 960:  # right beside it, and pushed by the wind
				for foe: Node2D in foes.filter(func(foe): return is_instance_valid(foe) and not foe.is_dead):
					foe.global_position = _room().place(piece, -2.0, 0)
					foe.take_hit(0, player, Vector2(500, -200))
			for foe in foes:
				if is_instance_valid(foe) and not foe.is_dead and foe.global_position.x >= border:
					reached[foe.debug_category] = true
			await physics_frame
		_check(reached.is_empty(), "%s: got to the doors: %s" % [id, reached.keys()])
	_wide_screen(false)


## Puts him on a place of the room (see Room.spots()).
func _stand_at(key: String, index := 0) -> void:
	_player().global_position = _room().spots(key)[index] - Vector2(0, 1)
	_player().velocity = Vector2.ZERO


func _panel() -> CanvasLayer:
	return current_scene.get_node("RunPanel")


## Presses the button of the open screen with that name or text.
func _press_panel(what: String) -> void:
	await _wait_until(func(): return _panel()._is_ready())
	for button: Button in _panel().find_children("*", "Button", true, false):
		if button.name == what or what in button.text:
			_check(not button.disabled, "can press %s" % what)
			button.pressed.emit()
			return
	_check(false, "there is a button %s" % what)


func _block(id: String) -> Dictionary:
	return biomes.ALL[0].blocks[id]


## Every enemy of its waves.
func _ambush(id: String) -> Array:
	return _block(id).get("ambush", []).reduce(func(all, wave): return all + wave, [])


## All that a biome can give is about what its shop costs.
func _test_economy() -> void:
	var floor_coins := 0
	for id: String in biomes.deck(0):
		var data := _block(id)
		floor_coins += data.get("coins", []).size() + data.get("extra", []).size() + int(data.has("treasure"))
	var most: int = floor_coins + run.BONUS_COINS + run.COINS_PRIZE + run.RISKY_COINS
	var shop: int = 2 * run.PRICE_UPGRADE + run.PRICE_HEAL
	print("  coins: %d in the blocks, %d at most, the shop costs %d" % [floor_coins, most, shop])
	_check(most >= shop * 0.9 and most <= shop * 1.15, "%d coins for a shop of %d" % [most, shop])


## Every block on its own: its ends fit any other, what is in it stands on something, and nothing comes after the doors.
func _test_blocks() -> void:
	var up := Vector2(0, -40)
	for id: String in biomes.deck(0):
		await _go_to_room([id], {difficulty = 3})
		var data := _block(id)
		var piece: Dictionary = _room().pieces[1]
		_check(_player().is_on_floor(), "%s: he starts on the floor" % id)
		_check(data.ground[0][2] == 0 and data.ground[0][1] >= 3 and data.ground[-1][1] - data.ground[-1][0] >= 3, "%s: flat ends" % id)
		var things := {coin = data.get("coins", []) + data.get("extra", []) + ([data.treasure] if data.has("treasure") else []),
			foe = data.get("foes", []).map(func(foe): return foe.slice(1)), ambush = _ambush(id).map(func(foe): return foe.slice(1))}
		for kind: String in things:
			for thing: Array in things[kind]:
				var at: Vector2 = _room().place(piece, thing[0], thing[1])
				_check(not _ray(at + Vector2(0, -3), at + Vector2(0, 4)).is_empty() and _ray(at + Vector2(0, -20), at + Vector2(0, -3)).is_empty(),
					"%s: %s at %s stands on something" % [id, kind, thing])
				_check(_is_free(at), "%s: %s at %s is not inside the ground" % [id, kind, thing])
				if kind != "coin":
					_check(thing[0] >= 6.0, "%s: %s at %s is seen before he gets there" % [id, kind, thing])
		_check(_ambush(id).all(func(foe): return foe[1] > 3.0 and foe[1] < data.width - 2.5), "%s: the ambush is inside the bars" % id)
		var kinds := [0, 1, 2, 3].map(func(level): return data.foes.filter(func(foe): return foe[3] <= level).size())
		_check(kinds[0] >= 3 and kinds[1] > kinds[0] and kinds[2] > kinds[1] and kinds[3] > kinds[2], "%s: more and more enemies %s" % [id, kinds])
		_check(get_nodes_in_group("enemies").size() == data.get("foes", []).size(), "%s: its enemies" % id)
		_check(_level().get_node("Room").get_children().filter(func(node): return node.scene_file_path.ends_with("aether.tscn")).size() == things.coin.size(), "%s: its coins" % id)
		# The doors are the last thing: past them, only the wall.
		var doors: Array = _room().spots("doors")
		for thing: Node2D in get_nodes_in_group("enemies") + get_nodes_in_group("coins"):
			_check(thing.global_position.x < _room().spots("prize")[0].x - 32.0, "%s: %s is before the prize and the doors" % [id, thing.name])
		_check(_room().spots("prize")[0].x < doors[0].x, "the prize is before the doors")
		_check(not _ray(doors[-1] + Vector2(0, -10), doors[-1] + Vector2(80, -10)).is_empty() and not _ray(doors[-1] + Vector2(0, -190), doors[-1] + Vector2(80, -190)).is_empty(), "only rock after the doors")
		for spot: Vector2 in doors:
			_check(_ray(spot + up, spot + Vector2(0, -2)).is_empty() and not _ray(spot + Vector2(0, -4), spot + Vector2(0, 4)).is_empty(), "a door fits")
	await _back_to_test_level()


## Maws and slimes don't leave their floor: from any other, he would shoot them without danger. So no other floor of
## the room may see theirs, from as far as the fire goes.
func _test_no_perches() -> void:
	var some := 0
	for id: String in biomes.deck(0):
		await _go_to_room([id], {difficulty = 3})
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		var piece: Dictionary = _room().pieces[1]
		var slow := func(foes: Array): return foes.filter(func(foe): return foe[0] in ["m", "s"])
		var ends := [0.0, _room().pieces[-1].x + 20.0]
		for foe: Array in slow.call(_block(id).foes):
			_check_no_perch(id, foe, piece, ends)
			some += 1
		var gates: Array = _block(id).get("gates", [1.5, _block(id).width - 1.5]).map(func(x): return piece.x + x)
		for foe: Array in slow.call(_ambush(id)):
			_check_no_perch(id + " (ambush)", foe, piece, gates)
			some += 1
	await _go_to_room([], {is_finale = true})
	for wave: Array in _block("patio").waves:
		for foe: Array in wave.filter(func(foe): return foe[0] in ["m", "s"]):
			_check_no_perch("patio", foe, _room().pieces[0], [0.0, 48.0])
			some += 1
	_check(some > 10, "there are some (%d)" % some)
	await _back_to_test_level()


## `ends`: the tiles between which he and it can be.
func _check_no_perch(what: String, foe: Array, piece: Dictionary, ends: Array) -> void:
	var at: Vector2 = _room().place(piece, foe[1], foe[2])
	var is_floor := func(spot: Vector2): return not _ray(spot + Vector2(0, -4), spot + Vector2(0, 4)).is_empty()
	# All the floor that it can walk.
	var walk := [at.x, at.x]
	for side: int in 2:
		var way := side * 2 - 1
		while walk[side] > ends[0] * 16.0 and walk[side] < ends[1] * 16.0 and is_floor.call(Vector2(walk[side] + 9.0 * way, at.y)) \
				and _ray(Vector2(walk[side], at.y - 6), Vector2(walk[side] + 11.0 * way, at.y - 6)).is_empty():
			walk[side] += 2.0 * way
	var seen_from := []
	for column in range(int(ends[0] * 2), int(ends[1] * 2)):
		for row in range(-20, 20):
			var spot := Vector2(column * 8.0 + 4.0, 32.0 + row * 16.0)
			if spot.y < at.y - 160.0:
				continue  # the top of the walls at the ends, out of his reach
			if spot.y == at.y and spot.x > walk[0] - 12.0 and spot.x < walk[1] + 12.0 or not is_floor.call(spot) or not _is_free(spot):
				continue
			var hand := spot + Vector2(0, -9)
			for x in range(int(walk[0]), int(walk[1]) + 1, 8):
				var body := Vector2(x, at.y - 7)
				if hand.distance_to(body) <= 260.0 and _ray(hand, body).is_empty():
					seen_from.append((spot / 16.0 - Vector2(piece.x, 2.0)) * Vector2(1, -1))
					break
	_check(seen_from.is_empty(), "%s: %s is safely shot from %s" % [what, foe, seen_from.slice(0, 4)])


## Room for the knight to stand here: a ray that begins inside the ground doesn't see it.
func _is_free(floor_spot: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = Vector2(10, 14)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform.origin = floor_spot + Vector2(0, -9)
	return _player().get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## What to do in each block, in its tiles: walk to, hop with quick wind to, or leap with charged wind to.
const MAIN_WAYS := {
	degraus = [], baixada = [], tres = [["walk", 16], ["walk", 18]], muro = [], costas = [], aqueduto = [],
	capela = [["walk", 8], ["hop", 8], ["hop", 8]],
	ponte = [["walk", 4.4], ["hop", 9], ["walk", 14.4], ["hop", 20.5]],
	torre = [["walk", 20.6], ["hop", 17], ["walk", 15.6], ["hop", 14.2], ["walk", 13.5], ["hop", 13.5]],
	plataforma = [["walk", 26.4], ["hop", 31]],
	fosso = [["walk", 8.4], ["hop", 13], ["walk", 17.4], ["hop", 21]],
	atalho = [["walk", 3], ["hop", 3], ["hop", 3], ["walk", 5.5], ["hop", 8.5]],
	poco = [["walk", 7.4], ["hop", 13]],
	barranco = [["walk", 8]],
	jazigo = [["walk", 4], ["hop", 7.5], ["walk", 10.4], ["hop", 16]],
}
const OPTIONAL_WAYS := {
	plataforma = [],
	capela = [["walk", 18.4], ["walk", 8], ["hop", 8], ["hop", 8]],
	ponte = [["walk", 23]],
	atalho = [["walk", 7.4], ["hop", 12], ["walk", 15.4], ["hop", 20], ["walk", 23.4], ["hop", 28]],
	poco = [["walk", 10], ["walk", 13.4], ["hop", 18], ["walk", 21.4], ["walk", 17.6], ["hop", 13], ["walk", 10], ["leap", 13]],
	muro = [["walk", 12.4], ["leap", 15], ["walk", 18.6], ["walk", 14.4]],
	costas = [["walk", 8.8], ["leap", 6], ["walk", 1.6]],
	barranco = [["walk", 6.4], ["hop", 10.5], ["walk", 19]],
	aqueduto = [["walk", 8.4], ["hop", 12], ["walk", 15.4], ["hop", 21], ["walk", 24.4], ["hop", 30], ["walk", 33.6]],
	jazigo = [["walk", 4], ["hop", 7.5], ["walk", 13], ["walk", 6.8], ["walk", 19], ["walk", 13], ["leap", 16.5]],
}


## `take`: stops at the chest, when it opens, for the two embers in it.
func _follow(way: Array, block := 0, to_doors := true, take := false) -> void:
	var from: float = _room().pieces[1 + block].x
	for step: Array in way:
		match step[0]:
			"walk": await _bot_walk(from + step[1])
			"hop": await _bot_hop(true, (from + step[1]) * 16.0)
			"leap": await _bot_leap_to((from + step[1]) * 16.0)
		if take and _room().get_node("Treasure").is_open:
			take = false
			await _frames(60)
			for i in 2:
				if not _room().has_node("Treasure/Thing%d" % i):
					continue  # touched on the way
				await _bot_walk(_room().get_node("Treasure/Thing%d" % i).global_position.x / 16.0)
				await _wait_until(func(): return not _room().has_node("Treasure/Thing%d" % i), 90)
	if to_doors:
		await _bot_walk(_room().spots("doors")[2].x / 16.0)


## Whole rooms, as they are dealt: he gets from the first block to the doors.
func _test_dealt_rooms() -> void:
	for ids: Array in biomes.deal(0):
		await _go_to_room(ids)
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		for i in ids.size():
			await _bot_walk(_room().pieces[1 + i].x + 1.0)
			await _follow(MAIN_WAYS[ids[i]], i, i == ids.size() - 1)
		_check(_player().global_position.distance_to(_room().spots("doors")[2]) < 16.0 and _player().health == 100, "%s: gets to the last door unhurt (%s)" % [ids, _tile()])
	await _back_to_test_level()


## The main way of every block takes nothing but quick wind, and hurts nobody.
func _test_block_ways() -> void:
	_check(biomes.deck(0).all(func(id): return MAIN_WAYS.has(id)), "a way through every block")
	for id: String in MAIN_WAYS:
		await _go_to_room([id])
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		var coins: int = game_state.score
		await _follow(MAIN_WAYS[id])
		_check(game_state.score - coins >= _block(id).get("coins", []).size(), "%s: its coins are on the way (%d of %d)" % [id, game_state.score - coins, _block(id).get("coins", []).size()])
		_check(_player().global_position.distance_to(_room().spots("doors")[2]) < 16.0, "%s: gets to the last door (%s)" % [id, _tile()])
		_check(_player().health == 100, "%s: unhurt" % id)
	await _back_to_test_level()


## Every thin platform of the blocks is also a way back down.
func _test_block_drops() -> void:
	var some := 0
	for id: String in biomes.deck(0):
		await _go_to_room([id])
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		var spots: Array[Vector2] = []
		for ledge in current_scene.find_children("*", "StaticBody2D", true, false):
			if ledge.scene_file_path.ends_with("one_way_platform.tscn"):
				for x in range(-14, 15, 2):
					spots.append(ledge.global_position + Vector2(x, -4))
		some += spots.size()
		var held := await _held_at(spots)
		_check(held.is_empty(), "%s: held at %s" % [id, held])
	_check(some > 100, "some thin platforms (%d places)" % some)
	await _back_to_test_level()


## The optional ways can be done, give all that they promise, and come back to the main one.
func _test_block_extras() -> void:
	_check(biomes.deck(0).filter(func(id): return _block(id).has("extra")).size() == OPTIONAL_WAYS.size(), "a try at every optional way")
	for id: String in OPTIONAL_WAYS:
		var data := _block(id)
		_check(data.extra.size() + int(data.has("treasure")) == 2 and not data.has("coins"), "%s: the risk pays, the main way doesn't" % id)
		await _go_to_room([id], {treasure = {block = id, prize = "heart"}} if data.has("treasure") else {})
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		_player().take_damage(2)
		await _frames(140)
		_player().health = 60
		var coins: int = game_state.score
		await _follow(OPTIONAL_WAYS[id], 0, true, data.has("treasure"))
		_check(game_state.score - coins >= data.extra.size(), "%s: %d of the %d coins" % [id, game_state.score - coins, data.extra.size()])
		_check(_player().health == (100 if data.has("treasure") else 60), "%s: its treasure, and no harm (health %d)" % [id, _player().health])
		_check(_player().global_position.distance_to(_room().spots("doors")[2]) < 16.0, "%s: and to the last door (%s)" % [id, _tile()])
	await _back_to_test_level()


## Hundreds of deals: every rule of the rooms holds.
func _test_deals() -> void:
	var firsts := {}
	for i in 200:
		var deal: Array = biomes.deal(0)
		var all: Array = deal[0] + deal[1] + deal[2]
		firsts[deal[0][0]] = true
		_check(all.size() == 15 and all.all(func(id): return all.count(id) == 1), "15 blocks, none twice")
		for index in 3:
			_check(deal[index].size() == 5 and biomes.is_good_room(0, deal[index], index), "a good room")
	_check(firsts.size() > 5, "the runs are different (%d)" % firsts.size())
	var kinds := {}
	var locked := [0, 0]
	var hearts := 0
	run.start()
	await _wait_event("scene", "game.tscn")
	for i in 300:
		run.state.number = 1 + i % 2
		var doors: Array = run._pick_doors()
		var risky := doors.filter(func(door): return door.risky).size()
		kinds[risky] = kinds.get(risky, 0) + 1
		_check(doors.size() == 3 and doors.any(func(door): return door.prize != doors[0].prize), "3 doors, not all with the same")
		hearts += doors.filter(func(door): return door.prize == "heart").size()
		_check(run.state.number == 1 or doors.any(func(door): return door.prize == "shop" and not door.risky), "a shop on the way to the third room")
		locked[0] += int(run._make_plan(false).locked)
		locked[1] += int(run._make_plan(true).locked)
	_check(kinds.size() == 2 and kinds.has(0) and kinds.has(1), "3 normal ones, or 2 and a risky one %s" % kinds)
	_check(hearts > 10 and hearts < 75, "health is rare behind the doors (%d in 300)" % hearts)
	_check(locked[0] > 90 and locked[0] < 180 and locked[1] > 210 and locked[1] < 300, "the risky ones lock more often %s" % [locked])
	await _back_to_test_level()


## The last block closes on both sides once he is in, and only then its enemies come.
func _test_ambush() -> void:
	for id: String in biomes.deck(0).filter(func(id): return _block(id).has("ambush")):
		await _go_to_room(["degraus", id], {locked = true, risky = true, difficulty = 3})
		get_nodes_in_group("enemies").map(func(enemy): enemy.free())
		await process_frame
		var room := _room()
		var trap: Dictionary = room.trap()
		var gates: Array = room._gates
		_check(trap.id == id and gates.size() == 2 and not room.is_clear, "%s: the last block has the gates" % id)
		_player().global_position = room.place(trap, 0.5, 0) - Vector2(0, 1)
		await _frames(30)
		_check(not room.is_locked and get_nodes_in_group("enemies").is_empty(), "%s: nobody before he goes in" % id)
		_player().global_position = room.place(trap, 4.0 if id != "tres" else 3.8, 0) - Vector2(0, 1)
		if _block(id).has("gates"):
			_player().global_position = room.place(trap, _block(id).gates[0] + 2.4, _block(id).ambush[0][0][2]) - Vector2(0, 1)
		await _frames(5)
		_check(room.is_locked and get_nodes_in_group("enemies").is_empty(), "%s: it closes first" % id)
		await _wait_until(func(): return get_nodes_in_group("enemies").size() == _block(id).ambush[0].size(), 300)
		_check(get_nodes_in_group("enemies").size() == _block(id).ambush[0].size(), "%s: all of the first wave come" % id)
		var stray: Node2D = get_nodes_in_group("enemies")[0]
		stray.global_position.x = gates[1].global_position.x + 60.0
		await _frames(3)
		_check(stray.global_position.x < gates[1].global_position.x, "%s: none gets out" % id)
		await _frames(30)
		for side in 2:
			var at: Vector2 = gates[side].global_position
			_check(not _ray(at + Vector2(-30, -10), at + Vector2(30, -10)).is_empty() and not _ray(at + Vector2(-30, -300), at + Vector2(30, -300)).is_empty(), "%s: closed at the end %d" % [id, side])
		_check(room._prize.is_locked, "%s: the prize waits" % id)
		await _kill_waves()
		await _frames(60)
		_check(room.is_clear and not room._prize.is_locked, "%s: open again" % id)
		_check(run.state.kills == _ambush(id).size(), "%s: both waves came (%d)" % [id, run.state.kills])
		for gate: Node2D in gates:
			var at := gate.global_position
			_check(_ray(at + Vector2(-14, -60), at + Vector2(14, -60)).is_empty(), "%s: the bars are gone" % id)
	await _back_to_test_level()


## A whole run, killing at once and going from spot to spot.
func _test_run_flow() -> void:
	var runs: int = run.history.runs
	run.start()
	await _wait_event("scene", "game.tscn")
	await _frames(5)
	_check(run.history.runs == runs + 1 and run.state.number == 1, "a new run")
	_check(run.state.prize == "upgrade", "an upgrade first")
	var seen := []
	for number in range(1, biomes.total_rooms()):
		var state: Dictionary = run.state
		var last: bool = number == biomes.total_rooms() - 1
		_check(state.number == number and state.plan.blocks.size() == 5 and not state.plan.blocks.any(func(id): return id in seen), "room %d has 5 new blocks" % number)
		seen += state.plan.blocks
		_check(_room().pieces.size() == 7 and _room()._doors.size() == (1 if last else 3), "the doors of room %d" % number)
		if state.plan.locked:
			_stand_at("prize")
			await _frames(10)
			_check(not _room()._prize.is_open, "the prize is locked until the ambush is over")
			var trap: Dictionary = _room().trap()
			_player().global_position = _room().place(trap, 4.0 if trap.id != "tres" else 3.8, 0) - Vector2(0, 1)
			if trap.data.has("gates"):
				_player().global_position = _room().place(trap, trap.data.gates[0] + 2.4, trap.data.ambush[0][0][2]) - Vector2(0, 1)
			await _frames(5)
			await _kill_waves()
		else:
			_check(_room().is_clear, "an open room can be run through")
		get_nodes_in_group("enemies").map(func(enemy): enemy.queue_free())
		_stand_at("doors", 0)
		await _frames(70)
		_check(run.state.number == number, "the doors open after the prize")
		var coins: int = game_state.score
		_stand_at("prize")
		if state.prize == "shop":
			await _frames(10)
		else:
			await _frames(60)
			if state.prize == "upgrade":
				_player().global_position = _room()._prize.get_node("Thing0").global_position - Vector2(0, 1)
			await _wait_until(func(): return paused, 100)
		match state.prize:
			"upgrade":
				_check(paused, "the choice pauses the game")
				_check(game_state.score >= coins + run.BONUS_COINS, "some aether with the rune")
				await _press_panel(_panel()._offers[0])
			"shop":
				await _press_panel("Sair")
			"coins":
				_check(game_state.score >= coins + run.COINS_PRIZE, "coins")
		if state.plan.risky:
			_check(game_state.score >= coins + run.RISKY_COINS, "more coins for the risk")
		await _frames(3)
		_check(not paused, "back to the room")
		var health: int = _player().health
		var wallet: int = game_state.score
		_stand_at("doors", 1)
		var door: Dictionary = state.doors[0 if last else 1]
		_check(await _wait_event("scene", "game.tscn", 300), "through the door")
		await _frames(5)
		_check(run.state.prize == door.prize and run.state.plan.risky == door.risky, "to the room of that door")
		_check(_player().health == health and game_state.score >= wallet, "with the same health and coins")
		await _wait_until(func(): return not root.get_node("Transition")._busy)
	_check(run.is_finale() and _room().pieces.size() == 1, "the final challenge at the end")
	_check(run.state.upgrades.size() > 0, "upgrades kept")
	var kills: int = run.state.kills
	await _kill_waves()
	await _frames(3)
	_check(run.state.kills - kills == 30, "30 enemies in waves (%d)" % (run.state.kills - kills))
	var goals := _room().get_children().filter(func(node): return node.scene_file_path.ends_with("goal.tscn"))
	_check(goals.size() == 1, "the flag comes")
	_stand_at("goal")
	_check(await _wait_until(func(): return _panel().visible, 300), "the end screen")
	_check(not run.active and run.history.best == biomes.total_rooms() and not run.can_resume(), "won, and nothing left to go on with")
	await _press_panel("Menu")
	await _wait_event("scene", "main_menu.tscn")
	await _back_to_test_level()


func _test_run_death() -> void:
	await _go_to_room(["capela"])
	run.add_upgrade("gale")
	run.state.coins = 7
	run._arrive({prize = "coins", risky = true})
	run._go(false)
	await _wait_event("scene", "game.tscn")
	await _frames(5)
	# Leaving and coming back: the same room, with what he had.
	var saved: Dictionary = run.saved.duplicate(true)
	_player().take_damage(20)
	await _load(MAIN_MENU)
	var button: Button = current_scene.get_node("%RunButtons/ContinueRun")
	_check(str(saved.number) in button.text, "the menu says which room")
	button.pressed.emit()
	await _wait_event("scene", "game.tscn")
	await _frames(5)
	_check(run.state.plan == saved.plan and run.state.doors == saved.doors and run.has("gale"), "the run goes on in its room")
	_check(game_state.score == 7 and _player().health == 100, "with the coins and health he came in with")
	_check(run._fits(saved), "a good save")
	saved.rooms[0][0] = "gone"
	_check(not run._fits(saved) and not run._fits({number = 3, id = "capela"}), "a save with what isn't there anymore")
	_check(not current_scene.get_node("PauseMenu").get_node("%RestartButton").visible, "no restart in a run")
	_player().take_damage(999)
	_check(await _wait_until(func(): return _panel().visible, 400), "death ends the run")
	_check(not run.active and not run.can_resume(), "it is over")
	await _press_panel("Nova partida")
	await _wait_event("scene", "game.tscn")
	await _frames(5)
	_check(run.active and run.state.number == 1 and run.state.upgrades.is_empty() and run.state.coins == 0, "a new one starts from nothing")
	# In a level, nothing of the run is left.
	run.add_upgrade("heart")
	await _start(LEVEL_1)
	_check(not run.has("heart") and _player().stats.max_health == 100 and _level().get_node_or_null("Room") == null, "the levels stay as they are")
	await _back_to_test_level()


func _test_run_shop() -> void:
	await _go_to_room(["ponte"], {}, {prize = "shop"})
	game_state.add_coins(60 - game_state.score)
	_player().take_damage(60)
	await _frames(140)
	_stand_at("prize")
	await _frames(4)
	var offers: Array = _panel()._offers.duplicate()
	await _press_panel("heal")
	_check(_player().health == 80 and game_state.score == 60 - run.PRICE_HEAL, "bought health (%d)" % _player().health)
	_check(_panel().find_children("heal", "Button", true, false).is_empty(), "health is sold once")
	await _press_panel("Trocar")
	_check(game_state.score == 60 - run.PRICE_HEAL - run.PRICE_REROLL and not _panel()._offers[0] in offers, "other upgrades")
	var bought: String = _panel()._offers[0]
	await _press_panel(bought)
	_check(run.has(bought) and _panel()._offers.size() == 1 and paused, "bought an upgrade, still in the shop")
	await _press_panel("Sair")
	_check(not paused, "left the shop")
	await _back_to_test_level()


## Each upgrade does what it says, in the yard of the castle.
func _test_upgrades() -> void:
	await _go_to_room([], {is_finale = true})
	get_nodes_in_group("enemies").map(func(enemy): enemy.free())
	var player := _player()
	var fire: Node2D = player.get_node("FireCaster")
	var wind: Node2D = player.get_node("WindCaster")
	var before := [fire.current_spell().charge_time, fire.current_spell().radius, wind.current_spell().length]
	for id in ["short_fuse", "big_blast", "gale"]:
		run.add_upgrade(id)
	_check(is_equal_approx(fire.current_spell().charge_time, before[0] * 0.7) and is_equal_approx(fire.current_spell().radius, before[1] * 1.3) \
		and is_equal_approx(wind.current_spell().length, before[2] * 1.3), "the numbers of the spells")
	run.state.upgrades.clear()
	run.upgrades_changed.emit()
	_check(is_equal_approx(fire.current_spell().radius, before[1]), "and back")

	player.take_damage(40)
	run.add_upgrade("heart")
	_check(player.stats.max_health == 120 and player.health == 80, "more health, full")
	run.add_upgrade("harvest")
	for i in 30:
		run.count_kill()
	_check(player.health == 100 and game_state.score == 0, "30 kills give one back, and no coins")
	await _wait_until(func(): return not player.is_invulnerable() and player.can_act(), 300)

	# Fire: two shots, and flames on the ground.
	player.global_position = Vector2(21 * 16, 31)
	await _frames(20)
	run.add_upgrade("twin_fire")
	var slime := _add_slime(Vector2(26 * 16, 32))
	slime.max_health = 306
	slime.health = 306
	fire.cast(Vector2.RIGHT)
	await _frames(60)
	_check(slime.health == 256, "the second shot hits too (%d)" % slime.health)
	run.state.upgrades = ["embers"]
	fire.cast(Vector2(1, 0.1).normalized())
	await _frames(150)
	_check(slime.health >= 156 and slime.health <= 206, "the flames burn it (%d)" % slime.health)
	slime.free()

	# Wind takes the fire to the others.
	run.state.upgrades = ["wildfire"]
	var burning := _add_slime(Vector2(23 * 16, 32))
	var near := _add_slime(Vector2(25.5 * 16, 32))
	fire._cooldown = 0.0
	fire.cast(Vector2.RIGHT)
	await _frames(30)
	_check(burning.health == 75 and near.health == 100, "only the first is hit")
	wind.cast(Vector2.RIGHT)
	await _frames(20)
	_check(near.health <= 75, "the wind burns the other (%d)" % near.health)
	burning.free()
	near.free()

	# Slams that shake those around.
	run.state.upgrades = ["impact"]
	var thrown := _add_slime(Vector2(41 * 16, 32))
	var bystander := _add_slime(Vector2(40 * 16, 32))
	thrown.max_health = 306
	thrown.health = 306
	thrown.take_hit(0, player, Vector2(300, -60))
	thrown.arm_slam({gust = 1, charge = 0.0, min_speed = 110.0, transfer = 0.8})
	await _frames(30)
	_check(thrown.health < 306 and bystander.health < 100, "the slam hurts both (%d, %d)" % [thrown.health, bystander.health])
	thrown.free()
	bystander.free()

	# Landing from high up.
	run.state.upgrades = ["landing"]
	var below := _add_slime(Vector2(20 * 16, 32))
	player.global_position = Vector2(18.8 * 16, 32 - 90)
	player.velocity = Vector2.ZERO
	await _frames(5)
	await _wait_until(func(): return player.is_on_floor())
	await _frames(2)
	_check(below._knocked and below._knock_velocity.x > 0.0, "blown away from him")
	below.free()

	# Two pushes in the air.
	for upgrades: Array in [[], ["second_wind"]]:
		run.state.upgrades = upgrades
		await _frames(5)
		await _wait_until(func(): return player.is_on_floor())
		player.global_position = Vector2(18.8 * 16, 32 - 100)
		player.velocity = Vector2.ZERO
		await _frames(20)
		var pushes := 0
		for i in 3:
			if player.can_air_push():
				pushes += 1
				player.push(Vector2(0, -200), true)
		_check(pushes == 1 + upgrades.size(), "%d pushes in the air" % pushes)
	await _back_to_test_level()


## The test of the charges (Developer menu): off, as always; on, charged fire costs and hits pay it back.
func _test_fire_charges() -> void:
	var settings := root.get_node("Settings")
	await _start(SANDBOX_COMBAT)
	_level().get_node("Enemies/EnemySpawner").free()
	var player := _player()
	player.global_position = Vector2(100, -1)
	await _frames(10)
	var fire: Node2D = player.get_node("FireCaster")
	_check(not fire.uses_charges(), "off by default")
	settings.set_tuning("fire/uses_charges", 1.0)
	_check(fire.uses_charges() and fire.charges == 3, "full when turned on")
	for i in 4:
		fire.press()
		await _frames(120)
		_check(is_equal_approx(fire.charge(), 1.0 if i < 3 else 0.0), "charge %d" % i)
		fire.release(Vector2.LEFT)
		await _frames(20)
		_check(fire.charges == maxi(2 - i, 0), "%d charges left" % fire.charges)
	var slime := _add_slime(Vector2(150, 0))
	slime.max_health = 9999
	slime.health = 9999
	for i in 4:
		_check(fire.charges == 0, "not yet")
		fire._cooldown = 0.0
		fire.cast(Vector2.RIGHT)
		await _frames(30)
	_check(fire.charges == 1, "4 hits give one back (%d)" % fire.charges)
	slime.free()
	player.get_node("WindCaster").press()
	await _frames(100)
	_check(player.get_node("WindCaster").charge() == 1.0, "the wind is always free")
	player.get_node("WindCaster").release(Vector2.ZERO)
	settings.reset_tuning(["fire/uses_charges"] as Array[String])
	_check(not fire.uses_charges(), "off again")
	await _back_to_test_level()


# --- helpers -----------------------------------------------------------------

func _scenario(title: String, body: Callable) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only=") and not arg.trim_prefix("--only=") in title:
			return
		if arg.begins_with("--part="):
			var part := arg.trim_prefix("--part=").split("/")
			_scenarios += 1
			if _scenarios % int(part[1]) != int(part[0]) % int(part[1]):
				return
	current = title
	var before := failures.size()
	# The freeze of a blow at the end of the last one, which is timed in real seconds.
	await _wait_until(func(): return Engine.time_scale == 1.0)
	paused = false  # nor its open menu
	await body.call()
	print("%s  %s" % ["PASS" if failures.size() == before else "FAIL", title])


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append("%s: %s" % [current, what])


func _on_logged(category: String, message: String) -> void:
	events.append([category, message])


func _load(path: String) -> void:
	paused = false
	game_state.forget_checkpoint()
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


## Until the fire can be cast again.
func _fire_ready() -> void:
	await _frames(25)
	await _wait_until(func(): return _player().get_node("FireCaster")._cooldown <= 0.0)


## Holds the aim toward `target` until one spell is cast.
## `quick`: as soon as he can, like a player with a slime coming, and ahead of it if it moves.
func _cast_at(target: Node2D, quick := false) -> void:
	var caster: Node2D = _player().get_node("FireCaster")
	# Wait out the cooldown first.
	if quick:
		await _wait_until(func(): return caster._cooldown <= 0.0)
	else:
		await _fire_ready()
	if not is_instance_valid(target):
		return
	var offset := target.global_position + Vector2(0, -9) - caster.global_position
	if quick:
		var before := target.global_position
		await _frames(2)
		if not is_instance_valid(target):
			return
		offset += (target.global_position - before) * 30.0 * offset.length() / caster.current_spell().speed
	var dir := offset.normalized()
	Input.action_press("aim_right", maxf(dir.x, 0.0))
	Input.action_press("aim_left", maxf(-dir.x, 0.0))
	Input.action_press("aim_down", maxf(dir.y, 0.0))
	Input.action_press("aim_up", maxf(-dir.y, 0.0))
	await _frames(1)
	for a in ["aim_left", "aim_right", "aim_up", "aim_down"]:
		Input.action_release(a)
	if quick:
		await _frames(2)  # until it leaves


## One moment of a fight: the wind sends away who gets near and what they throw, and the fire goes to it whenever it is ready.
func _fight(foe: Node2D) -> void:
	var wind: Node2D = _player().get_node("WindCaster")
	var offset := foe.global_position - _player().global_position
	for shot: Node2D in get_nodes_in_group("enemy_projectiles"):
		var way := shot.global_position - wind.global_position
		if way.length() < 40.0 and not shot.is_deflected and wind._cooldown <= 0.0:
			wind.press()
			wind.release(way.normalized())  # Sent back.
			await _frames(2)
			return
	if offset.length() < 48.0 and wind._cooldown <= 0.0 and not foe.is_stunned():
		wind.press()
		wind.release(Vector2(signf(offset.x), 0.0))
		await _frames(2)
	elif _player().get_node("FireCaster")._cooldown <= 0.0:
		await _cast_at(foe, true)
	else:
		await physics_frame


func _bot_move(x: float) -> void:
	for a in [["move_right", x], ["move_left", -x]]:
		if a[1] > 0.0:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


## Holds jump, or shoots quick wind at the ground and waits for its push.
func _bot_jump(wind: bool) -> void:
	if not wind:
		Input.action_press("jump")
		return
	var player := _player()
	_bot_move(1.0)
	Input.action_press("attack_wind")
	await _frames(2)
	Input.action_release("attack_wind")
	for i in 15:
		if player.velocity.y < -200.0:
			break
		await physics_frame


## Charges the wind in full and shoots it at the ground. `gap`: only when it would take him
## over the gap ahead; returns where to (see _find_landing()).
func _bot_charge(gap := false) -> Dictionary:
	var player := _player()
	_bot_move(0.0)
	Input.action_press("attack_wind")
	await _frames(90)
	var landing := {}
	for i in 600:
		landing = _find_landing(player.global_position, true) if gap else {}
		if not gap or landing and not await _is_leaving(landing.collider, player.global_position):
			break
		await physics_frame
	_bot_move(1.0)
	Input.action_release("attack_wind")
	for i in 15:
		if player.velocity.y < -300.0:
			break
		await physics_frame
	return landing


## A full charge at the ground, steered to `x` until he lands.
func _bot_leap_to(x: float) -> void:
	var player := _player()
	_bot_move(0.0)
	await _frames(12)
	player.get_node("WindCaster").press()
	await _frames(90)
	player.get_node("WindCaster").release(Vector2.ZERO)
	await _wait_until(func(): return not player.is_on_floor(), 20)
	# Straight up first: he may be under the edge of where he goes.
	for i in 180:
		var dx := x - player.global_position.x
		_bot_move(signf(dx) if absf(dx) > 3.0 and i > 14 else 0.0)
		await physics_frame
		if player.is_on_floor():
			break
	_bot_move(0.0)
	await _frames(4)


## A jump, or quick wind at the ground, steered to `x` until he lands.
func _bot_hop(wind: bool, x: float) -> void:
	var player := _player()
	_bot_move(0.0)
	await _frames(12)
	var action := "attack_wind" if wind else "jump"
	Input.action_press(action)
	await _frames(2)
	if wind:
		Input.action_release(action)
	await _wait_until(func(): return not player.is_on_floor(), 20)
	for i in 120:
		var dx := x - player.global_position.x
		_bot_move(signf(dx) if absf(dx) > 3.0 else 0.0)
		await physics_frame
		if player.is_on_floor():
			break
	Input.action_release(action)
	_bot_move(0.0)


## The places of level 1 where going right isn't enough: up the floors of the watchtower, down its
## other side, over the open
## grave (someone waits in it) and out of the moat. True if it did something.
func _bot_level_1(pos: Vector2, wind: bool) -> bool:
	for turn: Array in [  # From x, to x, height in tiles; where he walks to, and where he hops to.
			[2016, 2080, 3, 2024, 1968], [1936, 1990, 5, 1946, 1924], [1872, 1937, 7, 1928, 1982],
			[2300, 2336, 6, 2330, 2372],
			[2740, 2767, 1, 2762, 2830], [3430, 3456, 0, 3450, 3500]]:
		if pos.x < turn[0] or pos.x > turn[1] or absf(pos.y - (32 - 16 * turn[2])) > 3.0:
			continue
		if absf(pos.x - turn[3]) > 3.0:
			_bot_move(signf(turn[3] - pos.x))
			await physics_frame
		else:
			await _bot_hop(wind, turn[4])
		return true
	return false


## Up a shaft with the stick and taps on the wind button: each one goes at the wall he
## has got to, `late` frames after. Until he stands somewhere higher.
func _bot_climb(late := 6) -> void:
	var player := _player()
	var caster: Node2D = player.get_node("WindCaster")
	var from := player.global_position.y
	var side := 1.0
	# When the other wall hangs high, a quick hop doesn't get between the two.
	if _ray(player.global_position + Vector2(0, -72), player.global_position + Vector2(-80, -72)):
		await _bot_jump(true)
	else:
		await _bot_charge()
	for i in 40:
		_bot_move(side)
		await _frames(9)
		await _wait_until(func(): return player.is_on_floor() or absf(caster._default_dir().x) > 0.1, 90)
		if player.is_on_floor():
			break
		await _frames(late)
		if player.is_on_floor():
			break
		caster.press()
		caster.release(Vector2.ZERO)
		side = -side
	_check(player.global_position.y < from - 40.0, "climbs the shaft at the tile %d" % int(player.global_position.x / 16))


## In a hole in the left wall of a shaft: rock over his head, and the other wall 3 tiles away.
func _in_niche(pos: Vector2) -> bool:
	return not _ray(pos + Vector2(-12, -8), pos + Vector2(-12, -56)).is_empty() \
		and not _ray(pos + Vector2(0, -8), pos + Vector2(64, -8)).is_empty()


## Solid from above him to `to`, at every one of those heights over it.
func _is_wall(to: Vector2, heights: Array) -> bool:
	var x := _player().global_position.x
	return heights.all(func(up: float): return not _ray(Vector2(x, to.y - up), to + Vector2(0, -up)).is_empty())


## Hit of a ray against the level (tiles and platforms), empty if none.
func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	return _player().get_world_2d().direct_space_state.intersect_ray(query)


## First surface past the gap that a jump from `pos` reaches, with some slack
## so the bot never needs a pixel-perfect jump.
func _find_landing(pos: Vector2, charged := false) -> Dictionary:
	var top := 90.0 if charged else 40.0
	var rise := 0.45 if charged else 0.306
	for dx in range(18, 130 if charged else 90, 4):
		var hit := _ray(pos + Vector2(dx, -36), pos + Vector2(dx, 60))
		if hit and hit.normal.y < -0.5 and not _over_thorns(hit.position):
			var above := Vector2(0, -6)
			if _ray(Vector2(pos.x, hit.position.y) + above, hit.position + above):
				continue  # That is inside a wall.
			var fall: float = top + hit.position.y - pos.y  # from the top of the jump
			if fall > 4.0 and dx + 4 < 130.0 * (rise + sqrt(2.0 * fall / 980.0)) * 0.95:
				hit.position.x += 5.0  # not right on the edge
				return hit
	return {}


## Thorns right under `pos`, or too close to it to land there.
func _over_thorns(pos: Vector2) -> bool:
	var thorns := _level().get_node_or_null("Thorns")
	return thorns != null and thorns.get_children().any(func(thorn: Node2D):
		var d := thorn.global_position - pos
		return absf(d.x) < thorn.scale.x * 8.0 + 8.0 and d.y > -8.0 and d.y < 76.0)


## A platform moving away from `pos` could get out of reach during the jump.
func _is_leaving(platform: Node2D, pos: Vector2) -> bool:
	var before := platform.global_position
	await physics_frame
	return (platform.global_position.x - before.x) * (before.x - pos.x) > 0.0


## A slime close ahead that a spell can reach.
func _slime_ahead(pos: Vector2) -> Node2D:
	for slime: Node2D in get_nodes_in_group("enemies"):
		var d := slime.global_position - pos
		var eye := Vector2(0, -6)
		if not slime.is_dead and d.x > -10 and d.x < 150 and absf(d.y) < 60 \
				and not _ray(pos + eye, slime.global_position + eye):
			return slime
	return null


## A tar about to leap at him or in the air: he waits for the leap, which goes to where he is, and
## then walks out of it. INF if there is none.
func _dodge_leap(pos: Vector2) -> Vector2:
	for tar: Node2D in get_nodes_in_group("enemies"):
		var d := tar.global_position - pos
		if not tar.has_method("_leap_to") or tar.is_dead or tar.is_stunned() or absf(d.x) > 130.0 or absf(d.y) > 80.0:
			continue
		if tar.phase == tar.Phase.WINDUP:
			return Vector2.ZERO
		if tar.phase == tar.Phase.ATTACK:
			for side: float in [-signf(d.x), signf(d.x)]:  # Away, or under it if there is no room.
				if _ray(pos + Vector2(0, -8), pos + Vector2(side * 40, -8)).is_empty() \
						and not _ray(pos + Vector2(side * 14, -4), pos + Vector2(side * 14, 12)).is_empty():
					return Vector2(side, 0)
	return Vector2.INF


func _slime_near(point: Vector2) -> bool:
	return get_nodes_in_group("enemies").any(func(slime: Node2D):
		return not slime.is_dead and slime.global_position.distance_to(point) < 60)


func _slime_below(pos: Vector2) -> bool:
	for slime: Node2D in get_nodes_in_group("enemies"):
		var d := slime.global_position - pos
		# (Bones would throw at him from down there for as long as he waited.)
		if not slime.is_dead and slime.debug_category != "bones" and d.x > -10 and d.x < 90 and d.y >= 12 and d.y < 70:
			return true
	return false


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


## Mouse events take window coordinates, like touches.
func _mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _to_window(pos)
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _mouse_button(pos: Vector2, button: MouseButton, pressed: bool, device := 0) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = _to_window(pos)
	ev.global_position = ev.position
	ev.pressed = pressed
	ev.button_mask = (1 << (button - 1)) if pressed else 0
	ev.device = device
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## The direction in a "cast dir (x, y) ..." event.
func _cast_dir(message: String) -> Vector2:
	var inside := message.get_slice("(", 1).get_slice(")", 0)
	return Vector2(inside.get_slice(",", 0).to_float(), inside.get_slice(",", 1).to_float())


## Stands for what an enemy shoots, for the wind to send back.
class FakeShot extends Node2D:
	var ways: Array[Vector2] = []

	func deflect(way: Vector2) -> void:
		ways.append(way)
