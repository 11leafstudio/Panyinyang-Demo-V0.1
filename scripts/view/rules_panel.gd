class_name RulesPanel
extends Screen
## 规则、探案与要诀。对决和勘案中随时能盖在上面翻看；序章打完时单独成一页，先看要诀。

var page := "rules"
var close_word := "返回对决"
var body := Control.new()
var tabs := {}


func build() -> void:
	z_index = 80
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.97)
	Hairline.corners(stage, Rect2(90, 120, 1740, 830), 40.0)
	stage.add_child(body)
	var x := 540
	for t in [["rules", "对决"], ["case", "探案"], ["maxims", "要诀"]]:
		tabs[t[0]] = Pal.button(stage, t[1], Rect2(x, 36, 240, 62), open.bind(t[0]))
		x += 300
	Pal.button(stage, close_word, Rect2(790, 976, 340, 64), func(): done.emit(null))
	open(page)


func open(p: String) -> void:
	page = p
	for k in tabs: tabs[k].mark(k == p)
	for c in body.get_children(): c.queue_free()
	match p:
		"rules": _rules()
		"case": _case()
		"maxims": _maxims()


func _rules() -> void:
	var y := 160.0
	for id in ["term_goal", "term_turn"]:
		_entry(id, Vector2(160, y), 130, 1400)
		y += 44.0
	for x in [["落定时的四种结果", 160.0, 770.0], ["心劫与失控", 1046.0, 720.0]]:
		Pal.label(body, x[0], Vector2(x[1], 268), 32, Pal.HEAD)
		var w := Pal.HEAD.get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 18
		Hairline.rule(body, Vector2(x[1] + w, 292), x[2] - w)
	y = 346.0
	for x in [["term_overturn", -6], ["term_taiji", 0], ["term_carry", -3], ["term_struck", 6]]:
		var g := TiltGauge.new()
		g.bare = true
		g.start = 2
		g.tilt = x[1]
		g.position = Vector2(140, y - 22)
		g.size = Vector2(276, 80)
		body.add_child(g)
		_entry(x[0], Vector2(438, y), 76, 484)
		y += 142.0
	y = 346.0
	for id in ["term_heart", "term_form", "term_yang", "term_yin", "term_spirit"]:
		_entry(id, Vector2(1046, y), 130, 590)
		y += 114.0


func _entry(id: String, at: Vector2, gap: float, width: float) -> void:
	var t := Words.find("terms", id)
	Pal.label(body, t.name, at + Vector2(0, -3), 26, Pal.HEAD, {"term_yang": Pal.YANG_TEXT, "term_yin": Pal.YIN}.get(id, Pal.FROST))
	Pal.rich(body, t.text, at + Vector2(gap, 0), 23, width)


## 探案：左边是怎么查，右边是查到的东西有什么用
func _case() -> void:
	for side in [["查证", 160.0, ["term_desk", "term_clue", "term_stamp", "term_wrong"]], ["定案", 1010.0, ["term_truth", "term_proof", "term_verdict", "term_casebook"]]]:
		Pal.label(body, side[0], Vector2(side[1], 156), 64, Pal.DISPLAY)
		Hairline.rule(body, Vector2(side[1] + 150, 202), 590)
		var y := 268.0
		for id in side[2]:
			var t := Words.find("terms", id)
			Pal.label(body, t.name, Vector2(side[1], y), 30, Pal.HEAD)
			Pal.rich(body, t.text, Vector2(side[1], y + 46), 24, 740)
			y += 78.0 + Words.rows(t.text, 24, 740) * 42.0


func _maxims() -> void:
	for part in [["对决要诀", 148.0], ["探案要诀", 606.0]]:
		Pal.label(body, part[0], Vector2(160, part[1]), 64, Pal.DISPLAY)
		Hairline.rule(body, Vector2(440, part[1] + 46), 1320)
		var i := 0
		for m in Words.list("maxims").filter(func(x): return x.part == part[0]):
			var at := Vector2(160 + (i % 2) * 830, part[1] + 106 + (i / 2) * 114)
			Pal.label(body, m.name, at, 30, Pal.HEAD)
			Pal.rich(body, m.text, at + Vector2(0, 48), 25, 760)
			i += 1
