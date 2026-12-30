class_name SoulEmber
extends StillCollectible
## An ember of a soul: gives health back. With full health it can't be taken and stays there.

const SHEET := preload("res://assets/sprites/soul_ember.png")
const TAKE := {sheet = preload("res://assets/sprites/soul_ember_take.png"), cell = Vector2(36, 48), origin = Vector2(18, 46)}
const SMALL_HEALTH := 20
const BIG_HEALTH := 40

var is_big := false
var health: int:
	get: return BIG_HEALTH if is_big else SMALL_HEALTH


func _init() -> void:
	look = {sheet = SHEET, cell = Vector2(36, 44), origin = Vector2(18, 36), row = 0, light = Color(0.74, 0.95, 0.45, 0.3), reach = 34.0}
	hold_at = Vector2(0.0, -6.0)
	rest.y = -5.0


func _ready() -> void:
	look.row = int(is_big)
	if is_big:
		look.reach = 44.0
		hold_at.y = -8.0
	super()


func _can_take(player: Player) -> bool:
	return player.health < player.stats.max_health


func _take(player: Player) -> void:
	get_tree().call_group("run_hud", "announce", "+%d de vida" % mini(health, player.stats.max_health - player.health))
	player.heal(health)
	play_take(TAKE.merged({row = look.row}), player, Vector2.ZERO)
	queue_free()
