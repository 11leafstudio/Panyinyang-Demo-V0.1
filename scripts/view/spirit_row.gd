class_name SpiritRow
extends Control
## 神识：实心是剩余的，空心是已经失去的。

var left := 0
var top := 0


static func make(parent: Node, pos: Vector2) -> SpiritRow:
	var r := SpiritRow.new()
	r.position = pos
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	Pal.rim(Pal.label(r, "神识", Vector2.ZERO, 25, Pal.BOLD))
	return r


func show_left(n: int, p_top: int) -> void:
	left = n
	top = p_top
	queue_redraw()


func _draw() -> void:
	for i in top:
		var c := Vector2(92 + i * 32, 18)
		draw_colored_polygon(_gem(c, 16.0), Pal.INK)
		draw_colored_polygon(_gem(c, 12.0), Pal.FROST if i < left else Color(Pal.DIM, 0.16))
		if i >= left: draw_polyline(_gem(c, 11.0) + PackedVector2Array([c + Vector2(0, -11)]), Pal.DIM, 2.0, true)


func _gem(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.84, 0), c + Vector2(0, r), c + Vector2(-r * 0.84, 0)])
