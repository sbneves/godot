class_name LevelLight
extends Resource
## The light of a level on the characters, so that they look like part of the scenery.
## Set it in `light` of the Level. The shaders are in components/level_light.gdshaderinc.

## The colors of the air, from black to the brightest: his colors lean towards the
## one that is as bright as they are. Always 6.
@export var shades: PackedColorArray
## How much they lean: 0 = keep their own colors, 1 = only the ones above.
@export_range(0.0, 1.0) var shade_amount := 0.45
@export var brightness := 1.0
## The moonlight along their upper edges, and which side it comes from: -1 left, 1 right.
@export var moon_color := Color.WHITE
@export var moon_strength := 0.75
@export_range(-1.0, 1.0) var moon_side := 1.0
## How far the magic in the hero's hands lights him, px.
@export var hand_reach := 13.0


func apply(material: ShaderMaterial) -> void:
	material.set_shader_parameter("has_light", true)
	var colors: Array[Vector3] = []
	for shade in shades:
		colors.append(Vector3(shade.r, shade.g, shade.b))
	material.set_shader_parameter("shades", colors)
	material.set_shader_parameter("shade_amount", shade_amount)
	material.set_shader_parameter("brightness", brightness)
	material.set_shader_parameter("moon_light", Vector3(moon_color.r, moon_color.g, moon_color.b) * moon_strength)
	material.set_shader_parameter("moon_side", moon_side)
