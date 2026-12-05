extends SceneTree
## Снимает серию скриншотов: персонаж идёт по 4 направлениям.
## Быстрая визуальная проверка анимаций ходьбы.
##
##   godot --path . --script tools/screenshot_walk.gd -- <префикс>

var _out_prefix := "/tmp/walk"
var _step := 0
var _frame := 0
var _sequence := [&"move_left", &"move_right", &"move_up", &"move_down"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_prefix = args[0]
	root.add_child(load("res://scenes/level.tscn").instantiate())


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 5:
		return false
	if _step < _sequence.size() and _frame % 20 == 0:
		if _step > 0:
			Input.action_release(_sequence[_step - 1])
		Input.action_press(_sequence[_step])
		_step += 1
	elif _frame % 20 == 10 and _step > 0 and _step <= _sequence.size():
		var image := root.get_texture().get_image()
		image.save_png("%s_%d.png" % [_out_prefix, _step - 1])
		print("saved %s_%d.png" % [_out_prefix, _step - 1])
		if _step == _sequence.size():
			Input.action_release(_sequence[_step - 1])
			return true
	return false
