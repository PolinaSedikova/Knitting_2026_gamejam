extends Area2D

@onready var _sprite: AnimatedSprite2D = $Sprite


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"player") and _sprite.animation == &"idle":
		_sprite.play(&"scared")


func _on_animation_finished() -> void:
	if _sprite.animation == &"scared":
		queue_free()
