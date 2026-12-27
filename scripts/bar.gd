class_name Bar
extends Control
## A bar made of little blocks, like in old console games.

@export_range(0.0, 1.0, 0.01) var level := 1.0:
	set(value):
		level = value
		queue_redraw()
@export var color := Color(1.0, 0.72, 0.2)
@export_range(3, 30, 1) var blocks := 12


func _draw() -> void:
	var width := size.x / blocks
	for i in blocks:
		var is_full := level * blocks > i + 0.35
		draw_rect(Rect2(i * width, 0, width - 3.0, size.y), color if is_full else Color(0.1, 0.07, 0.03, 0.7))
