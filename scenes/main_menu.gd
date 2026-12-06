extends CanvasLayer
## Главное меню: открывается при запуске и по Escape, ставит игру на паузу.

@onready var _root: Control = $Root
@onready var _continue_button: Button = $Root/Panel/VBox/Continue

var _started := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open()


func _open() -> void:
	_continue_button.text = "Продолжить" if _started else "Начать игру"
	_root.show()
	get_tree().paused = true
	_continue_button.grab_focus()


func _close() -> void:
	_root.hide()
	get_tree().paused = false
	if _started:
		return
	_started = true
	var ui := _interaction_ui()
	if ui:
		ui.show_phrase("Нажми любую кнопку", InteractionUI.UNTIL_BUTTON_PRESS)


func _on_continue_pressed() -> void:
	_close()


func _on_quit_pressed() -> void:
	# Гасим звук перед выходом, чтобы не оставался висящий аудиопоток.
	var audio := get_tree().get_first_node_in_group(&"audio")
	if audio and audio.has_method(&"shutdown"):
		audio.shutdown()
	get_tree().quit()


func _interaction_ui() -> InteractionUI:
	return get_node_or_null(^"../InteractionUI") as InteractionUI


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	var ui := _interaction_ui()
	if not _root.visible and ui and ui.is_window_open():
		# Сначала закрываем окно предмета, меню не открываем.
		ui.close_window()
		get_viewport().set_input_as_handled()
		return
	if _root.visible:
		_close()
	else:
		_open()
	get_viewport().set_input_as_handled()
