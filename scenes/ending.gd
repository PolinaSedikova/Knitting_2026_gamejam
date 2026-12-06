class_name GameEnding
extends Control

const LINES := [
	"Молодцы! Спасибо, что помогли мне доплести гобелен.",
	"Долго же тянулась эта зима. А теперь она наконец закончилась!",
]

var _line_index := 0

@onready var _dialogue: Control = $Dialogue
@onready var _text: TypewriterLabel = $Dialogue/Message/Frame/Content/Text
@onready var _hint: Label = $Dialogue/Message/Frame/Content/Hint
@onready var _credits: ColorRect = $Credits
@onready var _menu_button: Button = $Credits/Center/Content/MainMenu


func start_dialogue() -> void:
	_text.type_text(LINES[_line_index])
	_hint.text = "Любая кнопка — дальше"
	_hint.show()
	show()


func _input(event: InputEvent) -> void:
	if not _dialogue.is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	if not (
		event is InputEventKey or event is InputEventMouseButton
		or event is InputEventJoypadButton or event is InputEventScreenTouch
	):
		return
	get_viewport().set_input_as_handled()
	if _text.is_printing():
		_text.finish_printing()
		return
	_line_index += 1
	if _line_index < LINES.size():
		_text.type_text(LINES[_line_index])
	else:
		_dialogue.hide()
		_credits.show()
		_menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	get_tree().reload_current_scene()
