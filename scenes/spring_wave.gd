extends Node2D

signal spring_finished

const FIRST_RADIUS := 110.0
const SECOND_RADIUS := 340.0
const EDGE_MARGIN := 48.0
const LAYER_DURATIONS := [1.25, 1.5, 2.35]
const FOREST_BRUSH_TEXTURE := preload("res://assets/background/tree_40.png")

@onready var _level: Node2D = get_parent()
@onready var _ground: ColorRect = $"../Ground"
@onready var _backdrop: ColorRect = $"../Backdrop"
@onready var _wheel: Node2D = $"../SpinningWheel"
@onready var _snow: ColorRect = $"../Snow"
@onready var _ground_material: ShaderMaterial = _ground.material
@onready var _forest_material: ShaderMaterial = _backdrop.material

var _wave: Tween
var _radius := 0.0
var _final_radius := SECOND_RADIUS
var _completed_layers := 0


func _ready() -> void:
	_snow.color = _ground.color
	for material in [_ground_material, _forest_material]:
		material.set_shader_parameter(&"wave_origin", _wheel.global_position)
	_include_in_final_wave(_ground)
	_include_in_final_wave(_backdrop)
	for node in _level.find_children("Tree*", "TextureRect"):
		var tree := node as TextureRect
		tree.material = _forest_material
		# Синие мазки между ёлками оттаивают вместе с землёй.
		if tree.texture != FOREST_BRUSH_TEXTURE:
			var roots := tree.get_global_transform() * (tree.size * Vector2(0.5, 0.92))
			tree.set_instance_shader_parameter(
				&"root_distance", roots.distance_to(_wheel.global_position)
			)
		_include_in_final_wave(tree)


func _include_in_final_wave(item: Control) -> void:
	var transform_to_world := item.get_global_transform()
	for corner in [Vector2.ZERO, Vector2(item.size.x, 0.0), Vector2(0.0, item.size.y), item.size]:
		var corner_position: Vector2 = transform_to_world * corner
		var distance := _wheel.global_position.distance_to(corner_position)
		_final_radius = maxf(_final_radius, distance + EDGE_MARGIN)


func _on_spinning_layer_closed(layer_number: int) -> void:
	if layer_number <= _completed_layers or layer_number > LAYER_DURATIONS.size():
		return
	_completed_layers = layer_number
	if _wave and _wave.is_valid():
		_wave.kill()

	var radii := [FIRST_RADIUS, SECOND_RADIUS, _final_radius]
	var target: float = radii[layer_number - 1]
	var duration: float = LAYER_DURATIONS[layer_number - 1]
	_wave = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_wave.tween_method(_set_wave_radius.bind(_radius, target), _radius, target, duration)
	if layer_number == LAYER_DURATIONS.size():
		_wave.parallel().tween_property(self, "modulate:a", 1.0, 0.85).set_delay(0.45)
		_wave.parallel().tween_property(_snow, "modulate:a", 0.0, duration)
		_wave.tween_callback(_finish_wave)


func _finish_wave() -> void:
	_ground_material.set_shader_parameter(&"wave_finished", true)
	_forest_material.set_shader_parameter(&"wave_finished", true)
	_snow.hide()
	spring_finished.emit()


func _set_wave_radius(radius: float, start: float, target: float) -> void:
	_radius = radius
	var progress := inverse_lerp(start, target, radius)
	var highlight := smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.7, 1.0, progress))
	for material in [_ground_material, _forest_material]:
		material.set_shader_parameter(&"wave_radius", radius)
		material.set_shader_parameter(&"wave_highlight", highlight * 0.65)
