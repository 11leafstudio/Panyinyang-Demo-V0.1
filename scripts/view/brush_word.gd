class_name BrushWord
extends Control
## 一行行书，照笔顺一笔一笔写出来。字形和笔顺由 tools/art/strokes.py 算好，添了人要重跑一遍。
## 写到哪里都由 write(k) 给出：k 从 0 到 1；tip(k) 是那一刻笔尖在哪。空格只占半个字的地方。

const DATA := "res://assets/07_Ink_Kit/strokes.json"
const EM := 0.86                   ## 一格里，字占几成。和 strokes.py 里的一致

static var _all := {}

var px := 200.0
var wide := 0.0
var cells: Array = []              ## 每个字：{from, to 从第几成写到第几成, at 左上角, path 笔尖走的路, box 画它的那一块}


static func table() -> Dictionary:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _all


static func make(text: String, p_px: float, color: Color) -> BrushWord:
	var w := BrushWord.new()
	w.px = p_px
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := table()
	var side := p_px / EM
	var x := 0.0
	var all := 0.0
	for c in text:
		if c == " ":
			x += p_px * 0.5
			continue
		var d: Dictionary = t.chars[c]
		var r := ColorRect.new()
		r.size = Vector2(side, side)
		r.position = Vector2(x - (side - p_px) / 2, -side / 2)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var at := Vector2(int(d.at) % int(t.cols), int(d.at) / int(t.cols))
		var n := Vector2(t.cols, t.rows)
		r.material = Pal.shader("res://shaders/brush.gdshader", {"strokes": Pal.kit("strokes"), "cell": Vector4(at.x / n.x, at.y / n.y, 1.0 / n.x, 1.0 / n.y), "ink": color, "now": 0.0})
		w.add_child(r)
		w.cells.append({"from": all, "to": all + d.long, "at": r.position, "path": d.path, "box": r})
		all += d.long + 0.5                            # 挪到下一个字，也要一点工夫
		x += p_px * 0.94
	all -= 0.5
	for c in w.cells:
		c.from /= all
		c.to /= all
	w.wide = x - p_px * 0.94 + p_px
	return w


## wet 是最近写下的多少成还没干
func write(k: float, wet := 0.0) -> void:
	for c in cells:
		c.box.material.set_shader_parameter("now", clampf((k - c.from) / (c.to - c.from), 0.0, 1.0))
		c.box.material.set_shader_parameter("wet", wet / (c.to - c.from))


func tip(k: float) -> Vector2:
	var was: Dictionary = cells[0]
	for c in cells:
		if k < c.from: return _on(was, 1.0).lerp(_on(c, 0.0), smoothstep(was.to, c.from, k))
		if k <= c.to: return _on(c, (k - c.from) / (c.to - c.from))
		was = c
	return _on(was, 1.0)


## 最后一笔从第几成起
func last() -> float:
	var c: Dictionary = cells[-1]
	return lerpf(c.from, c.to, c.path[-4][0] if c.path.size() > 3 else 0.0)


func _on(c: Dictionary, k: float) -> Vector2:
	var side := px / EM
	var p: Array = c.path
	for i in range(1, p.size()):
		if k <= p[i][0]:
			var s: float = clampf((k - p[i - 1][0]) / maxf(p[i][0] - p[i - 1][0], 0.0001), 0.0, 1.0)
			return c.at + Vector2(lerpf(p[i - 1][1], p[i][1], s), lerpf(p[i - 1][2], p[i][2], s)) * side
	return c.at + Vector2(p[-1][1], p[-1][2]) * side
