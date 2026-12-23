extends Node2D
## What is left when a slime pops (see slime.gd): drops that fly out, stick to
## the ground or walls they touch and fade, over a puddle that dries up. Only a
## visual; it frees itself. Its origin is on the ground.

const LIFETIME := 1.1
const FADE_TIME := 0.35  # at the end
const RING_TIME := 0.16
const PUDDLE := Vector2(20.0, 2.0)
const DROPS := 28
const GRAVITY := 620.0
const WORLD_MASK := 1
## From the slime's sprite, plus a highlight.
const COLORS: Array[Color] = [
	Color("6da200"), Color("bad200"), Color("bad200"), Color("161320"), Color("f3f1e2")]

var _age := 0.0
var _drops: Array[Dictionary] = []


func _ready() -> void:
	z_index = 1  # in front of the ground it sticks to
	for i in DROPS:
		# A fan from side to side, mostly upwards.
		var angle := lerpf(-PI * 0.95, -PI * 0.05, (i + randf()) / DROPS)
		_drops.append({
			position = Vector2(randf_range(-5.0, 5.0), -4.0),
			velocity = Vector2.from_angle(angle) * randf_range(60.0, 190.0),
			size = [2.0, 2.0, 3.0, 4.0].pick_random(),
			color = COLORS.pick_random(),
			stuck = false,
		})


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var space := get_world_2d().direct_space_state
	for drop in _drops:
		if drop.stuck:
			continue
		drop.velocity.y += GRAVITY * delta
		var next: Vector2 = drop.position + drop.velocity * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			to_global(drop.position), to_global(next), WORLD_MASK))
		drop.stuck = not hit.is_empty()
		drop.position = to_local(hit.position) if drop.stuck else next
	queue_redraw()


func _draw() -> void:
	var alpha := clampf((LIFETIME - _age) / FADE_TIME, 0.0, 1.0)
	if _age < RING_TIME:
		var t := _age / RING_TIME
		draw_arc(Vector2(0.0, -4.0), lerpf(6.0, 22.0, t), 0.0, TAU, 32,
			Color(1.0, 1.0, 1.0, 1.0 - t), 2.0 * (1.0 - t) + 0.5)
	var width := roundf(PUDDLE.x * (1.0 - _age / LIFETIME) / 2.0) * 2.0
	draw_rect(Rect2(-width / 2.0, -PUDDLE.y, width, PUDDLE.y), Color(COLORS[0], alpha))
	for drop in _drops:
		var size: Vector2 = Vector2.ONE * drop.size
		if drop.stuck:
			size = Vector2(drop.size + 1.0, 1.0)  # flattened
			draw_rect(Rect2(drop.position - Vector2(size.x / 2.0, size.y), size), Color(drop.color, alpha))
		else:
			draw_rect(Rect2(drop.position - size / 2.0, size), Color(drop.color, alpha))
