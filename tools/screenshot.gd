extends SceneTree
## Снимает скриншот запущенного уровня (для быстрой визуальной проверки).
##
##   godot --path . --script tools/screenshot.gd -- <выходной_файл.png> [кадров_ожидания]

var _frames_left := 30
var _out_path := "user://screenshot.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_path = args[0]
	if args.size() > 1:
		_frames_left = int(args[1])
	root.add_child(load("res://scenes/level.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frames_left -= 1
	if _frames_left > 0:
		return false
	var image := root.get_texture().get_image()
	image.save_png(_out_path)
	print("Скриншот сохранён: ", ProjectSettings.globalize_path(_out_path))
	return true
