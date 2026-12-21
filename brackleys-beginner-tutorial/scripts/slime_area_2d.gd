extends Area2D


func _on_body_entered(body: Node2D) -> void:
	Debug.event("slime", "%s touched %s" % [get_parent().name, body.name])
	body.take_damage(1, get_parent())


func _physics_process(_delta: float) -> void:
	# body_entered fires only once per touch: if the knight is still inside the
	# slime when his invulnerability ends, he must get hurt again.
	for body in get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(1, get_parent())
