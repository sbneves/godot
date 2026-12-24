class_name Backdrop
extends Sprite2D
## One strip of a level's background (or foreground): it loops sideways and moves slower,
## or faster, than the level. Made for this instead of Parallax2D, which ignores the zoom
## of the camera, so its pictures would sit at a different height on each screen.
## The picture is drawn as seen on a VIEW_HEIGHT tall screen with the camera at its lowest;
## on a taller one it keeps its place in relation to the bottom of the screen.

const VIEW_HEIGHT := 162.0

## How much it moves when the camera does: 0 = stuck to the screen, 1 = like the level.
@export var scroll := Vector2(0.5, 0.2)
## The sky: it always covers the whole screen, from the top.
@export var is_sky := false
## Rows of the picture above the top of a VIEW_HEIGHT screen, for strips so tall that they
## would show where they end when the camera climbs or the screen is taller, px.
@export var above := 0.0


func _ready() -> void:
	centered = false
	region_enabled = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	process_priority = 100  # after the camera has moved
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var size := texture.get_size()
	var level := owner as Level
	var top := 0.0
	if is_sky:
		scale = Vector2.ONE * maxf(1.0, view.size.y / size.y)
	else:
		var climbed := level.camera_limit_bottom - view.end.y if level else 0.0
		top = view.size.y - VIEW_HEIGHT + climbed * scroll.y - above
	position = Vector2(view.position.x - fposmod(view.position.x * scroll.x, size.x), view.position.y + top)
	region_rect = Rect2(0.0, 0.0, size.x + ceilf(view.size.x), size.y)
