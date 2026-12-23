extends Spell
## Wind: bursts where it hits (an enemy, a wall or the ground) and pushes
## everything near that point away from it: every enemy around and the knight
## himself. Shot at the ground under his feet, it throws him up; shot at an
## enemy right in front of him, it throws both apart. It doesn't hurt.
## Running out of range it just fades, without a burst.

const COLOR := Color(0.8, 0.97, 1.0)
const GLOW := Color(0.45, 0.85, 1.0)
const BLAST := preload("res://player/wind_blast.tscn")
const WORLD_MASK := 1
## From an enemy's origin (its feet) to its middle.
const ENEMY_MIDDLE := Vector2(0.0, -6.0)
## The bolt can sink this much into a wall before it notices; the burst starts
## back outside of it.
const BACK_OFF := 6.0

## How far from the point of impact the burst reaches.
@export var blast_radius := 44.0
## Push on enemies: away from the burst (x) and up (y, negative). At the edge
## of the burst only `edge_strength` of the sideways push is left.
@export var enemy_push := Vector2(420.0, -200.0)
@export_range(0.0, 1.0) var edge_strength := 0.6
## Speed the knight is thrown at, straight away from the burst. The same all
## over the burst, so he can count on it.
@export var player_push := 400.0


func _hit_enemy(enemy: Node) -> void:
	_burst_at(global_position, enemy)


func _hit_world() -> void:
	_burst_at(global_position - direction * BACK_OFF, null)


## `direct`: the enemy that was hit, if any. It always gets the whole push, the
## way the spell was flying.
func _burst_at(center: Vector2, direct: Node) -> void:
	var blast := BLAST.instantiate()
	blast.radius = blast_radius
	blast.position = center
	get_parent().add_child(blast)

	var pushed := 0
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_dead:
			continue
		var offset := enemy.global_position + ENEMY_MIDDLE - center
		var side := signf(offset.x)
		var strength := 1.0
		if enemy == direct:
			side = signf(direction.x)
		elif _reaches(center, offset):
			strength = lerpf(1.0, edge_strength, offset.length() / blast_radius)
		else:
			continue
		pushed += 1
		enemy.take_hit(damage, self, Vector2(enemy_push.x * side * strength, enemy_push.y))
	Debug.event("spell", "wind burst at %s pushed %d" % [center.round(), pushed])

	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		# Measured from where he casts, so shooting straight down throws him
		# straight up.
		var offset := player.cast_origin() - center
		if _reaches(center, offset):
			var away := offset.normalized() if offset.length() > 1.0 else -direction
			player.push(away * player_push)


## Near enough, and with no wall in between.
func _reaches(center: Vector2, offset: Vector2) -> bool:
	if offset.length() > blast_radius:
		return false
	var query := PhysicsRayQueryParameters2D.create(center, center + offset, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _draw_bolt() -> void:
	draw_circle(Vector2.ZERO, 6.5, Color(GLOW, 0.18))
	# Three crescents, one behind the other, that swell and shrink in turn.
	for i in 3:
		var radius := 6.5 - 1.3 * i + 0.7 * sin(_age * 30.0 - i * 1.5)
		var center := Vector2(-3.5 * i, 0.0)
		draw_arc(center, radius, -1.15, 1.15, 14, Color(COLOR, 0.95 - 0.25 * i), 1.6 - 0.3 * i)
	# And a little whirl in the middle.
	var turn := _age * 22.0
	for i in 2:
		draw_arc(Vector2(-1.0, 0.0), 2.4, turn + PI * i, turn + PI * i + 2.0, 8, COLOR, 0.9)
