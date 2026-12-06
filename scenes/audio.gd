class_name GameAudio
extends Node2D
## Звук игры: шаги по снегу, фоновый ветер, случайное пение птиц, шорох
## листвы, подбор дерева, нить и готовый слой ковра.
##
## Узел лежит в сцене уровня (группа "audio"). Остальные скрипты находят его
## через get_tree().get_first_node_in_group(&"audio") и вызывают публичные
## методы; если узла нет, звук просто не играет.
##
## Все файлы в assets/audio/ — заглушки, сгенерированные
## tools/generate_placeholder_sounds.py. Меняйте их на свои, сохраняя имена.

const STEP_PATHS := [
	"res://assets/audio/footstep_snow_1.wav",
	"res://assets/audio/footstep_snow_2.wav",
	"res://assets/audio/footstep_snow_3.wav",
	"res://assets/audio/footstep_snow_4.wav",
	"res://assets/audio/snow_step.wav",
]
const WIND_PATH := "res://assets/audio/ambient_wind.wav"
const RUSTLE_PATH := "res://assets/audio/leaf_rustle.wav"
const LOG_PATH := "res://assets/audio/log_pickup.wav"
const THREAD_PATH := "res://assets/audio/thread_pull.wav"
const LAYER_PATH := "res://assets/audio/layer_c.wav"
## Варианты пения птиц. Свои файлы положите в assets/audio/ с этими именами
## (можно оставить только часть — несуществующие просто пропускаются).
const BIRD_PATHS := [
	"res://assets/audio/birds_singing.mp3",
	"res://assets/audio/bird_1.wav",
	"res://assets/audio/bird_2.wav",
	"res://assets/audio/bird_3.wav",
]

@export_group("Шаги")
## Через сколько пикселей пути звучит шаг при ходьбе.
@export var walk_stride := 40.0
## Через сколько пикселей пути звучит шаг при беге.
@export var run_stride := 34.0
@export var step_volume_db := -10.0
## Разброс высоты тона шагов, чтобы они не повторялись один в один.
@export_range(0.0, 0.5, 0.01) var step_pitch_spread := 0.09

@export_group("Фон")
@export var wind_volume_db := -20.0
## Птицы поют редко и тихо, поверх ветра. Включаются, когда готовы все слои.
@export var bird_volume_db := -18.0
## Минимальная и максимальная пауза между случайным пением (секунды).
@export var bird_min_interval := 8.0
@export var bird_max_interval := 22.0
## Пауза перед первой песней после завершения ковра (секунды).
@export var bird_first_delay_min := 2.0
@export var bird_first_delay_max := 5.0

@export_group("Эффекты")
@export var rustle_volume_db := -6.0
@export var log_volume_db := -5.0
@export var thread_volume_db := -10.0
@export var layer_volume_db := -4.0

const ONE_SHOT_VOICES := 4

var _player: Node2D
var _step_streams: Array[AudioStream] = []
var _rustle_stream: AudioStream
var _log_stream: AudioStream
var _layer_stream: AudioStream
var _bird_streams: Array[AudioStream] = []
var _birds: AudioStreamPlayer
var _bird_timer := 0.0
## Птицы молчат, пока ковёр не готов целиком.
var _birds_unlocked := false
var _step_players: Array[AudioStreamPlayer] = []
var _one_shots: Array[AudioStreamPlayer] = []
var _one_shot_index := 0
var _ambient: AudioStreamPlayer
var _thread: AudioStreamPlayer
var _thread_active := false
var _thread_tween: Tween
var _step_distance := 0.0
var _next_voice := 0


func _ready() -> void:
	add_to_group(&"audio")
	_load_streams()
	_create_players()
	_start_ambient()
	_start_birds()
	_find_player()


func _exit_tree() -> void:
	_stop_all()


func _notification(what: int) -> void:
	# Крестик окна: гасим звук до выхода из процесса.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_stop_all()


## Останавливает все звуки. Вызывается при выходе из игры.
func shutdown() -> void:
	_stop_all()


func _stop_all() -> void:
	for player in _step_players + _one_shots:
		player.stop()
		player.stream = null
	if _thread:
		_thread.stop()
		_thread.stream = null
	if _ambient:
		_ambient.stop()
		_ambient.stream = null
	if _birds:
		_birds.stop()
		_birds.stream = null


func _load_streams() -> void:
	for path in STEP_PATHS:
		var stream := load(path) as AudioStream
		if stream:
			_step_streams.append(stream)
	_rustle_stream = load(RUSTLE_PATH)
	_log_stream = load(LOG_PATH)
	_layer_stream = load(LAYER_PATH)
	for path in BIRD_PATHS:
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				_bird_streams.append(stream)


## Зацикленные заглушки: включаем петлю в коде, чтобы она работала
## независимо от настроек импорта.
func _as_loop(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream


func _create_players() -> void:
	# Несколько голосов на шаги: предыдущий шаг не обрывается следующим.
	for _index in 3:
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_step_players.append(player)

	for _index in ONE_SHOT_VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_one_shots.append(player)

	_thread = AudioStreamPlayer.new()
	_thread.bus = &"Master"
	_thread.stream = _as_loop(load(THREAD_PATH))
	_thread.volume_db = -60.0
	add_child(_thread)

	_birds = AudioStreamPlayer.new()
	_birds.bus = &"Master"
	_birds.volume_db = bird_volume_db
	add_child(_birds)


func _start_ambient() -> void:
	var stream := _as_loop(load(WIND_PATH))
	if stream == null:
		return
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = stream
	_ambient.volume_db = wind_volume_db
	# Ветер слышен и в главном меню, поэтому работает во время паузы.
	_ambient.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ambient)
	_ambient.play()


## Птицы пока молчат: включатся после завершения всех слоёв ковра.
func _start_birds() -> void:
	_birds_unlocked = false
	_bird_timer = _roll_bird_delay()


## Разрешить пение птиц — вызывается, когда готовы все слои ковра.
func unlock_birds() -> void:
	if _birds_unlocked:
		return
	_birds_unlocked = true
	_bird_timer = randf_range(
		minf(bird_first_delay_min, bird_first_delay_max),
		maxf(bird_first_delay_min, bird_first_delay_max)
	)


func _roll_bird_delay() -> float:
	var low := minf(bird_min_interval, bird_max_interval)
	var high := maxf(bird_min_interval, bird_max_interval)
	return randf_range(low, high)


func _process(delta: float) -> void:
	if _birds == null or _bird_streams.is_empty() or not _birds_unlocked:
		return
	# Пауза считается только между песнями, а не поверх звучащей.
	if _birds.playing:
		return
	_bird_timer -= delta
	if _bird_timer > 0.0:
		return
	_bird_timer = _roll_bird_delay()
	play_birds()


## Спеть птицу. Можно вызвать вручную.
func play_birds() -> void:
	if _birds == null or _bird_streams.is_empty() or not _birds_unlocked:
		return
	_birds.stream = _bird_streams[randi() % _bird_streams.size()]
	_birds.volume_db = bird_volume_db + randf_range(-2.0, 2.0)
	_birds.pitch_scale = randf_range(0.94, 1.06)
	_birds.play()


func _find_player() -> void:
	var nodes := get_tree().get_nodes_in_group(&"player")
	if nodes.is_empty():
		return
	_player = nodes[0] as Node2D
	if _player and _player.has_signal(&"movement_state_changed"):
		_player.movement_state_changed.connect(_on_player_state_changed)


func _on_player_state_changed(state: StringName) -> void:
	if state == &"idle":
		_step_distance = 0.0
	else:
		# Первый шаг — почти сразу после начала движения.
		_step_distance = _stride() * 0.55


func _stride() -> float:
	if _player and _player.get(&"movement_state") == &"run":
		return run_stride
	return walk_stride


func _physics_process(delta: float) -> void:
	if _player == null:
		_find_player()
		return
	var speed: float = _player.velocity.length() if _player is CharacterBody2D else 0.0
	var moving: bool = _player.get(&"movement_state") != &"idle" and speed > 1.0
	if not moving:
		_step_distance = 0.0
		return
	_step_distance += speed * delta
	var stride := _stride()
	if _step_distance < stride:
		return
	_step_distance = fmod(_step_distance, stride)
	_play_step()


func _play_step() -> void:
	if _step_streams.is_empty():
		return
	var player := _step_players[_next_voice % _step_players.size()]
	_next_voice += 1
	player.stream = _step_streams[randi() % _step_streams.size()]
	player.pitch_scale = 1.0 + randf_range(-step_pitch_spread, step_pitch_spread)
	player.volume_db = step_volume_db + randf_range(-1.5, 1.5)
	player.play()


## Шорох листвы — например, когда кролик убегает.
func play_leaf_rustle() -> void:
	_play_one_shot(_rustle_stream, rustle_volume_db)


## Стук дерева — когда игрок подбирает полено.
func play_log_pickup() -> void:
	_play_one_shot(_log_stream, log_volume_db)


## Слой ковра готов — мягкий перезвон в прялке.
func play_layer_complete() -> void:
	_play_one_shot(_layer_stream, layer_volume_db)


func _play_one_shot(stream: AudioStream, volume_db: float) -> void:
	if stream == null or _one_shots.is_empty():
		return
	var player := _one_shots[_one_shot_index % _one_shots.size()]
	_one_shot_index += 1
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()


## Включить/выключить зацикленный звук натягиваемой нити (игла в прялке).
func set_thread_pulling(active: bool) -> void:
	if _thread == null or active == _thread_active:
		return
	_thread_active = active
	if active:
		if not _thread.playing:
			_thread.volume_db = -60.0
			_thread.play()
		_fade_thread(thread_volume_db, 0.06)
	else:
		_fade_thread(-60.0, 0.1, true)


func _fade_thread(target_db: float, duration: float, stop_after := false) -> void:
	if _thread_tween and _thread_tween.is_valid():
		_thread_tween.kill()
	_thread_tween = create_tween()
	_thread_tween.tween_property(_thread, "volume_db", target_db, duration)
	if stop_after:
		_thread_tween.tween_callback(_thread.stop)
