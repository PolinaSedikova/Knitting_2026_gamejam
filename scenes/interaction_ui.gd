extends CanvasLayer
class_name InteractionUI
## UI взаимодействия: сообщения внизу экрана и окно прялки.

signal spinning_layer_closed(layer_number: int)

const UNTIL_BUTTON_PRESS := INF

@export var phrase_path: NodePath = ^"Phrase"
@export var window_path: NodePath = ^"Window"
@export var window_text_path: NodePath = ^"Window/Panel/Frame/Content/Text"

var _phrase: Control
var _phrase_text: TypewriterLabel
var _window: Control
var _window_text: TypewriterLabel
var _player: Node2D
var _phrase_time := 0.0
var _completed_layer := 0
var _ending_started := false

@onready var _text_panel: Control = $Window/Panel
@onready var _spinning_board: SpinningBoard = $Window/SpinningBoard
@onready var _ending: GameEnding = $Ending


func _ready() -> void:
	_phrase = get_node_or_null(phrase_path)
	_window = get_node_or_null(window_path)
	_window_text = get_node_or_null(window_text_path)
	_text_panel.get_node("Frame/Content/Hint").show()
	_spinning_board.close_requested.connect(close_window)
	_spinning_board.layer_completed.connect(_on_spinning_layer_completed)
	if _phrase:
		_phrase_text = _phrase.get_node("Frame/Content/Text")
		_phrase.hide()
	if _window:
		_window.hide()


## Показать фразу на указанное время или до нажатия кнопки (UNTIL_BUTTON_PRESS).
func show_phrase(text: String, seconds: float) -> void:
	if _phrase_text == null:
		return
	_phrase_text.type_text(text)
	_phrase.show()
	_phrase_time = seconds


## Показать окно; пока оно открыто, персонаж не управляется.
func show_window(text: String, player: Node2D, spinning := false) -> void:
	if _window == null or is_window_open():
		return
	if _phrase:
		_phrase.hide()
		_phrase_time = 0.0
	_player = player
	if spinning:
		_spinning_board.prepare_layer()
	elif _window_text:
		_window_text.type_text(text)
	_text_panel.visible = not spinning
	_spinning_board.visible = spinning
	_window.show()
	if _player and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(false)


func is_window_open() -> bool:
	return _ending_started or (_window != null and _window.visible)


func close_window() -> void:
	if _ending_started:
		return
	if _window:
		_window.hide()
	var layer_number := _completed_layer
	_completed_layer = 0
	if layer_number == SpinningBoard.LAYERS.size():
		_ending_started = true
		$"../granma".queue_free()
	elif _player and _player.has_method("set_input_enabled"):
		_player.set_input_enabled(true)
	if layer_number > 0:
		spinning_layer_closed.emit(layer_number)


func _on_spinning_layer_completed(layer_number: int) -> void:
	_completed_layer = layer_number


func _on_spring_finished() -> void:
	if _ending_started:
		_ending.start_dialogue()


func _process(delta: float) -> void:
	if _phrase == null or not _phrase.visible or _phrase_text.is_printing():
		return
	_phrase_time -= delta
	if _phrase_time <= 0.0:
		_phrase.hide()


func _input(event: InputEvent) -> void:
	if _phrase_time != UNTIL_BUTTON_PRESS or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		if _phrase_text.is_printing():
			_phrase_text.finish_printing()
		else:
			_phrase.hide()
			_phrase_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if is_window_open() and event.is_action_pressed(&"ui_cancel"):
		close_window()
		get_viewport().set_input_as_handled()
