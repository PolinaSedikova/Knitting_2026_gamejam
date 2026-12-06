class_name SpinningBoard
extends Control

signal close_requested
signal layer_completed(layer_number: int)

const LAYERS := [
	[Vector2(210, 150), Vector2(328, 132), Vector2(510, 128), Vector2(320, 290), Vector2(612, 266)],
	[Vector2(175, 240), Vector2(290, 155), Vector2(428, 260), Vector2(548, 152), Vector2(630, 304)],
	[Vector2(145, 157), Vector2(258, 274), Vector2(363, 135), Vector2(435, 318), Vector2(540, 205), Vector2(672, 147)],
]
const NAIL_RADIUS := 13.0
const WRAP_RADIUS := NAIL_RADIUS + 2.0
const WRAP_SEGMENTS := 48
const SPOOL_OUTLET := Vector2(734, 240)
const NEEDLE_START := Vector2(554, 328)
const NEEDLE_LENGTH := 34.0
const GRAVITY := 900.0
const MAX_POSE_STEP := 2.0
const BOARD_MARGIN := Vector2(26, 64)
const BOARD_END_MARGIN := Vector2(26, 50)
const THREAD_COLOR := Color(0.64, 0.18, 0.24)

var _layer_index := 0
var _layer_finished := false
var _message_time := 0.0
var _tip := NEEDLE_START
var _eye := NEEDLE_START + Vector2.DOWN * NEEDLE_LENGTH
var _tip_velocity := Vector2.ZERO
var _needle_angle := 0.0
var _angular_velocity := 0.0
var _thread := PackedVector2Array()
var _nails := PackedVector2Array()
var _nail_rims: Array[PackedVector2Array] = []
var _lit_nails: Array[bool] = []
var _thread_sound_on := false

@onready var _title: Label = $Title
@onready var _hint: Label = $Hint
@onready var _controls_hint: String = _hint.text


func _ready() -> void:
	_load_layer()


func _notification(what: int) -> void:
	# Окно закрыли посреди натяжения — глушим звук.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_set_thread_sound(false)


func prepare_layer() -> bool:
	if not _layer_finished:
		return true
	if _layer_index + 1 == LAYERS.size():
		return false
	_layer_index += 1
	_load_layer()
	return true


func _load_layer() -> void:
	_layer_finished = false
	_message_time = 0.0
	_tip = NEEDLE_START
	_eye = _tip + Vector2.DOWN * NEEDLE_LENGTH
	_tip_velocity = Vector2.ZERO
	_needle_angle = 0.0
	_angular_velocity = 0.0
	_thread = PackedVector2Array([SPOOL_OUTLET, _eye])
	_nails = PackedVector2Array(LAYERS[_layer_index])
	_lit_nails.resize(_nails.size())
	_lit_nails.fill(false)
	_nail_rims.clear()
	for nail in _nails:
		var rim := PackedVector2Array()
		for index in range(WRAP_SEGMENTS):
			var angle := TAU * index / WRAP_SEGMENTS
			rim.append(nail + Vector2.from_angle(angle) * WRAP_RADIUS)
		_nail_rims.append(rim)
	_title.text = "Прялка — слой %d из %d" % [_layer_index + 1, LAYERS.size()]
	_hint.text = _controls_hint
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		_set_thread_sound(false)
		return
	if _layer_finished:
		_set_thread_sound(false)
		_message_time -= delta
		if _message_time <= 0.0:
			close_requested.emit()
		return
	var previous_tip := _tip
	var previous_eye := _eye
	var motion := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") * 250.0 * delta
	# Проверяем обе оси отдельно, чтобы игла могла скользить вдоль гвоздя.
	_move_needle(Vector2(motion.x, 0))
	_move_needle(Vector2(0, motion.y))
	_swing_needle((_tip - previous_tip) / delta, delta)
	# Звук тянущейся нити, пока игрок ведёт иглу.
	_set_thread_sound(not motion.is_zero_approx())
	if _tip != previous_tip or _eye != previous_eye:
		_update_lit_nails()
		queue_redraw()


## Включает/выключает зацикленный звук натягиваемой нити.
func _set_thread_sound(active: bool) -> void:
	if active == _thread_sound_on:
		return
	_thread_sound_on = active
	var audio := get_tree().get_first_node_in_group(&"audio")
	if audio and audio.has_method(&"set_thread_pulling"):
		audio.set_thread_pulling(active)


func _update_lit_nails() -> void:
	var all_lit := true
	for index in range(_nails.size()):
		var nail := _nails[index]
		var touching := false
		for segment in range(1, _thread.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(nail, _thread[segment - 1], _thread[segment])
			if nail.distance_to(nearest) <= WRAP_RADIUS + 0.01:
				touching = true
				break
		_lit_nails[index] = touching
		all_lit = all_lit and touching
	if all_lit:
		_layer_finished = true
		_message_time = 2.5
		if _layer_index + 1 < LAYERS.size():
			_hint.text = "Слой готов! Можно приступать к следующему слою."
		else:
			_hint.text = "Все слои готовы!"
			# Ковёр готов целиком — теперь можно петь птицам.
			_unlock_birds()
		_play_layer_sound()
		layer_completed.emit(_layer_index + 1)


## Последний слой готов — будим птиц.
func _unlock_birds() -> void:
	var audio := get_tree().get_first_node_in_group(&"audio")
	if audio and audio.has_method(&"unlock_birds"):
		audio.unlock_birds()


## Звук готового слоя ковра.
func _play_layer_sound() -> void:
	var audio := get_tree().get_first_node_in_group(&"audio")
	if audio and audio.has_method(&"play_layer_complete"):
		audio.play_layer_complete()


func _move_needle(motion: Vector2) -> void:
	var eye_offset := _eye - _tip
	var lower := BOARD_MARGIN - eye_offset.min(Vector2.ZERO)
	var upper := size - BOARD_END_MARGIN - eye_offset.max(Vector2.ZERO)
	var travel := (_tip + motion).clamp(lower, upper) - _tip
	if travel.is_zero_approx():
		return
	var steps := ceili(travel.length() / MAX_POSE_STEP)
	var step := travel / steps
	for _index in range(steps):
		if not _try_needle_pose(_tip + step, _needle_angle):
			break


func _swing_needle(tip_velocity: Vector2, delta: float) -> void:
	# Ушко качается как маятник: ускорение кончика отклоняет его по инерции.
	var tangent := Vector2(-cos(_needle_angle), -sin(_needle_angle))
	var impulse := Vector2.DOWN * GRAVITY * delta - (tip_velocity - _tip_velocity) * 0.8
	_tip_velocity = tip_velocity
	_angular_velocity += impulse.dot(tangent) / NEEDLE_LENGTH
	_angular_velocity = clampf(_angular_velocity * exp(-2.2 * delta), -11.0, 11.0)
	var turn := _angular_velocity * delta
	if is_zero_approx(turn):
		return
	var steps := ceili(absf(turn) * NEEDLE_LENGTH / MAX_POSE_STEP)
	var step := turn / steps
	for _index in range(steps):
		if not _try_needle_pose(_tip, _needle_angle + step):
			_angular_velocity *= -0.2
			break


func _try_needle_pose(next_tip: Vector2, next_angle: float) -> bool:
	var next_eye := next_tip + Vector2.DOWN.rotated(next_angle) * NEEDLE_LENGTH
	if not next_eye.is_equal_approx(next_eye.clamp(BOARD_MARGIN, size - BOARD_END_MARGIN)):
		return false
	for nail in _nails:
		var shaft := Geometry2D.get_closest_point_to_segment(nail, next_tip, next_eye)
		var eye_path := Geometry2D.get_closest_point_to_segment(nail, _eye, next_eye)
		if nail.distance_to(shaft) < NAIL_RADIUS + 5.0 or nail.distance_to(eye_path) < WRAP_RADIUS:
			return false
	_tip = next_tip
	_needle_angle = next_angle
	if next_eye != _eye:
		_eye = next_eye
		_thread.append(_eye)
		_tighten_thread()
	return true


func _tighten_thread() -> void:
	for index in range(_thread.size() - 2, 0, -1):
		var bend := _thread[index]
		var rim_points := _route_corner(_thread[index - 1], bend, _thread[index + 1])
		if rim_points.size() == 1 and rim_points[0] == bend:
			break
		_thread.remove_at(index)
		for offset in range(rim_points.size()):
			_thread.insert(index + offset, rim_points[offset])


func _route_corner(start: Vector2, bend: Vector2, end: Vector2) -> PackedVector2Array:
	var area := (bend - start).cross(end - start)
	if is_zero_approx(area):
		return PackedVector2Array()
	var orientation := signf(area)
	var points := PackedVector2Array([start, end])
	for index in range(_nails.size()):
		var nail := _nails[index]
		var nearest := Geometry2D.get_closest_point_to_segment(nail, start, end)
		var crosses_rim := nail.distance_to(nearest) < WRAP_RADIUS - 0.001
		if not crosses_rim and not _inside_corner(nail, start, bend, end, orientation):
			continue
		for point in _nail_rims[index]:
			if _inside_corner(point, start, bend, end, orientation):
				points.append(point)
	if points.size() == 2:
		return PackedVector2Array()

	# У оболочки одна сторона — прямая start–end. Идём по другой,
	# вдоль контура гвоздя, со стороны, на которой уже лежит нить.
	var hull := Geometry2D.convex_hull(points)
	var count := hull.size() - 1
	var start_index := hull.find(start)
	var end_index := hull.find(end)
	var direction := -1 if (start_index + 1) % count == end_index else 1
	var route := PackedVector2Array()
	var cursor := posmod(start_index + direction, count)
	while cursor != end_index:
		route.append(hull[cursor])
		cursor = posmod(cursor + direction, count)
	return route


func _inside_corner(point: Vector2, start: Vector2, bend: Vector2, end: Vector2, orientation: float) -> bool:
	var first_side := (bend - start).cross(point - start) * orientation
	var second_side := (end - bend).cross(point - bend) * orientation
	var closing_side := (start - end).cross(point - end) * orientation
	return first_side >= -0.001 and second_side >= -0.001 and closing_side > 0.001


func _draw() -> void:
	draw_polyline(_thread, THREAD_COLOR, 3.0, true)

	for index in range(_nails.size()):
		var nail := _nails[index]
		var lit := _lit_nails[index]
		if lit:
			draw_circle(nail, NAIL_RADIUS + 5.0, Color(1.0, 0.76, 0.25, 0.45), true, -1.0, true)
		var head_color := Color(1.0, 0.77, 0.24) if lit else Color(0.48, 0.49, 0.51)
		draw_circle(nail, NAIL_RADIUS, Color(0.25, 0.24, 0.24), true, -1.0, true)
		draw_circle(nail, NAIL_RADIUS - 3.0, head_color, true, -1.0, true)
		draw_circle(nail + Vector2(-3, -4), 3.0, Color(0.76, 0.78, 0.80), true, -1.0, true)

	var steel := Color(0.38, 0.42, 0.48)
	var axis := (_eye - _tip).normalized()
	var shaft_end := _eye - axis * 4.0
	var half_width := axis.orthogonal() * 3.0
	draw_colored_polygon(PackedVector2Array([_tip, shaft_end + half_width, shaft_end - half_width]), steel)
	draw_circle(_eye, 4.0, steel, false, 2.0, true)
