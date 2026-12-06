class_name TypewriterLabel
extends Label

const CHARACTERS_PER_SECOND := 42.0

var _printing: Tween


func _ready() -> void:
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING


func type_text(message: String) -> void:
	finish_printing()
	text = message
	if message.is_empty():
		return
	visible_ratio = 0.0
	_printing = create_tween()
	_printing.tween_property(self, "visible_ratio", 1.0, message.length() / CHARACTERS_PER_SECOND)


func is_printing() -> bool:
	return _printing != null and _printing.is_running()


func finish_printing() -> void:
	if _printing:
		_printing.kill()
		_printing = null
	visible_ratio = 1.0
