class_name HealthBar
extends Node2D
## Small pixel-art health bar that floats above its parent. Every Enemy creates
## one by itself (see enemy.gd). It stays hidden until the first damage. When the
## health runs out it flashes and breaks into pieces, which stay behind.

const SIZE := Vector2(16.0, 2.0)  # the inside, without the border
const BORDER_COLOR := Color("1f1a24")
const EMPTY_COLOR := Color("54414e")
const FILL_COLOR := Color("e0403f")
## What was just lost stays in this color for a moment, then drains away.
const LOST_COLOR := Color("ffe9c4")
const LOST_DELAY := 0.25
const DRAIN_TIME := 0.25
## Breaking: a white flash, then the pieces fly apart, fall and fade.
const CRACK_TIME := 0.05
const SHARDS := 6
const SHARD_LIFE := 0.8
const SHARD_FADE := 0.3  # at the end
const SHARD_GRAVITY := 480.0

## 0..1: current health, and the part still draining behind it.
var ratio := 1.0
var _shown_ratio := 1.0
var _tween: Tween
## The pieces of a broken bar (empty until then), and the time since it broke.
var _shards: Array[Dictionary] = []
var _broken_age := 0.0


func _ready() -> void:
	hide()
	set_process(false)


func set_health(health: int, max_health: int) -> void:
	var new_ratio := clampf(float(health) / max_health, 0.0, 1.0) if max_health > 0 else 0.0
	if new_ratio == ratio:
		return
	var old_ratio := ratio
	ratio = new_ratio
	_shown_ratio = maxf(_shown_ratio, ratio)
	show()
	queue_redraw()
	if _tween:
		_tween.kill()
	if ratio <= 0.0:
		_shatter(old_ratio)
		return
	_tween = create_tween()
	_tween.tween_interval(LOST_DELAY)
	_tween.tween_method(_set_shown_ratio, _shown_ratio, ratio, DRAIN_TIME)


func _set_shown_ratio(value: float) -> void:
	_shown_ratio = value
	queue_redraw()


## `last_ratio`: the health it had, still drawn in red on the pieces.
func _shatter(last_ratio: float) -> void:
	# Slanted cuts, each at a random spot around an even split.
	var full := SIZE + Vector2.ONE * 2.0
	var cuts: Array[Vector2] = [Vector2.ZERO]  # x at the top and at the bottom
	for i in range(1, SHARDS):
		var x := full.x * (i + randf_range(-0.2, 0.2)) / SHARDS
		var slant := randf_range(0.5, 1.2) * (1.0 if i % 2 == 0 else -1.0)
		cuts.append(Vector2(x + slant, x - slant))
	cuts.append(Vector2(full.x, full.x))
	for i in SHARDS:
		var middle := (cuts[i].x + cuts[i].y + cuts[i + 1].x + cuts[i + 1].y) / 4.0
		var side := middle / full.x * 2.0 - 1.0  # -1 left end, 1 right end
		_shards.append({
			left = cuts[i] - Vector2.ONE * middle,
			right = cuts[i + 1] - Vector2.ONE * middle,
			color = FILL_COLOR if (middle - 1.0) / SIZE.x < last_ratio else EMPTY_COLOR,
			position = Vector2(middle - full.x / 2.0, -SIZE.y / 2.0),
			velocity = Vector2(side * 55.0 + randf_range(-12.0, 12.0), randf_range(-120.0, -60.0)),
			angle = 0.0,
			spin = randf_range(6.0, 14.0) * (1.0 if side > 0.0 else -1.0),
		})
	# The enemy flies away and is freed; the pieces stay where the bar was.
	var enemy := get_parent()
	if enemy.get_parent():
		reparent(enemy.get_parent())
	set_process(true)


func _process(delta: float) -> void:
	_broken_age += delta
	if _broken_age >= CRACK_TIME + SHARD_LIFE:
		queue_free()
	elif _broken_age >= CRACK_TIME:
		for shard in _shards:
			shard.velocity.y += SHARD_GRAVITY * delta
			shard.position += shard.velocity * delta
			shard.angle += shard.spin * delta
	queue_redraw()


func _draw_shards() -> void:
	var cracking := _broken_age < CRACK_TIME
	var alpha := clampf((CRACK_TIME + SHARD_LIFE - _broken_age) / SHARD_FADE, 0.0, 1.0)
	for shard in _shards:
		draw_set_transform(shard.position, shard.angle)
		var half := SIZE.y / 2.0
		_draw_shard(shard, half + 1.0, Color(Color.WHITE if cracking else BORDER_COLOR, alpha))
		if not cracking:
			_draw_shard(shard, half, Color(shard.color, alpha))


## The part of a piece up to `half` px above and below its middle.
func _draw_shard(shard: Dictionary, half: float, color: Color) -> void:
	var t := 0.5 - half / (SIZE.y + 2.0)  # along the slanted cuts
	draw_colored_polygon(PackedVector2Array([
		Vector2(lerpf(shard.left.x, shard.left.y, t), -half),
		Vector2(lerpf(shard.right.x, shard.right.y, t), -half),
		Vector2(lerpf(shard.right.y, shard.right.x, t), half),
		Vector2(lerpf(shard.left.y, shard.left.x, t), half),
	]), color)


func _draw() -> void:
	if not _shards.is_empty():
		_draw_shards()
		return
	var top_left := Vector2(-SIZE.x / 2.0, -SIZE.y)
	draw_rect(Rect2(top_left, SIZE).grow(1.0), BORDER_COLOR)
	draw_rect(Rect2(top_left, SIZE), EMPTY_COLOR)
	draw_rect(Rect2(top_left, Vector2(SIZE.x * _shown_ratio, SIZE.y)), LOST_COLOR)
	draw_rect(Rect2(top_left, Vector2(SIZE.x * ratio, SIZE.y)), FILL_COLOR)
