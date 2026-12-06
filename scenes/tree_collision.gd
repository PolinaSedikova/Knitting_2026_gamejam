class_name TreeCollision
extends Node2D
## Коллизии ёлок: невидимые статические тела у основания стволов.
##
## Деревья в уровне — это TextureRect'ы с картинками, нарисованными с прозрачными
## полями. Скрипт кладёт прямоугольник у основания каждого дерева, чтобы игрок
## не проходил сквозь ствол. Размеры взяты из реальных пропорций картинок
## (низ и ширина непрозрачной области), поэтому коллизия совпадает с картинкой.
##
## Узел лежит в корне уровня и сам находит деревья у родителя.

## Только текстуры деревьев, без мазков леса и снега.
## Значения: (низ картинки, ширина основания, центр основания) в долях от размера.
const SHAPES := {
	"tree_1.png": Vector3(0.9550, 0.6310, 0.5120),
	"tree_2.png": Vector3(0.9370, 0.6360, 0.5505),
	"tree_3.png": Vector3(0.9540, 0.4900, 0.5125),
	"tree_5.png": Vector3(0.9000, 0.0340, 0.4625),
	"tree_6.png": Vector3(0.9620, 0.5820, 0.4905),
}

## Минимальная ширина ствола в пикселях — тонкие ёлочки тоже должны мешать.
@export var min_width := 10.0
## Максимальная ширина ствола: у больших фоновых ёлок задеваем только ствол,
## а не всю крону, иначе игрок застревает посреди поля.
@export var max_width := 26.0
## Высота коллайдера — доля от высоты картинки.
@export var height_ratio := 0.06
@export var min_height := 10.0
@export var max_height := 18.0

## Игровая зона: деревья за стенами коллизий не получают.
@export var play_rect := Rect2(-440.0, -730.0, 860.0, 910.0)
## Запас вокруг зоны, чтобы деревья у самых стен тоже перекрывали проход.
@export var play_margin := 40.0


func _ready() -> void:
	add_to_group(&"tree_collision")
	_build()


## Пересобрать коллизии (например, если деревья добавили в рантайме).
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()


func _build() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var bounds := play_rect.grow(play_margin)
	for node in parent.find_children("Tree*", "TextureRect", true, false):
		var tree := node as TextureRect
		if tree.texture == null:
			continue
		var texture_name := tree.texture.resource_path.get_file()
		if not SHAPES.has(texture_name):
			continue
		_add_shape(tree, SHAPES[texture_name], bounds)


func _add_shape(tree: TextureRect, shape: Vector3, bounds: Rect2) -> void:
	var tex_size := tree.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	# KEEP_ASPECT_CENTERED: картинка вписывается целиком в рамку и центрируется.
	var image_size := tex_size * minf(tree.size.x / tex_size.x, tree.size.y / tex_size.y)
	var tree_transform := global_transform.affine_inverse() * tree.get_global_transform()
	var base_offset := (Vector2(shape.z, shape.x) - Vector2(0.5, 0.5)) * image_size
	var bottom := tree_transform * (tree.size * 0.5 + base_offset)
	if not bounds.has_point(bottom):
		return

	var tree_scale := tree_transform.get_scale().abs()
	var width := clampf(image_size.x * shape.y * tree_scale.x, min_width, max_width)
	var height := clampf(image_size.y * height_ratio * tree_scale.y, min_height, max_height)

	var body := StaticBody2D.new()
	body.name = "TreeBody_%s" % tree.name
	body.position = bottom
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(width, height)
	collision.shape = rectangle
	# Ставим коллайдер так, чтобы он чуть выступал над точкой основания.
	collision.position = Vector2(0.0, -height * 0.4)
	body.add_child(collision)
