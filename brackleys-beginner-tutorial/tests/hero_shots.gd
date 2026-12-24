extends SceneTree
## Draws the hero in the real game and saves pictures of him, to look at (needs a display):
##   xvfb-run godot --path brackleys-beginner-tutorial --rendering-driver opengl3 --fixed-fps 60 \
##     -s res://tests/hero_shots.gd -- <folder>
## Each picture is a strip of moments of one action.

var player: CharacterBody2D
var out := "/tmp"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	root.get_node("Settings").persist = false
	root.get_node("GameState").start_level("res://levels/sandbox_movement.tscn")
	await _frames(90)
	player = get_first_node_in_group("player")
	var fire := player.get_node("FireCaster")
	var wind := player.get_node("WindCaster")
	await _strip("idle", [0, 12, 12, 12, 12, 12], func(): pass)
	Input.action_press("jump")
	await _landing()
	Input.action_release("jump")
	await _strip("land", [1, 3, 3, 3, 3, 3, 3, 6], func(): pass)
	await _frames(30)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _landing()
	await _strip("land_run", [1, 3, 3, 3, 3, 3, 3, 3], func(): Input.action_release("jump"))
	Input.action_release("move_right")
	await _frames(30)
	await _strip("run", [6, 3, 3, 3, 3, 3, 3, 3], func(): Input.action_press("move_right"))
	await _strip("run_fire_front", [1, 3, 3, 3, 3, 3, 3, 6], func(): fire.cast(Vector2.RIGHT, 0.0))
	await _strip("run_wind_back", [1, 5, 5, 5, 6, 8, 8, 8], func(): wind.cast(Vector2(-1, 1).normalized(), 1.0))
	await _frames(30)
	await _strip("run_fire_back", [1, 3, 3, 3, 3, 3, 3, 6], func(): fire.cast(Vector2.LEFT, 0.0))
	Input.action_release("move_right")
	await _frames(40)
	await _strip("jump", [2, 5, 6, 6, 8, 8, 5, 3], func(): Input.action_press("jump"))
	Input.action_release("jump")
	await _frames(30)
	await _strip("charge_wind", [14, 4, 4, 6, 20, 30, 20, 3], func(): wind.press())
	await _strip("cast_wind_down", [1, 4, 5, 8, 10, 10, 10, 6], func(): wind.release(Vector2.ZERO))
	await _frames(40)
	await _strip("charge_fire", [14, 4, 4, 6, 20, 20, 10, 3], func(): fire.press())
	await _strip("cast_fire_up", [1, 3, 3, 3, 3, 3, 3, 6], func(): fire.release(Vector2.UP))
	await _frames(30)
	await _strip("cast_fire_up_left", [1, 3, 3, 3, 3, 3, 3, 6], func(): fire.cast(Vector2(-1, -1).normalized()))
	await _frames(30)
	await _strip("hurt", [1, 4, 8, 8, 8, 8, 5, 5], func(): player.take_damage(1))
	await _frames(130)
	await _strip("death", [1, 28, 8, 12, 14, 14, 4, 12], func(): player.take_damage(99))
	quit()


func _landing() -> void:
	while player.is_on_floor():
		await process_frame
	while not player.is_on_floor():
		await process_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _strip(title: String, waits: Array, action: Callable) -> void:
	action.call()
	var shot := Image.create(waits.size() * 280, 320, false, Image.FORMAT_RGBA8)
	for i in waits.size():
		await _frames(waits[i])
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		screen.convert(Image.FORMAT_RGBA8)
		var at := Vector2i(player.get_global_transform_with_canvas().origin * root.get_final_transform().get_scale())
		shot.blit_rect(screen, Rect2i(at - Vector2i(140, 230), Vector2i(280, 320)), Vector2i(i * 280, 0))
	shot.save_png("%s/%s.png" % [out, title])
	print("saved ", title)
