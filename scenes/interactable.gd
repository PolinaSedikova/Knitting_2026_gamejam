class_name Interactable
extends StaticBody2D
## Предмет, с которым можно взаимодействовать по клавише E рядом.
##
## kind = "phrase" — внизу экрана появляется фраза.
## kind = "window" — открывается окно, закрывается по Escape.
## kind = "spinning" — открывается поле прялки.
## kind = "disappear" — предмет убирается с карты.

@export_enum("phrase", "window", "spinning", "disappear") var kind := "phrase"
@export_multiline var text := "Привет!"
@export var phrase_seconds := 3.0
@export var interaction_radius := 48.0
@export var ui_path: NodePath = ^"../InteractionUI"

var _ui: InteractionUI


func _ready() -> void:
	_ui = get_node_or_null(ui_path) as InteractionUI


func _process(_delta: float) -> void:
	if _ui == null:
		return
	if _ui.is_window_open():
		return
	if not Input.is_action_just_pressed(&"interact"):
		return
	var player := _find_player()
	if player and _is_player_near(player) and _is_closest_to_player(player):
		_activate(player)


func _find_player() -> Node2D:
	var nodes := get_tree().get_nodes_in_group(&"player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node2D


func _is_player_near(player: Node2D) -> bool:
	return global_position.distance_to(player.global_position) <= interaction_radius


## Если рядом несколько предметов — срабатывает ближайший.
func _is_closest_to_player(player: Node2D) -> bool:
	var best: Node2D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"interactable"):
		var other := node as Node2D
		if other == null or not other.is_inside_tree():
			continue
		var distance := other.global_position.distance_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best == self


func _activate(player: Node2D) -> void:
	match kind:
		"window", "spinning":
			_ui.show_window(text, player, kind == "spinning")
		"disappear":
			queue_free()
		_:
			_ui.show_phrase(text, phrase_seconds)
