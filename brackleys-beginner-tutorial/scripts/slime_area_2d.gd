extends Area2D


func _on_body_entered(body: Node2D) -> void:
	Debug.event("slime", "%s touched %s" % [get_parent().name, body.name])
	body.take_damage(1, get_parent())
