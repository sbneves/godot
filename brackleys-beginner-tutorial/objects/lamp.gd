class_name Lamp
extends Marker2D
## The flame of a lamp: it lights the hero and the enemies that come close, in a level with a
## LevelLight. Its picture and its light on the scenery are painted (tools/scenery/village.py).

## Color times strength.
@export var glow := Color(1.1, 0.66, 0.26)
@export var reach := 96.0


func _enter_tree() -> void:
	add_to_group("lamps")


## Lights `sprite`, whose shader uses level_light.gdshaderinc, with the lamp closest to it.
## `side`: -1 if the sprite draws itself mirrored.
static func light(sprite: Node2D, material: ShaderMaterial, side := 1.0) -> void:
	var nearest: Lamp = null
	for lamp: Lamp in sprite.get_tree().get_nodes_in_group("lamps"):
		if nearest == null or lamp._distance(sprite) < nearest._distance(sprite):
			nearest = lamp
	if nearest == null:
		return
	material.set_shader_parameter("lamp_place", sprite.to_local(nearest.global_position) * Vector2(side, 1.0))
	material.set_shader_parameter("lamp_glow", Vector3(nearest.glow.r, nearest.glow.g, nearest.glow.b))
	material.set_shader_parameter("lamp_reach", nearest.reach)


func _distance(sprite: Node2D) -> float:
	return global_position.distance_squared_to(sprite.global_position)
