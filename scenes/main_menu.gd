extends CanvasLayer
## Главное меню: открывается при запуске и по Escape, ставит игру на паузу.

const SNOWFLAKE_SIZE := 22.0
const SNOWFLAKE_GAP := 10.0

@onready var _root: Control = $Root
@onready var _continue_button: Button = $Root/Panel/VBox/Continue
@onready var _quit_button: Button = $Root/Panel/VBox/Quit

var _started := false
var _snowflakes: Dictionary[Button, TextureRect] = {}
var _tweens: Dictionary[Button, Tween] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for button in [_continue_button, _quit_button]:
		var snowflake := button.get_node("Snowflake") as TextureRect
		_snowflakes[button] = snowflake
		snowflake.pivot_offset = Vector2(SNOWFLAKE_SIZE, SNOWFLAKE_SIZE) * 0.5
		button.mouse_entered.connect(_show_snowflake.bind(button))
		button.mouse_exited.connect(_hide_snowflake.bind(button))
		button.resized.connect(_place_snowflake.bind(button))
	_open()


func _open() -> void:
	_continue_button.text = "Продолжить" if _started else "Начать игру"
	_root.show()
	get_tree().paused = true
	for button in _snowflakes:
		_hide_snowflake(button)
	_continue_button.grab_focus()


func _close() -> void:
	_root.hide()
	get_tree().paused = false
	for button in _snowflakes:
		_hide_snowflake(button)
	if _started:
		return
	_started = true
	var ui := _interaction_ui()
	if ui:
		ui.show_phrase("Надо бы быстрее собрать бревна, становиться холодно...", InteractionUI.UNTIL_BUTTON_PRESS)


func _show_snowflake(button: Button) -> void:
	var snowflake: TextureRect = _snowflakes[button]
	_place_snowflake(button)
	if snowflake.visible and is_equal_approx(snowflake.modulate.a, 1.0):
		return
	snowflake.show()
	var tween := _snowflake_tween(button)
	tween.tween_property(snowflake, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(snowflake, "scale", Vector2.ONE, 0.22).from(Vector2(0.5, 0.5))


func _hide_snowflake(button: Button) -> void:
	var snowflake: TextureRect = _snowflakes[button]
	if not snowflake.visible:
		return
	var tween := _snowflake_tween(button)
	tween.tween_property(snowflake, "modulate:a", 0.0, 0.12)
	tween.parallel().tween_property(snowflake, "scale", Vector2(0.5, 0.5), 0.12)
	tween.chain().tween_callback(snowflake.hide)


## Ставит снежинку слева от надписи, а не у края растянутой кнопки.
func _place_snowflake(button: Button) -> void:
	var snowflake: TextureRect = _snowflakes[button]
	var font := button.get_theme_font(&"font")
	var font_size := button.get_theme_font_size(&"font_size")
	var text_width := font.get_string_size(
		button.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size
	).x
	var left := (button.size.x - text_width) * 0.5 - SNOWFLAKE_GAP - SNOWFLAKE_SIZE
	snowflake.size = Vector2(SNOWFLAKE_SIZE, SNOWFLAKE_SIZE)
	snowflake.position = Vector2(
		maxf(left, 4.0), (button.size.y - SNOWFLAKE_SIZE) * 0.5
	)


func _snowflake_tween(button: Button) -> Tween:
	var previous: Tween = _tweens.get(button)
	if previous and previous.is_valid():
		previous.kill()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tweens[button] = tween
	return tween


func _on_continue_pressed() -> void:
	_close()


func _on_quit_pressed() -> void:
	# Гасим звук перед выходом, чтобы не оставался висящий аудиопоток.
	var audio := get_tree().get_first_node_in_group(&"audio")
	if audio and audio.has_method(&"shutdown"):
		audio.shutdown()
		# Даём аудиомикшеру обработать остановку до выхода.
		await get_tree().create_timer(0.1, true, false, true).timeout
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
