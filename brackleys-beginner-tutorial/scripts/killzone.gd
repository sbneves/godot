extends Area2D

func _on_body_entered(body: Node2D) -> void:
	Debug.event("killzone", "%s fell in at %s" % [body.name, body.position.round()])
	body.take_damage(99999, self)
