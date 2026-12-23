extends Spell
## Wind: throws everything in the burst away from it, without hurting: enemies
## and the knight himself. Shot at the ground under his feet, it throws him up;
## shot at an enemy right in front of him, it throws both apart.

const COLOR := Color(0.8, 0.97, 1.0)
const GLOW := Color(0.45, 0.85, 1.0)

## Push on enemies: away from the burst (x) and up (y, negative). At the edge
## of the burst only `edge_strength` of the sideways push is left.
@export var enemy_push := Vector2(210.0, -160.0)
@export var charged_enemy_push := Vector2(480.0, -230.0)
@export_range(0.0, 1.0) var edge_strength := 0.6
## Speed the knight is thrown at, straight away from the burst. The same all
## over the burst, so he can count on it. Without charge, shooting at the ground
## is as high as a jump (the way up on touch, where there is no jump button).
@export var player_push := 335.0
@export var charged_player_push := 460.0


func _affect_enemy(enemy: Enemy, side: float, distance: float) -> void:
	var push := enemy_push.lerp(charged_enemy_push, charge)
	push.x *= side * lerpf(1.0, edge_strength, distance)
	enemy.take_hit(0, self, push)


func _affect_player(player: Player, away: Vector2) -> void:
	player.push(away * lerpf(player_push, charged_player_push, charge))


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
