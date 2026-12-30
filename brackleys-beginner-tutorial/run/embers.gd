class_name Embers
extends Node2D
## The flames that the burst of the fire leaves on the ground (upgrade "embers"): they burn the enemies on them.
## Drawn with the particles of the fire spell.

const FIRE := preload("res://player/fire_spell.tscn")
const HEIGHT := 18.0

var half_width := 18.0
var _left := Upgrades.EMBERS_TIME
var _flames: CPUParticles2D

## Enemy (instance id) -> the physics frame until which the flames, any of them, leave it alone.
static var _burned := {}


## On the ground under `at`, if there is any near.
static func leave(parent: Node2D, at: Vector2, radius: float) -> void:
	var hit := Spell.ray(parent.get_world_2d(), at + Vector2(0.0, -4.0), at + Vector2(0.0, radius + 4.0))
	if hit.is_empty() or hit.normal.y > -0.5:
		return
	var embers := Embers.new()
	embers.half_width = radius
	embers.position = hit.position
	parent.add_child(embers)


func _ready() -> void:
	z_index = 4
	var spell := FIRE.instantiate()
	_flames = spell.get_node("Trail").duplicate()
	spell.free()
	_flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_flames.emission_rect_extents = Vector2(half_width, 1.0)
	_flames.amount = int(half_width * 1.6)
	_flames.lifetime = 0.45
	_flames.position.y = -2.0
	add_child(_flames)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_flames.emitting = false
		if _left <= -_flames.lifetime:
			queue_free()
		return
	var now := Engine.get_physics_frames()
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var offset := enemy.global_position - global_position
		if enemy.is_dead or absf(offset.x) > half_width + 5.0 or offset.y > 4.0 or offset.y < -HEIGHT \
				or _burned.get(enemy.get_instance_id(), 0) > now:
			continue
		_burned[enemy.get_instance_id()] = now + int(Upgrades.EMBERS_PERIOD * Engine.physics_ticks_per_second)
		enemy.take_light_hit(Upgrades.EMBERS_DAMAGE, self, 0.0)
