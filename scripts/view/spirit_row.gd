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
		var g := _gem(Vector2(92 + i * 32, 18), 12.0)
		if i < left: draw_colored_polygon(g, Pal.FROST)
		else: draw_polyline(g + PackedVector2Array([g[0]]), Color(Pal.DIM, 0.8), 1.5, true)


func _gem(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.72, 0), c + Vector2(0, r), c + Vector2(-r * 0.72, 0)])
