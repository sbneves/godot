extends Area2D

func _on_body_entered(body: Node2D) -> void:
	Debug.event("killzone", "%s fell in at %s" % [body.name, body.position.round()])
	# A fall kills even right after a hit, while the knight is invulnerable.
	body.take_damage(99999, self, true)
