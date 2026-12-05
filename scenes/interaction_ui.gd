extends CanvasLayer
class_name InteractionUI
## UI взаимодействия: фраза над головой персонажа и окно, которое
## закрывается по Escape.

const UNTIL_BUTTON_PRESS := INF

@export var phrase_path: NodePath = ^"Phrase"
@export var window_path: NodePath = ^"Window"
@export var window_text_path: NodePath = ^"Window/Panel/Text"
@export var phrase_offset := Vector2(0.0, -46.0)

var _phrase: Label
var _window: Control
var _window_text: Label
var _player: Node2D
var _phrase_time := 0.0

@onready var _text_panel: Control = $Window/Panel
@onready var _spinning_board: SpinningBoard = $Window/SpinningBoard


func _ready() -> void:
	_phrase = get_node_or_null(phrase_path)
	_window = get_node_or_null(window_path)
	_window_text = get_node_or_null(window_text_path)
	_spinning_board.close_requested.connect(close_window)
	if _phrase:
		_phrase.hide()
	if _window:
		_window.hide()


## Показать фразу на указанное время или до нажатия кнопки (UNTIL_BUTTON_PRESS).
func show_phrase(player: Node2D, text: String, seconds: float) -> void:
	if _phrase == null:
		return
	_player = player
	_phrase.text = text
	_phrase.size = _phrase.get_combined_minimum_size()
	_phrase.show()
	_phrase_time = seconds
	_update_phrase_position()


## Показать окно; пока оно открыто, персонаж не управляется.
func show_window(text: String, player: Node2D, spinning := false) -> void:
	if _window == null or is_window_open():
		return
	_player = player
	var show_board := spinning and _spinning_board.prepare_layer()
	if _window_text:
		_window_text.text = "Все слои готовы." if spinning and not show_board else text
	_text_panel.visible = not show_board
	_spinning_board.visible = show_board
	_window.show()
	if _player and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)


func is_window_open() -> bool:
	return _window != null and _window.visible


func close_window() -> void:
	if _window:
		_window.hide()
	if _player and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)


func _process(delta: float) -> void:
	if _phrase == null or not _phrase.visible:
		return
	_phrase_time -= delta
	if _phrase_time <= 0.0:
		_phrase.hide()
		return
	_update_phrase_position()


func _update_phrase_position() -> void:
	if _phrase == null or _player == null or not is_instance_valid(_player):
		return
	var world := _player.global_position + phrase_offset
	var screen := get_viewport().get_canvas_transform() * world
	_phrase.position = screen - _phrase.size * 0.5


func _input(event: InputEvent) -> void:
	if _phrase_time != UNTIL_BUTTON_PRESS or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		_phrase.hide()
		_phrase_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if is_window_open() and event.is_action_pressed(&"ui_cancel"):
		close_window()
		get_viewport().set_input_as_handled()
