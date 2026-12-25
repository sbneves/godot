extends Sprite2D
## The picture of the blocks that he can jump through from below (platform.tscn and
## one_way_platform.tscn). A level can have its own: `platform_skin` of the Level.

## A skin is 32x16 and its top is where he stands, 4 px above the origin of the block.
const SKIN_Y := 4.0


func _ready() -> void:
	if Level.current_platform_skin:
		texture = Level.current_platform_skin
		region_enabled = false
		position.y = SKIN_Y
		material = Level.current_scenery_material
