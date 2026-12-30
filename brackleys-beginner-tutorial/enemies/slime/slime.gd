extends GooEnemy
## Walks back and forth, turning at walls and at ledges. Health and hits come from
## Enemy, the death from GooEnemy; touching the knight hurts him through the HitBox child.

@export var speed := 60.0

var direction := 1

@onready var ray_cast_right: RayCast2D = $RayCastRight
@onready var ray_cast_left: RayCast2D = $RayCastLeft
@onready var ray_cast_ground_right: RayCast2D = $RayCastGroundRight
@onready var ray_cast_ground_left: RayCast2D = $RayCastGroundLeft


func _ready() -> void:
	super()
	# So that a group doesn't walk and blink in step.
	animated_sprite.frame = randi() % animated_sprite.sprite_frames.get_frame_count(&"default")


func _move(delta: float) -> void:
	var old_direction := direction
	if ray_cast_right.is_colliding() or global_position.x >= end_x:
		direction = -1
	if ray_cast_left.is_colliding():
		direction = 1
	# Ledge: ground on one side only (both rays miss before the first physics
	# frame, and that must not turn it).
	var ground_right := ray_cast_ground_right.is_colliding()
	var ground_left := ray_cast_ground_left.is_colliding()
	if ground_left and not ground_right:
		direction = -1
	elif ground_right and not ground_left:
		direction = 1
	animated_sprite.flip_h = direction < 0
	if direction != old_direction:
		Debug.event(debug_category, "%s turned %s at x=%.0f" % [
			name, "left" if direction < 0 else "right", position.x])
	position.x += direction * speed * delta
