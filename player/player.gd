class_name TopDownPlayer
extends CharacterBody2D
## Универсальный top-down персонаж для Godot 4.
##
## Двигается в 8 направлениях. Анимации ищутся по имени:
##   <состояние>_<направление>, например idle_down, walk_left, run_up
## Диагональные анимации необязательны:
##   walk_down_right, walk_up_left и т.д. (сначала вертикаль, потом горизонталь)
## Если диагональной анимации нет, берётся доминирующая ось (walk_down, walk_right).
## Если нет walk_*, используется idle_* и наоборот, а если нет направлений —
## просто idle / walk без суффикса. Так что сцена работает даже с одной анимацией.
##
## Чтобы прицепить свой спрайтшит: открой player/player.tscn, выбери узел
## Sprite (AnimatedSprite2D) → в инспекторе Sprite Frames создай анимации
## с именами из списка выше. Скрипт трогать не нужно.

signal direction_changed(direction: StringName)
signal movement_state_changed(state: StringName)

const _DIRECTIONS: Array[StringName] = [&"down", &"up", &"left", &"right"]
const _DIAGONAL_THRESHOLD := 0.45  # доля оси, при которой считается диагональ

@export_group("Движение")
## Скорость обычной ходьбы, пикселей в секунду.
@export_range(0.0, 2000.0, 1.0, "suffix:px/s") var walk_speed := 70.0
## Скорость бега (при зажатом действии run).
@export_range(0.0, 2000.0, 1.0, "suffix:px/s") var run_speed := 100.0
## Как быстро персонаж набирает скорость.
@export_range(0.0, 20000.0, 10.0) var acceleration := 1400.0
## Как быстро персонаж останавливается без ввода.
@export_range(0.0, 20000.0, 10.0) var friction := 2000.0
## Разрешить бег (Shift). Выключите, если анимаций бега нет.
@export var allow_run := true

@export_group("Анимация")
## Узел AnimatedSprite2D, на котором проигрываются анимации.
@export var sprite_path: NodePath = ^"Sprite"
## Высота персонажа в игровых единицах. Кадры любого размера
## (например 516×516) автоматически масштабируются под неё.
@export var sprite_height := 32.0
@export var idle_prefix := "idle"
@export var walk_prefix := "walk"
@export var run_prefix := "run"
## Масштабировать скорость анимации по фактической скорости персонажа.
@export var speed_scales_animation := true
@export_range(0.1, 4.0, 0.05) var animation_speed_min := 0.4
@export_range(0.1, 4.0, 0.05) var animation_speed_max := 1.8

@export_group("Ввод")
@export var input_enabled := true
@export var action_left := &"move_left"
@export var action_right := &"move_right"
@export var action_up := &"move_up"
@export var action_down := &"move_down"
@export var action_run := &"run"

## Текущее направление взгляда (down / up / left / right).
var facing: StringName = &"down"
## Текущее состояние анимации (idle / walk / run).
var movement_state: StringName = &"idle"

@onready var _sprite: AnimatedSprite2D = get_node_or_null(sprite_path) as AnimatedSprite2D

var _diagonal: StringName = &""
var _current_animation: StringName = &""
var _current_flip := false
var _has_run_frames := false
var _frames_ref: SpriteFrames = null


func _ready() -> void:
	if _sprite == null:
		push_warning("TopDownPlayer: не найден AnimatedSprite2D по пути '%s'." % sprite_path)
		return
	if _sprite.sprite_frames == null:
		push_warning("TopDownPlayer: у AnimatedSprite2D не назначен SpriteFrames.")
		return
	_has_run_frames = _any_animation_with_prefix(run_prefix)
	_fit_sprite_to_height()
	refresh_animation()


func _physics_process(delta: float) -> void:
	var input_vector := _get_input_vector()
	var sprinting := allow_run and _has_run_frames and Input.is_action_pressed(action_run)
	var max_speed := run_speed if sprinting else walk_speed

	if input_vector.is_zero_approx():
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	else:
		velocity = velocity.move_toward(input_vector * max_speed, acceleration * delta)

	move_and_slide()
	_update_facing(input_vector)
	_update_state(not input_vector.is_zero_approx())
	refresh_animation()


## Возвращает нормализованный вектор ввода.
func _get_input_vector() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	return Input.get_vector(action_left, action_right, action_up, action_down)


## Определяет направление взгляда по вводу, а при отпущенных клавишах —
## по остаточной скорости (чтобы персонаж не «смотрел» в стену).
func _update_facing(input_vector: Vector2) -> void:
	var reference := input_vector
	if reference.is_zero_approx():
		reference = velocity
	if reference.length_squared() < 0.01:
		return

	var vertical := &"down" if reference.y > 0.0 else &"up"
	var horizontal := &"right" if reference.x > 0.0 else &"left"

	var new_facing: StringName
	var new_diagonal: StringName = &""
	if absf(reference.x) >= _DIAGONAL_THRESHOLD and absf(reference.y) >= _DIAGONAL_THRESHOLD:
		new_facing = vertical if absf(reference.y) >= absf(reference.x) else horizontal
		new_diagonal = StringName("%s_%s" % [vertical, horizontal])
	elif absf(reference.x) > absf(reference.y):
		new_facing = horizontal
	else:
		new_facing = vertical

	_diagonal = new_diagonal
	if new_facing != facing:
		facing = new_facing
		direction_changed.emit(facing)


## Обновляет состояние idle / walk / run.
func _update_state(is_moving: bool) -> void:
	var state: StringName = &"idle"
	if is_moving:
		var wants_run := allow_run and Input.is_action_pressed(action_run)
		# Бег без анимаций run_* не имеет смысла — остаёмся в walk.
		state = &"run" if wants_run and _has_run_frames else &"walk"
	if state != movement_state:
		movement_state = state
		movement_state_changed.emit(state)


## Есть ли у SpriteFrames хоть одна анимация с таким префиксом.
func _any_animation_with_prefix(prefix: String) -> bool:
	if _sprite == null or _sprite.sprite_frames == null:
		return false
	for animation in _sprite.sprite_frames.get_animation_names():
		if animation == prefix or animation.begins_with(prefix + "_"):
			return true
	return false


## Подгоняет кадры любого размера под sprite_height и ставит pivot у ног.
func _fit_sprite_to_height() -> void:
	var frames := _sprite.sprite_frames
	if frames == null or frames.get_animation_names().is_empty():
		return
	var first: String = frames.get_animation_names()[0]
	if frames.get_frame_count(first) == 0:
		return
	var texture := frames.get_frame_texture(first, 0)
	if texture == null:
		return
	var height := float(texture.get_height())
	if height <= 0.0:
		return
	var factor := sprite_height / height
	_sprite.scale = Vector2(factor, factor)
	# offset задаётся в пикселях кадра (до scale), поэтому берём половину высоты.
	_sprite.offset = Vector2(0.0, -height * 0.5)


## Запускает подходящую анимацию под текущее направление и состояние.
## Вызывайте по необходимости, например после смены SpriteFrames.
func refresh_animation() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if _frames_ref != _sprite.sprite_frames:
		_frames_ref = _sprite.sprite_frames
		_has_run_frames = _any_animation_with_prefix(run_prefix)

	var state: String
	match movement_state:
		&"run": state = run_prefix
		&"walk": state = walk_prefix
		_: state = idle_prefix

	var found := _resolve_animation(state)
	if found[0] == &"" and movement_state == &"run":
		# Нет run_* в этом направлении — бежим на анимациях ходьбы.
		found = _resolve_animation(walk_prefix)
	if found[0] == &"" and movement_state != &"idle":
		# Нет walk_* — довольствуемся idle.
		found = _resolve_animation(idle_prefix)
	if found[0] == &"":
		return

	var animation: StringName = found[0]
	var flip: bool = found[1]
	if animation != _current_animation or flip != _current_flip:
		_current_animation = animation
		_current_flip = flip
		_sprite.flip_h = flip
		_sprite.play(animation)

	if not speed_scales_animation:
		return
	if movement_state == &"idle":
		_sprite.speed_scale = 1.0
	else:
		var ratio := velocity.length() / maxf(walk_speed, 1.0)
		_sprite.speed_scale = clampf(ratio, animation_speed_min, animation_speed_max)


## Ищет анимацию для состояния: диагональ → ось → отражённая ось → idle-подобная.
## Возвращает [имя_анимации, нужно_ли_отразить_по_горизонтали].
func _resolve_animation(state: String) -> Array:
	var frames := _sprite.sprite_frames
	if frames == null:
		return [&"", false]

	if _diagonal != &"":
		var diagonal := StringName("%s_%s" % [state, _diagonal])
		if frames.has_animation(diagonal):
			return [diagonal, false]

	var candidates: Array[StringName] = [facing]
	match facing:
		&"left": candidates.append(&"right")
		&"right": candidates.append(&"left")
	candidates.append(&"down")
	candidates.append(&"up")

	for candidate in candidates:
		var animation := StringName("%s_%s" % [state, candidate])
		if frames.has_animation(animation):
			return [animation, facing == &"left" and candidate == &"right"]

	# Анимация без направления (idle, walk, run).
	if frames.has_animation(state):
		return [StringName(state), false]
	return [&"", false]


## Принудительно задать направление (down / up / left / right).
func set_facing(direction: StringName) -> void:
	if not _DIRECTIONS.has(direction):
		return
	facing = direction
	_diagonal = &""
	direction_changed.emit(facing)
	refresh_animation()


## Включить/выключить управление (например, на время диалога).
func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO
		_update_state(false)
		refresh_animation()
