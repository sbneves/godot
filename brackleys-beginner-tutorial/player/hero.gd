class_name Hero
extends Node2D
## Draws the hooded hero over the player's AnimatedSprite2D, which stays invisible:
## player.gd still plays its animations and turns, blinks, squashes and moves it, and
## the hero, its child, follows. Only a visual: nothing here changes the game, except
## that he keeps facing the way he goes when he casts behind him.
##
## He is drawn in parts, because the hands are animated on their own: each one has its
## element (fire in the far hand, wind in the near one), both take the element of the
## spell being charged or cast, and they go out while he is hurt. A quick cast
## is different: only the hand of its element throws it, and neither changes, except on
## a wall, where the far one throws both. The poses are chosen by
## what the legs do (stand, run, in the air) and what the arms do (nothing, charge, cast in
## one of five directions). Going one way and casting the other, his legs go on and he
## twists from the waist up (the poses that end in back). All the images and HeroFrames come from tools/hero/bake.py.

const BODY := preload("res://assets/sprites/hero_body.png")
const HANDS := preload("res://assets/sprites/hero_hands.png")
const CHARGE := preload("res://assets/sprites/hero_charge.png")
const SWAP := preload("res://assets/sprites/hero_swap.png")
const CAST := preload("res://assets/sprites/hero_cast.png")
const FADE := preload("res://assets/sprites/hero_fade.png")
const GRIP := preload("res://assets/sprites/hero_grip.png")
const LIGHT_SHADER := preload("res://player/hero.gdshader")
const TEXTURES: Array[Texture2D] = [BODY, HANDS, CHARGE, SWAP, CAST, FADE, GRIP]

## The order of the elements in the sheets: see SpellCaster.element.
const ELEMENTS: Array[String] = ["fire", "wind"]
const NONE := -1
enum { NEAR, FAR }
## The light of each element on his body, in a level with a LevelLight.
const GLOWS: Array[Vector3] = [Vector3(0.55, 0.3, 0.09), Vector3(0.18, 0.26, 0.24)]
## The element of each hand when no spell is in use.
const HAND_ELEMENTS: Array[int] = [1, 0]
## The same with the hands swapped, a test (Settings.hands_swapped()).
const SWAPPED_ELEMENTS: Array[int] = [0, 1]

## His feet in the poses.
const FEET := Vector2(20.0, 36.0)
const FRAME := 0.05  # seconds per frame of the body
const IDLE_FRAME := 0.1
const EFFECT_FPS := 15.0
const FLASH_FPS := 30.0
const HAND_FRAMES := 24
## Rows of hero_hands.png per element: still, running, sprint.
const HAND_KINDS := 3
## The two hands don't move together.
const NEAR_HAND_OFFSET := 11
## Ground covered by each frame of the run.
const STRIDE := 6.5
## Slower than this he isn't going anywhere.
const MOVING := 20.0
## Both hands keep the element this long after a cast.
const CAST_KEEP := 0.25
## Frames of a cast; a charged one holds the third for longer.
const CAST_FRAMES: Array[int] = [0, 1, 2, 3, 4, 5, 6]
const CHARGED_CAST_FRAMES: Array[int] = [0, 1, 2, 2, 2, 3, 4, 5, 6]
## Casting down and flying up from it, the blow lasts this long.
const LIFT_OFF := 0.2
## Up and down (y of the direction): over 0.92 is straight, under 0.38 is ahead.
const STRAIGHT := 0.92
const AHEAD := 0.38
## Speed up (px/s) where the rise ends and where the fall begins.
const TOP_START := 70.0
const TOP_END := -90.0
## Landing: his knees bend for this many frames. Falling slower than SOFT_LANDING (px/s),
## as off a one-tile step, he only shows the last ones, which bend little.
const LAND_FRAMES := 7
## On a wall, hanging from his near hand with his back to it: frames until he has grabbed it. Then his cloak waves.
const SLIDE_START := 2
## The wind that holds him there: rows of hero_grip.png, from sliding to braking, and the
## seconds from one to the other.
const GRIP_ROWS := 3
const GRIP_TIME := 0.15
const SOFT_LANDING := 200.0
const SOFT_LANDING_START := 4
## Dying on his knees: seconds on the ground until his hands go out, and when they fail before.
const HANDS_OUT := 0.5
const SPUTTER: Array[Vector2] = [Vector2(0.32, 0.37), Vector2(0.42, 0.47)]
const HIT_FLASH := 50  # real milliseconds, as the hit stop slows the game

var _time := 0.0
var _side := 1.0
var _run_distance := 0.0
var _air_time := 0.0
var _fall_time := 0.0
var _ground_time := 1.0
var _slide_time := 0.0
## 0 = only sliding down the wall, 1 = braking.
var _grip := 0.0
## Speed of the fall he is in, and time on the ground since he died.
var _fall_speed := 0.0
var _down_time := 0.0
## Left the ground upwards, and by casting down.
var _took_off := false
var _by_cast := false
var _state := Player.PlayerState.NORMAL
var _state_time := 0.0
var _hit_at := -1000
var _recovering := false

var _charge_time := 0.0
## The cast being shown: which poses, when it began, the element, the direction.
var _cast_name := ""
var _cast_time := 1000.0
var _cast_element := NONE
var _cast_direction := Vector2.RIGHT
var _cast_charged := false
## The hand of the element, which casts alone. NONE = both. On a wall it is always the free one.
var _cast_hand := NONE
## Cast behind him while he goes the other way: he twists, and his legs don't turn.
var _cast_behind := false

var _hands: Array[int] = HAND_ELEMENTS.duplicate()
## Per hand: how long ago it changed to an element or went out, and which one.
var _swap_time: Array[float] = [1000.0, 1000.0]
var _fade_time: Array[float] = [1000.0, 1000.0]
var _faded: Array[int] = [0, 0]

var _pose := "idle"
var _frame := 0
var _casters: Array[Node] = []

@onready var sprite: AnimatedSprite2D = get_parent()
@onready var player: Player = sprite.get_parent()


func _ready() -> void:
	for node in player.get_children():
		if node.has_signal("casted"):
			_casters.append(node)
			node.casted.connect(_on_casted.bind(node))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_cast_time += delta
	for hand in 2:
		_swap_time[hand] += delta
		_fade_time[hand] += delta
	_follow_state(delta)
	_follow_ground(delta)
	var charging := _charging_caster()
	_charge_time = _charge_time + delta if charging else 0.0
	if _casting() and player.steering() and not player.slide_side():
		_cast_behind = player.steering() * _cast_direction.x < 0.0  # he may turn meanwhile
	_side = _facing(charging)
	_run_distance += player.velocity.x * _side * delta
	_choose_pose(charging)
	_light_hands(charging)
	queue_redraw()


## The light of the level; null = his own colors.
func set_light(light: LevelLight) -> void:
	material = null
	if light:
		material = ShaderMaterial.new()
		material.shader = LIGHT_SHADER
		material.set_shader_parameter("body_size", BODY.get_size())
		material.set_shader_parameter("hand_reach", light.hand_reach)
		light.apply(material)


func pose() -> String:
	return _pose


func hands() -> Array[int]:
	return _hands


## How many hands hold each element and shine: fire, wind.
func shine() -> Vector2:
	var count := Vector2.ZERO
	if not _sputtering():
		for element in _hands:
			if element != NONE:
				count[element] += 1.0
	return count


## Where the hand that casts alone is, right after the cast; with both hands, `otherwise`.
func cast_hand(otherwise: Vector2) -> Vector2:
	if _cast_hand == NONE:
		return otherwise
	var data: Array = HeroFrames.POSES[_cast_pose(_legs())][0]
	var at := 12 if _cast_hand == NEAR and not player.slide_side() else 14
	return to_global((Vector2(data[at], data[at + 1]) - FEET) * Vector2(_facing(null), 1.0))


## Charge of the ball in his hands, 0 to 1.
func charge() -> float:
	var caster := _charging_caster()
	return caster.charge() if caster else 0.0


## 1 = right, -1 = left.
func side() -> float:
	return _side


func _on_casted(direction: Vector2, charge: float, caster: Node) -> void:
	var going := _going()
	_cast_element = _element_of(caster)
	_cast_direction = direction
	_cast_charged = charge > 0.0
	_cast_time = 0.0
	if absf(direction.y) > STRAIGHT:
		_cast_name = "down" if direction.y > 0.0 else "up"
	elif absf(direction.y) < AHEAD:
		_cast_name = "front"
	else:
		_cast_name = "down_front" if direction.y > 0.0 else "up_front"
	# He doesn't turn to cast behind him as he goes, nor to the wall he slides down.
	_cast_behind = going * direction.x < 0.0
	if _cast_behind:
		sprite.flip_h = going < 0.0
	_cast_hand = NONE if _cast_charged else _hand_elements().find(_cast_element)


## The way he goes: where he is steered or, let go, where he looks if he still moves
## there. Thrown back by his own wind, he isn't going that way. 0 = nowhere.
func _going() -> float:
	if player.slide_side():
		return -player.slide_side()
	if player.steering():
		return player.steering()
	return _side if player.velocity.x * _side > MOVING else 0.0


func _follow_state(delta: float) -> void:
	_state_time += delta
	if _state == Player.PlayerState.DEATH and player.is_on_floor() and _state_time > 0.1:
		_down_time += delta
	if player.player_state == _state:
		return
	_recovering = _state == Player.PlayerState.DAMAGE
	_state = player.player_state
	_state_time = 0.0
	if _state == Player.PlayerState.DAMAGE or _state == Player.PlayerState.DEATH:
		_hit_at = Time.get_ticks_msec()
		_cast_time = 1000.0


func _follow_ground(delta: float) -> void:
	_slide_time = _slide_time + delta if player.slide_side() else 0.0
	_grip = move_toward(_grip, float(player.holds_wall()), delta / GRIP_TIME) if player.slide_side() else 0.0
	if player.is_on_floor():
		if _air_time > 0.1:
			_ground_time = SOFT_LANDING_START * FRAME if _fall_speed < SOFT_LANDING else 0.0
			_run_distance = 0.0  # he lands on a foot, not in the middle of a step
		_ground_time += delta
		_air_time = 0.0
		_fall_time = 0.0
		_by_cast = false
		return
	if _air_time == 0.0:
		_took_off = player.velocity.y < TOP_END
	_air_time += delta
	_fall_speed = player.velocity.y
	if -player.velocity.y < TOP_END:
		_fall_time += delta
	else:
		_fall_time = 0.0
	if _cast_time < LIFT_OFF and _cast_name.begins_with("down") and player.velocity.y < 0.0:
		_took_off = true
		_by_cast = true


## The spell whose ball is in his hands: with two, the last one that was pressed.
func _charging_caster() -> Node:
	var last: Node = null
	for caster in _casters:
		if caster.charge() > 0.0 and (last == null or caster.hold_time() < last.hold_time()):
			last = caster
	return last


func _element_of(caster: Node) -> int:
	return caster.element


func _hand_elements() -> Array[int]:
	return SWAPPED_ELEMENTS if Settings.hands_swapped() else HAND_ELEMENTS


func _facing(charging: Node) -> float:
	if player.slide_side():
		return -player.slide_side()  # his back to the wall
	if _casting() and not _cast_behind and absf(_cast_direction.x) > 0.1:
		return signf(_cast_direction.x)
	# Charging or aiming, he keeps looking where he goes.
	if (charging or _casters.any(func(caster): return caster.is_aiming())) and absf(player.velocity.x) > MOVING:
		return signf(player.velocity.x)
	return -1.0 if sprite.flip_h else 1.0


func _casting() -> bool:
	if _by_cast and _cast_time >= LIFT_OFF:
		return false
	return _cast_time < _cast_frames().size() * FRAME


func _cast_frames() -> Array[int]:
	return CHARGED_CAST_FRAMES if _cast_charged else CAST_FRAMES


func _choose_pose(charging: Node) -> void:
	match _state:
		Player.PlayerState.DEATH:
			_choose_death()
		Player.PlayerState.DAMAGE:
			if player.is_on_floor() and _state_time > 0.1:
				_show("hurt", 2)
			else:
				_show("hurt", 0 if _state_time < 0.15 else 1)
		_:
			var legs := _legs()
			if _casting():
				_show(_cast_pose(legs), _cast_frames()[int(_cast_time / FRAME)])
			elif charging:
				_choose_charge(charging, legs)
			elif not player.is_on_floor():
				_choose_flight()
			elif _recovering and _state_time < 4 * FRAME:
				_show("recover_" + legs, int(_state_time / FRAME))
			elif legs != "stand":
				if _ground_time < LAND_FRAMES * FRAME:
					_show("land_run", _stride() * LAND_FRAMES + int(_ground_time / FRAME))
				else:
					_show("run", _stride())
			elif _ground_time < LAND_FRAMES * FRAME:
				_show("land", int(_ground_time / FRAME))
			else:
				_show("idle", int(_time / IDLE_FRAME))


func _cast_pose(legs: String) -> String:
	var blow := _cast_name.replace("front", "back") if _cast_behind else _cast_name
	if _cast_hand == NONE or legs == "slide":
		return "%s_%s" % [blow, legs]
	# The poses have the name of the usual element of their hand.
	return "%s_%s_%s" % [ELEMENTS[HAND_ELEMENTS[_cast_hand]], blow, legs]


func _show(pose_name: String, frame: int) -> void:
	_pose = pose_name
	_frame = frame % (HeroFrames.POSES[pose_name] as Array).size()


func _stride() -> int:
	return posmod(floori(_run_distance / STRIDE), 8)


func _legs() -> String:
	if player.is_on_floor():
		return "stand" if absf(player.velocity.x) < 1.0 else "run%d" % _stride()
	if _on_wall():
		return "slide"
	if _took_off and _air_time < 2 * FRAME:
		return "push"
	var up := -player.velocity.y
	return "tuck" if up > TOP_START else "apex" if up > TOP_END else "fall"


## Sliding down it, and not thrown off it by his own wind since the last physics frame.
func _on_wall() -> bool:
	return player.slide_side() != 0.0 and player.velocity.x * player.slide_side() > -MOVING


func _choose_flight() -> void:
	var up := -player.velocity.y
	if _slide_time > 0.0:
		var frame := int(_slide_time / FRAME)
		_show("slide", frame if frame < SLIDE_START else SLIDE_START + (frame - SLIDE_START) / 2 % 8)
	elif _took_off and _air_time < 2 * FRAME:
		_show("air_push", 0)
	elif not _took_off and _air_time < 3 * FRAME:
		_show("ledge", _stride() * 3 + int(_air_time / FRAME))
	elif up > TOP_START:
		_show("cast_rise" if _by_cast else "air_rise", mini(int(_air_time / FRAME) - 2, 2) if not _by_cast else 0)
	elif up > TOP_END:
		_show("cast_top" if _by_cast else "air_top", clampi(int((TOP_START - up) / (TOP_START - TOP_END) * 5.0), 0, 4))
	else:
		var frame := int(_fall_time / FRAME)
		_show("air_fall", frame if frame < 3 else 3 + (frame - 3) % 8)


func _choose_charge(caster: Node, legs: String) -> void:
	if legs == "stand" and caster.cast_direction().y > AHEAD:
		legs = "low"
	elif legs == "push":
		legs = "tuck"
	var frame := int(_charge_time / FRAME)
	if frame >= 3:
		var shake := frame % 2 if caster.charge() >= 1.0 else 0
		# Running, the legs already move him; still, his cloak does.
		frame = 3 + shake + (0 if legs.begins_with("run") else int(_charge_time / (2 * FRAME)) % 8 * 2)
	_show("charge_" + legs, frame)


func _choose_death() -> void:
	var frame := int(_down_time / FRAME)
	var dying: int = HeroFrames.POSES["dying"].size()
	if frame >= dying:
		_show("dead", mini(frame - dying, 2))
	elif _down_time > 0.0:
		_show("dying", frame)
	elif _state_time < 0.23:
		_show("death", 0 if _state_time < 0.13 else 1)
	else:
		_show("death", 2 + int(_state_time / (2 * FRAME)) % 4)


func _light_hands(charging: Node) -> void:
	for hand in 2:
		var element := _hand_elements()[hand]
		if _state == Player.PlayerState.DAMAGE or _state == Player.PlayerState.DEATH and _down_time > HANDS_OUT:
			element = NONE
		elif hand == NEAR and player.slide_side():
			element = ELEMENTS.find("wind")  # it holds him to the wall, whatever the other one does
		elif player.is_flying():
			element = ELEMENTS.find("fire")
		elif _cast_time < CAST_KEEP and (_cast_hand == NONE or _on_wall()):
			element = _cast_element
		elif charging:
			element = _element_of(charging)
		if element == _hands[hand]:
			continue
		if element == NONE:
			_faded[hand] = _hands[hand]
			_fade_time[hand] = 0.0
		else:
			_swap_time[hand] = 0.0
		_hands[hand] = element


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_side, 1.0))
	var flashing := Time.get_ticks_msec() - _hit_at < HIT_FLASH
	if material:
		material.set_shader_parameter("has_light", not flashing)
	if flashing:
		_draw_part(HeroFrames.POSES["hit"][0], 6)
		return
	var data: Array = HeroFrames.POSES[_pose][_frame]
	var near := Vector2(data[12], data[13]) - FEET
	var far := Vector2(data[14], data[15]) - FEET
	var far_in_front: bool = data[18] == 1
	if material:
		_light_body(near, far, data[16] != NONE)
		Lamp.light(self, material, _side)
	_draw_part(data, 0)
	if not far_in_front:
		_draw_hand(FAR, far, data[17])
	_draw_part(data, 6)
	if far_in_front:
		_draw_hand(FAR, far, data[17])
	if _pose.ends_with("slide"):
		_draw_grip(near)
	_draw_hand(NEAR, near, data[16])
	var middle := ((near + far) / 2.0).round()
	if _pose.ends_with("_slide"):
		middle = far  # the near hand holds on to the wall
	if _pose.begins_with("charge"):
		_draw_ball(near if _pose != "charge_slide" and not far_in_front else middle)
	for hand in 2:
		var at := near if hand == NEAR else far
		if data[16] == NONE:
			break  # the hands are part of the pose
		_draw_effect(SWAP, _swap_time[hand] * FLASH_FPS, _hands[hand], Vector2(24, 24), at - Vector2(12, 12))
		_draw_effect(FADE, _fade_time[hand] * EFFECT_FPS, _faded[hand], Vector2(32, 32), at - Vector2(16, 22))
	if _cast_hand != NONE and not _pose.ends_with("_slide"):
		middle = near if _cast_hand == NEAR else far
	if _cast_time * FLASH_FPS < CAST.get_width() / 48.0:
		draw_set_transform(Vector2(middle.x * _side, middle.y), _cast_direction.angle())
		_draw_effect(CAST, _cast_time * FLASH_FPS, _cast_element * 2 + int(_cast_charged), Vector2(48, 48), Vector2(-16, -24))


## His hands light him too.
func _light_body(near: Vector2, far: Vector2, has_hands: bool) -> void:
	var glows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for hand in 2:
		if has_hands and _hands[hand] != NONE and not _sputtering():
			glows[hand] = GLOWS[_hands[hand]]
	material.set_shader_parameter("near_hand", near)
	material.set_shader_parameter("far_hand", far)
	material.set_shader_parameter("near_glow", glows[NEAR])
	material.set_shader_parameter("far_glow", glows[FAR])


## `at`: where its six numbers start (see HeroFrames).
func _draw_part(data: Array, at: int) -> void:
	var size := Vector2(data[at + 2], data[at + 3])
	if size.x > 0.0:
		draw_texture_rect_region(BODY, Rect2(Vector2(data[at + 4], data[at + 5]) - FEET, size),
			Rect2(Vector2(data[at], data[at + 1]), size))


func _draw_hand(hand: int, at: Vector2, kind: int) -> void:
	if kind == NONE:
		return
	var cell := Vector2(kind, ELEMENTS.size() * HAND_KINDS)  # bare
	if _hands[hand] != NONE and not _sputtering():
		var frame := int(_time * EFFECT_FPS) + (NEAR_HAND_OFFSET if hand == NEAR else 0)
		cell = Vector2(frame % HAND_FRAMES, _hands[hand] * HAND_KINDS + kind)
	draw_texture_rect_region(HANDS, Rect2(at - Vector2(16, 18), Vector2(32, 32)), Rect2(cell * 32.0, Vector2(32, 32)))


## Dying, his hands fail like a flame at its end.
func _sputtering() -> bool:
	return SPUTTER.any(func(gap: Vector2): return _down_time > gap.x and _down_time < gap.y)


## The ball of energy that grows between his hands, over them.
func _draw_ball(at: Vector2) -> void:
	var caster := _charging_caster()
	if caster == null:
		return
	var amount: float = caster.charge()
	var row := 5 if amount >= 1.0 else mini(int(amount * 5.0), 4)
	var cell := Vector2(int(_time * EFFECT_FPS) % 12, _element_of(caster) * 6 + row)
	draw_texture_rect_region(CHARGE, Rect2(at - Vector2(20, 20), Vector2(40, 40)), Rect2(cell * 40.0, Vector2(40, 40)))


## The wind between his hand and the wall he slides down.
func _draw_grip(at: Vector2) -> void:
	var cell := Vector2(int(_time * EFFECT_FPS) % 12, roundi(_grip * (GRIP_ROWS - 1)))
	draw_texture_rect_region(GRIP, Rect2(at - Vector2(12, 26), Vector2(40, 40)), Rect2(cell * 40.0, Vector2(40, 40)))


## How hard the wind holds him to a wall: 0 = he slides, 1 = he brakes.
func grip() -> float:
	return _grip


## A frame of an effect that plays once, if it isn't over.
func _draw_effect(sheet: Texture2D, frame: float, row: int, cell: Vector2, at: Vector2) -> void:
	if frame < sheet.get_width() / cell.x and row >= 0:
		draw_texture_rect_region(sheet, Rect2(at, cell), Rect2(Vector2(int(frame), row) * cell, cell))
