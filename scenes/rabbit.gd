extends Area2D

@onready var _sprite: AnimatedSprite2D = $Sprite


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"player") and _sprite.animation == &"idle":
		_sprite.play(&"scared")


func _on_animation_finished() -> void:
	if _sprite.animation == &"scared":
		# Шорох листвы в момент, когда кролик скрывается.
		var audio := get_tree().get_first_node_in_group(&"audio")
		if audio and audio.has_method(&"play_leaf_rustle"):
			audio.play_leaf_rustle()
		queue_free()
