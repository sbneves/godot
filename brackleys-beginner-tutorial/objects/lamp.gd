class_name Lamp
extends Marker2D
## A light that shines on the hero and the enemies that come close, in a level with a
## LevelLight. The flames of the scenery are painted where the lamps are (tools/scenery/). In a
## dark level it lights the scenery too (levels/darkness.gd), and there his hands and his
## spells are lamps that move; elsewhere the light on the scenery is painted.

const FIRE := Color(1.1, 0.66, 0.26)
const WIND := Color(0.36, 0.62, 0.55)

## Color times strength.
@export var glow := FIRE
@export var reach := 96.0

## 0 to 1.
@export var strength := 1.0

## The scenery takes the color of the wind instead of the fire's.
var is_wind := false
## Who holds it: it doesn't shine on him like on the others (the hero has his own light).
var carrier: Node2D
## Above 0: it goes out by itself, in this many seconds.
var fade_time := 0.0
var _start_strength := 1.0


func _enter_tree() -> void:
	add_to_group("lamps")


func _ready() -> void:
	_start_strength = strength
	set_process(fade_time > 0.0)


func _process(delta: float) -> void:
	strength -= _start_strength / fade_time * delta
	if strength <= 0.0:
		queue_free()


## Lights `sprite`, whose shader uses level_light.gdshaderinc, with the lamp that is
## brightest there. `side`: -1 if the sprite draws itself mirrored.
static func light(sprite: Node2D, material: ShaderMaterial, side := 1.0) -> void:
	var best: Lamp = null
	for lamp: Lamp in sprite.get_tree().get_nodes_in_group("lamps"):
		if lamp.carrier != sprite and (best == null or lamp._brightness(sprite) > best._brightness(sprite)):
			best = lamp
	if best == null:
		return
	var shine := best.glow * best.strength
	material.set_shader_parameter("lamp_place", sprite.to_local(best.global_position) * Vector2(side, 1.0))
	material.set_shader_parameter("lamp_glow", Vector3(shine.r, shine.g, shine.b))
	material.set_shader_parameter("lamp_reach", best.reach)


## Below 0 out of its reach.
func _brightness(sprite: Node2D) -> float:
	return (1.0 - global_position.distance_to(sprite.global_position) / reach) * strength
