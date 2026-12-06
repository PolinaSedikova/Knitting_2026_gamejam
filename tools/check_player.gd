extends SceneTree
## Headless smoke test: loads the level, simulates input, checks the player
## walks in 4 + diagonal directions and plays the expected animations.
##
##   godot --headless --path . --script tools/check_player.gd

const FRAMES_PATH := "res://player/player_frames.tres"
const EXPECTED := [
	"idle_down", "idle_up", "idle_right",
	"walk_down", "walk_up", "walk_right",
]

var _failures: Array[String] = []


func _initialize() -> void:
	# Проверяем, что действия ввода объявлены в проекте и привязаны к клавишам.
	for action in [&"move_left", &"move_right", &"move_up", &"move_down", &"run"]:
		_check(InputMap.has_action(action), "действие ввода %s объявлено" % action)
	var key_checks := {
		&"move_right": KEY_D, &"move_left": KEY_A, &"move_up": KEY_W, &"move_down": KEY_S,
		&"run": KEY_SHIFT,
	}
	for action: StringName in key_checks:
		if not InputMap.has_action(action):
			continue
		var found := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key_event := event as InputEventKey
				if key_event.physical_keycode == key_checks[action] or key_event.keycode == key_checks[action]:
					found = true
		_check(found, "у действия %s есть ожидаемая клавиша" % action)

	var frames: SpriteFrames = load(FRAMES_PATH)
	_check(frames != null, "player_frames.tres загружается")
	if frames:
		for animation in EXPECTED:
			if not _check(frames.has_animation(animation), "анимация %s существует" % animation):
				continue
			_check(frames.get_frame_count(animation) > 0, "в %s есть кадры" % animation)
			_check(frames.get_frame_texture(animation, 0) != null, "в %s есть текстуры" % animation)

	var level: Node = load("res://scenes/level.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.get_node("MainMenu/Root/Panel/VBox/Continue").pressed.emit()

	var player := level.get_node_or_null("Player") as CharacterBody2D
	_check(player != null, "Player есть в уровне")
	if player == null:
		_finish()
		return

	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	await process_frame
	await physics_frame
	_check(player.facing == &"down", "стартовое направление down")
	_check(player.movement_state == &"idle", "стартовое состояние idle")

	var walk_left := "walk_left" if _has_animation(frames, &"walk_left") else "walk_right"
	var cases := [
		[[&"move_left"], &"left", walk_left],
		[[&"move_up"], &"up", "walk_up"],
		[[&"move_right"], &"right", "walk_right"],
		[[&"move_down"], &"down", "walk_down"],
		# Диагональ: анимации диагонали нет → берётся доминирующая ось.
		[[&"move_left", &"move_up"], &"up", "walk_up"],
	]

	var start_position: Vector2 = player.position
	for case in cases:
		var actions: Array = case[0]
		for action in actions:
			Input.action_press(action)
		for i in 14:
			await physics_frame
		_check(player.facing == case[1], "ввод %s → facing=%s (получено %s)" % [actions, case[1], player.facing])
		_check(sprite.animation == case[2], "ввод %s → анимация %s (получено %s)" % [actions, case[2], sprite.animation])
		_check(player.movement_state == &"walk", "ввод %s → состояние walk (получено %s)" % [actions, player.movement_state])
		for action in actions:
			Input.action_release(action)
		for i in 30:
			await physics_frame

	_check(player.position.distance_to(start_position) > 1.0, "персонаж сдвинулся с места")
	_check(sprite.animation == &"idle_up", "после остановки сохраняется последнее направление (idle_up)")
	_check(player.movement_state == &"idle", "после остановки состояние idle")
	_check(player.velocity.length() < 1.0, "персонаж остановился")

	# Отражаемая анимация: держим левое направление на walk_right.
	var mirror_ok := true
	if not _has_animation(frames, &"walk_left"):
		player.set_facing(&"left")
		player.movement_state = &"walk"
		player.refresh_animation()
		_check(sprite.flip_h, "при отсутствии walk_left используется зеркальный walk_right")
		mirror_ok = sprite.flip_h
	else:
		player.set_facing(&"left")
		_check(sprite.animation == &"walk_left" or sprite.animation == &"idle_left", "set_facing(left) применяется")
	_check(mirror_ok, "зеркалирование проверено")

	# Бег: анимаций run_* нет, значит состояние должно остаться walk.
	player.set_facing(&"down")
	Input.action_press(&"run")
	Input.action_press(&"move_down")
	for i in 12:
		await physics_frame
	_check(player.movement_state == &"walk", "при отсутствии run_* бег не включается (walk)")
	Input.action_release(&"move_down")
	Input.action_release(&"run")
	for i in 20:
		await physics_frame

	player.set_facing(&"down")
	_finish()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures.append(message)
		print("  FAIL: ", message)
	else:
		print("  ok: ", message)
	return condition


func _has_animation(frames: SpriteFrames, name: StringName) -> bool:
	return frames != null and frames.has_animation(name)


func _finish() -> void:
	if _failures.is_empty():
		print("\nВСЕ ПРОВЕРКИ ПРОШЛИ")
		quit(0)
	else:
		print("\nОШИБОК: ", _failures.size())
		quit(1)
