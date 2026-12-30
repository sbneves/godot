class_name FireSpell
extends Spell
## Fire: hurts every enemy in the burst. The knight isn't affected by his own fire,
## unless `self_damage` is set.

## Damage to enemies: `damage` on a quick cast, half a point more for each
## part of the charge, up to `charged_damage` when full.
@export var damage := 0.5
@export var charged_damage := 1.5
## How much stronger a full charge is felt by the enemies. The fire barely moves them, only
## its killing blow throws them: gaining room is up to the wind (Enemy.take_light_hit()).
@export var charged_knockback := 1.6
## Whether it breaks the attack of an enemy. Off, only the wind does.
@export var breaks_attacks := false
## Damage to the knight, whatever the charge, with the usual knockback. Zero = his
## own fire doesn't touch him.
@export var self_damage := 0

## Charges, a test (Pause > Developer > Combat): a charged cast uses one of `max_charges`, and every `hits_per_charge`
## enemies hit by quick casts, or hurt by what the wind throws them at, give one back. Without charges it casts
## quickly, however long it is held. Off, charging is free.
@export var uses_charges := false
@export var max_charges := 3
@export var hits_per_charge := 4

const DAMAGE_STEP := 0.5
const OUTER := Color(1.0, 0.3, 0.08)
const MIDDLE := Color(1.0, 0.66, 0.15)
const CORE := Color(1.0, 0.96, 0.75)


func _affect_enemy(enemy: Enemy, side: float, _distance: float) -> void:
	var dealt := damage + floorf((charged_damage - damage) * charge / DAMAGE_STEP) * DAMAGE_STEP
	if enemy.is_helpless():
		Parry.show_critical(enemy, direction)
		enemy.take_critical(dealt, self, side)
		return
	enemy.take_light_hit(dealt, self, side, lerpf(1.0, charged_knockback, charge), breaks_attacks)
	if Run.has(&"wildfire"):
		enemy.ignite()


func _burst_at(center: Vector2, direct: Node) -> void:
	super(center, direct)
	if Run.has(&"embers"):
		Embers.leave(get_parent(), center, blast_radius(charge))


func _affect_player(player: Player, _away: Vector2) -> void:
	if self_damage > 0:
		player.take_damage(self_damage, self)


func _draw_bolt() -> void:
	if is_instance_valid(homes_on):
		_draw_parry_bolt()
		return
	draw_circle(Vector2.ZERO, 7.0 + 0.6 * sin(_age * 40.0), Color(OUTER, 0.2))
	_draw_flame(4.2, 11.0, OUTER, 0.0)
	_draw_flame(3.0, 7.0, MIDDLE, 1.3)
	_draw_flame(1.7, 3.5, CORE, 2.6)


## The shot that follows a parry, its pixels the size of the others whatever the charge.
func _draw_parry_bolt() -> void:
	var cell: Vector2 = Parry.BOLT.cell
	var frame := int(_age * FoeEffect.FPS) % int(Parry.BOLT.sheet.get_width() / cell.x)
	draw_texture_rect_region(Parry.BOLT.sheet, Rect2(-Parry.BOLT.origin / scale, cell / scale),
		Rect2(Vector2(frame * cell.x, 0.0), cell))


## A round head with a pointed tail that waves behind it.
func _draw_flame(radius: float, tail: float, color: Color, phase: float) -> void:
	var points := PackedVector2Array()
	for i in 11:
		points.append(Vector2.from_angle(-PI / 2.0 + PI * i / 10.0) * radius)
	var wave := sin(_age * 35.0 + phase)
	var length := tail * (1.0 + 0.2 * sin(_age * 50.0 + phase))
	points.append(Vector2(-length * 0.5, radius * (0.6 + 0.2 * wave)))
	points.append(Vector2(-length, radius * 0.5 * wave))
	points.append(Vector2(-length * 0.5, -radius * (0.6 - 0.2 * wave)))
	draw_colored_polygon(points, color)
