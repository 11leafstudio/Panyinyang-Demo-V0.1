class_name Hairline
extends Control
## 细线：角标、分隔线、卦爻。赛博的那一半，只用一两个像素宽。

var color := Color(Pal.DIM, 0.5)
var arm := 0.0                      ## 大于 0 画四个角标
var gua := -1                       ## 0 到 7 画一个卦：从下往上，1 是阳爻
var dot := false                    ## 连线的端点：一圈一点


## 一条分隔线，末端带个小环
static func rule(parent: Node, from: Vector2, length: float, c := Color(Pal.DIM, 0.5)) -> Hairline:
	return _make(parent, Rect2(from, Vector2(length, 0)), c)


static func corners(parent: Node, rect: Rect2, p_arm := 26.0, c := Color(Pal.DIM, 0.5)) -> Hairline:
	var h := _make(parent, rect, c)
	h.arm = p_arm
	return h


static func trigram(parent: Node, rect: Rect2, bits: int, c := Color(Pal.DIM, 0.7)) -> Hairline:
	var h := _make(parent, rect, c)
	h.gua = bits
	return h


static func pin(parent: Node, at: Vector2, c := Color(Pal.FROST, 0.9)) -> Hairline:
	var h := _make(parent, Rect2(at, Vector2.ZERO), c)
	h.dot = true
	return h


static func _make(parent: Node, rect: Rect2, c: Color) -> Hairline:
	var h := Hairline.new()
	h.position = rect.position
	h.size = rect.size
	h.color = c
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


func _draw() -> void:
	if dot:
		draw_circle(Vector2.ZERO, 11.0, Pal.INK)
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 28, color, 2.0, true)
		draw_circle(Vector2.ZERO, 3.5, color)
		return
	if gua >= 0: return draw_gua(self, Rect2(Vector2.ZERO, size), gua, color)
	if arm > 0.0: return draw_corners(self, Rect2(Vector2.ZERO, size), arm, color)
	draw_line(Vector2.ZERO, Vector2(size.x - 7, 0), color, 1.5, true)
	draw_arc(Vector2(size.x - 4, 0), 3.0, 0.0, TAU, 12, color, 1.5, true)


static func draw_corners(on: CanvasItem, r: Rect2, p_arm: float, c: Color, w := 1.5) -> void:
	for x in [0, 1]:
		for y in [0, 1]:
			var at := r.position + Vector2(r.size.x * x, r.size.y * y)
			var s := Vector2(1 - 2 * x, 1 - 2 * y)
			on.draw_polyline([at + Vector2(p_arm * s.x, 0), at, at + Vector2(0, p_arm * s.y)], c, w, true)


static func draw_gua(on: CanvasItem, r: Rect2, bits: int, c: Color) -> void:
	var h := r.size.y / 5.0
	for i in 3:
		var y := r.end.y - h - i * 2.0 * h
		if bits >> i & 1: on.draw_rect(Rect2(r.position.x, y, r.size.x, h), c)
		else:
			for x in [0.0, 0.58]: on.draw_rect(Rect2(r.position.x + r.size.x * x, y, r.size.x * 0.42, h), c)
