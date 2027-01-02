class_name Hunter
extends GooEnemy
## Base of the enemies that attack the knight. It roams until it sees him, warns that it is about to
## attack (WINDUP: the time he has to react), attacks and then rests (RECOVER: his chance).
## It sees him from ATTACK_RANGE away, and its attack reaches him from there; off the screen it never
## attacks (_can_attack()).
## The wind, or any push, breaks the attack at any moment. The fire only delays one that is coming
## closer, and does nothing to an attack (unless FireSpell.breaks_attacks). Touching it also hurts, as with every enemy.
## A new one extends this script, overrides `_roam()`, `_begin_attack()` and `_attack()`, and has a
## `sheet` made by tools/spell_fx/foe_bodies.mjs, with a row per animation (ROWS).

enum Phase { ROAM, WINDUP, ATTACK, RECOVER }

## The cell of the sheet and its rows; tools/spell_fx/render.mjs has the same.
const CELL := Vector2(40.0, 34.0)
const COLUMNS := 8
const ROWS: Array[StringName] = [&"default", &"windup", &"attack", &"hit"]
const EYES := Vector2(0.0, -9.0)  # where it looks from
const PLAYER_MIDDLE := Vector2(0.0, -6.0)
const PLAYER_HEAD := Vector2(0.0, -16.0)
## No attack starts from farther than this, or goes farther, px: what the fire used to reach.
const ATTACK_RANGE := 206.0
const TOUCH := 14.0  # their bodies touch when they are this near
const WALL_DISTANCE := 11.0
const LEDGE_DISTANCE := 9.0
const TURN_PAUSE := 0.4  # not back and forth when he is right above it

@export var sheet: Texture2D
## Roaming, and after the knight.
@export var speed := 30.0
@export var chase_speed := 50.0
## How far it still sees him, px sideways and up or down, when the camera doesn't show it: it goes after him,
## but doesn't attack. On the screen it sees him from ATTACK_RANGE. Walls hide him.
@export var sight := Vector2(130.0, 60.0)
## Its attack goes to him without it.
@export var attacks_from_afar := false
@export var windup_time := 0.5
@export var attack_time := 0.5
@export var recover_time := 0.9
## False if gravity doesn't pull it.
@export var walks := true

var direction := 1
var phase := Phase.ROAM
## Since the phase started.
var phase_time := 0.0
var _turn_left := 0.0
var _goes_on := false  # after the hit it goes on with what it was doing

@onready var attack_sound: AudioStreamPlayer2D = $AttackSound

static var _frames_of := {}  # sheet -> SpriteFrames, shared


func _ready() -> void:
	super()
	animated_sprite.sprite_frames = _frames()
	animated_sprite.play(&"default")
	animated_sprite.frame = randi() % COLUMNS  # a group doesn't walk in step


func _frames() -> SpriteFrames:
	if not sheet in _frames_of:
		var frames := SpriteFrames.new()
		for row in ROWS.size():
			var anim := ROWS[row]
			if not frames.has_animation(anim):
				frames.add_animation(anim)
			for column in COLUMNS:
				var cell := AtlasTexture.new()
				cell.atlas = sheet
				cell.region = Rect2(Vector2(column, row) * CELL, CELL)
				frames.add_frame(anim, cell)
			frames.set_animation_loop(anim, anim != &"attack" and anim != &"windup")
			frames.set_animation_speed(anim, 12.0)
		_frames_of[sheet] = frames
	return _frames_of[sheet]


func _move(delta: float) -> void:
	phase_time += delta
	_turn_left -= delta
	match phase:
		Phase.ROAM:
			_roam(delta)
		Phase.WINDUP:
			_windup(delta)
			if phase_time >= windup_time:
				# He turned away and the camera left it behind: no blow from out of sight.
				set_phase(Phase.ATTACK if _is_on_camera() else Phase.ROAM)
		Phase.ATTACK:
			_attack(delta)
			if _is_attack_over():
				set_phase(Phase.RECOVER)
		Phase.RECOVER:
			_recover(delta)
			if phase_time >= recover_time:
				set_phase(Phase.ROAM)
	animated_sprite.flip_h = direction < 0


func set_phase(new_phase: Phase) -> void:
	Debug.event(debug_category, "%s %s -> %s at x=%.0f" % [
		name, Phase.keys()[phase], Phase.keys()[new_phase], position.x])
	if phase == Phase.ATTACK:
		_end_attack()
	phase = new_phase
	phase_time = 0.0
	match phase:
		Phase.WINDUP:
			_play(&"windup", windup_time)
		Phase.ATTACK:
			_play(&"attack", attack_time)
			attack_sound.play()
			_begin_attack()
		_:
			animated_sprite.play(&"default")


## A whole row in `time` seconds.
func _play(anim: StringName, time: float) -> void:
	animated_sprite.play(anim, COLUMNS / time / animated_sprite.sprite_frames.get_animation_speed(anim))


## While it warns, the time left and then what the attack takes to get to him.
func strike_in() -> float:
	var player := _knight()
	if player == null or _stunned:
		return INF
	match phase:
		Phase.WINDUP:
			return windup_time - phase_time + _blow_in(player)
		Phase.ATTACK:
			return _blow_in(player)
	return INF


func strikes(path: PackedVector2Array, within: float) -> bool:
	var player := _knight()
	if player == null or not is_attacking() or not _is_on_camera():
		return false
	var blow_at := func(time: float) -> Rect2:
		if phase == Phase.ATTACK:
			return _blow_at(player, time, phase_time + time)
		time -= windup_time - phase_time
		return _blow_at(player, time, time) if time >= 0.0 else Rect2()
	return Parry.lands_on(path, within, blow_at, _hits_solid)


## The area of one of its HitBoxes when its feet are at `at`.
func _hurt_area(box: HitBox, at: Vector2) -> Rect2:
	var collision: CollisionShape2D = box.get_node("CollisionShape2D")
	var area := collision.shape.get_rect()
	area.position += at + box.position + collision.position
	return area


## Seconds to cover the distance between their bodies at this speed.
func _time_to(player: Player, pace: float) -> float:
	return maxf(_to(player).length() - TOUCH, 0.0) / pace


func _on_hit() -> void:
	super()
	_break_attack()


func take_light_hit(dmg: int, source: Node, side: float, strength := 1.0, breaks := false) -> void:
	var was := phase
	var time := phase_time
	super(dmg, source, side, strength, breaks)
	if not is_dead and was in [Phase.ROAM, Phase.RECOVER]:
		phase = was
		phase_time = time
		_goes_on = true


func is_attacking() -> bool:
	return phase in [Phase.WINDUP, Phase.ATTACK] and not _stunned


## Also of the wind, which doesn't hurt.
func _knock_back(source: Node, push: Vector2, strength := 1.0) -> void:
	super(source, push, strength)
	_break_attack()
	if walks:
		_has_ground = true  # hit in the middle of a leap, it still falls


func _break_attack() -> void:
	if phase == Phase.ATTACK:
		_end_attack()
	phase = Phase.RECOVER
	phase_time = 0.0
	_goes_on = false


func _on_hit_recovered() -> void:
	super()
	if _goes_on:
		_goes_on = false
	else:
		set_phase(Phase.RECOVER)


func die() -> void:
	if phase == Phase.ATTACK:
		_end_attack()
	super()


# --- what it knows -----------------------------------------------------------

func _knight() -> Player:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.player_state in [Player.PlayerState.DEATH, Player.PlayerState.WIN]:
		return null
	return player


## From its feet to his.
func _to(player: Player) -> Vector2:
	return player.global_position - global_position


func _sees(player: Player) -> bool:
	if player == null:
		return false
	var offset := _to(player)
	if not _can_attack(player) and (absf(offset.x) > sight.x or absf(offset.y) > sight.y):
		return false
	# His body or, over the edge of a platform, only his head.
	var eyes := global_position + EYES
	return not _hides(eyes, player.global_position + PLAYER_MIDDLE) \
		or not _hides(eyes, player.global_position + PLAYER_HEAD)


## Whether the player sees it: the same rule as the fire's auto-aim, so what he can aim at can attack him.
func _is_on_camera() -> bool:
	return get_viewport_rect().has_point(get_canvas_transform() * (global_position + Spell.ENEMY_MIDDLE))


## On the screen, and near enough. Past `end_x` it can't get to him.
func _can_attack(player: Player) -> bool:
	return _is_on_camera() and _to(player).length() <= ATTACK_RANGE and (attacks_from_afar or player.global_position.x <= end_x + TOUCH)


## Whether something on this line hides him.
func _hides(from: Vector2, to: Vector2) -> bool:
	return _hits_world(from, to)


func _face(x: float) -> void:
	var side := -1 if x < 0.0 else 1
	if side != direction and _turn_left <= 0.0:
		direction = side
		_turn_left = TURN_PAUSE


## Like _hits_world(), but one-way platforms don't count.
func _hits_solid(from: Vector2, to: Vector2) -> bool:
	var way := from.direction_to(to)
	for i in 6:
		var hit := Spell.ray(get_world_2d(), from, to)
		if hit.is_empty():
			return false
		if not _is_one_way(hit):
			return true
		from = hit.position + way  # inside it, where the ray ignores it
		if way.dot(to - from) <= 0.0:
			return false
	return true


func _is_one_way(hit: Dictionary) -> bool:
	if hit.collider is TileMapLayer:
		var tiles: TileMapLayer = hit.collider
		var cell := tiles.local_to_map(tiles.to_local(hit.position - hit.normal))
		var tile := tiles.get_cell_tile_data(cell)
		return tile != null and tile.get_collision_polygons_count(0) > 0 and tile.is_collision_polygon_one_way(0, 0)
	var body: CollisionObject2D = hit.collider
	return body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(hit.shape))


# --- walking -----------------------------------------------------------------

## Whether the way ahead has ground and no wall.
func _is_clear(side: int, at := global_position) -> bool:
	if side > 0 and at.x >= end_x:
		return false
	return not _hits_world(at + Vector2(0.0, -6.0), at + Vector2(side * WALL_DISTANCE, -6.0)) \
		and _hits_world(at + Vector2(side * LEDGE_DISTANCE, -4.0), at + Vector2(side * LEDGE_DISTANCE, 4.0))


## False if a wall or a ledge stopped it.
func _walk(side: int, pace: float, delta: float) -> bool:
	if not _is_clear(side):
		return false
	position.x += side * pace * delta
	return true


## Back and forth, as the slime.
func _patrol(delta: float) -> void:
	if not _walk(direction, speed, delta) and _is_clear(-direction):
		direction = -direction


# --- for subclasses ----------------------------------------------------------

## Looking for him: call set_phase(Phase.WINDUP) to attack, only if _can_attack().
func _roam(delta: float) -> void:
	_patrol(delta)


func _windup(_delta: float) -> void:
	pass


## The attack starts, and what it does until `attack_time`.
func _begin_attack() -> void:
	pass


func _attack(_delta: float) -> void:
	pass


func _is_attack_over() -> bool:
	return phase_time >= attack_time and not _knocked


## From the start of the attack or, when it has started, from now: seconds until it can hurt him
## (INF = not anymore).
func _blow_in(_player: Player) -> float:
	return 0.0


## Where its attack hurts `ahead` seconds after it starts or, when it has started, from now; that is `since`
## seconds after the start. Empty = nowhere.
func _blow_at(_player: Player, _ahead: float, _since: float) -> Rect2:
	return Rect2()


## It is over, or was broken by a hit.
func _end_attack() -> void:
	pass


func _recover(_delta: float) -> void:
	pass
