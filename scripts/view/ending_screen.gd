class_name EndingScreen
extends Screen
## 判录：结案之后写成的一页，讲这桩案子从头到尾是怎么回事。文字由 scripts/record.gd 拼好。
## 漏掉的真凶，整段用墨盖着；想知道的，可以揭开来看。

const Record := preload("res://scripts/record.gd")
const LEFT := 400.0                ## 纸的左边和宽，高跟着字数走
const WIDE := 1360.0
const TEXT := 1090.0

var run
var sheet := Control.new()
var blots: Array = []              ## 盖着墨的段落：[墨, 字, 原文]
var peek: InkButton


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.93)
	var both: bool = run.named(1) and run.named(-1)
	Pal.plaque(stage, Record.title(run), Vector2(215, 470), 124, Pal.FROST if not both else (Pal.YANG_TEXT if Record.special(run).is_empty() else Pal.YIN))
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(sheet)
	Pal.label(sheet, "判录", Vector2(60, 22), 64, Pal.DISPLAY, Pal.PAPER_INK)
	Pal.label(sheet, run.doc.case.name, Vector2(210, 42), 32, Pal.HEAD, Pal.PAPER_INK)
	Hairline.rule(sheet, Vector2(60, 114), WIDE - 120, Color(Pal.PAPER_INK, 0.45))
	var y := 138.0
	var n := 0
	for p in Record.compose(run):
		y = _part(p, y, n * 0.28)
		if p.head == "判词" and run.closed(): y = _names(y - 8.0, n * 0.28)
		n += 1
	var tall := maxf(y + 40.0, 420.0)
	sheet.position = Vector2(LEFT, 486.0 - tall / 2)
	sheet.move_child(Pal.paper(sheet, Rect2(0, 0, WIDE, tall), 14.0), 0)
	Pal.label(stage, _trail(), Vector2(LEFT, 936), 22, Pal.UI, Pal.DIM, WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	var list: Array = [["再开一案" if run.closed() else "续查此案", func(): done.emit("again")], ["回到封面", func(): done.emit("title")]]
	if not blots.is_empty(): list.append(["揭开墨渍", reveal])
	for i in list.size():
		var b := Pal.button(stage, list[i][0], Rect2(LEFT + WIDE / 2 + (i - list.size() / 2.0) * 360.0 + 30, 984, 300, 64), list[i][1])
		if i == 2: peek = b
	await wait(n * 0.28 + 0.3)
	if run.named(1) or run.named(-1): _seal(both, tall)


## 一段：题头用行书，正文用宋体。返回下一段的起点
func _part(p: Dictionary, y: float, delay: float) -> float:
	var head := Pal.label(sheet, p.head, Vector2(60, y - 12), 46, Pal.DISPLAY, Pal.PAPER_INK)
	var l := Pal.label(sheet, p.text, Vector2(200, y), 25, Pal.SERIF, Pal.PAPER_INK, TEXT)
	l.add_theme_constant_override("line_spacing", 4)
	var tall := l.get_minimum_size().y
	_show(head, delay)
	if p.hidden:
		# 一个字都不先画出来，免得隔着墨认出是谁
		l.text = ""
		var b := Pal.ink(sheet, "swash", Rect2(90, y - 14, TEXT * 1.1, tall + 30), Color(Pal.INK, 0.94))
		_sweep(b, 0.45, delay)
		blots.append([b, l, p.text])
	else: _show(l, delay)
	return y + tall + 22.0


## 写下的两个名字。写错的，朱笔划去
func _names(y: float, delay: float) -> float:
	var x := 200.0
	for pol in [1, -1]:
		var who: String = run.picks[0 if pol > 0 else 1]
		var l := Pal.label(sheet, "%s　%s" % [VerdictScreen.ROLE[pol], run.people[who].name if who != "" else "未录"], Vector2(x, y), 28, Pal.HEAD, Pal.PAPER_INK if who != "" else Color(Pal.PAPER_INK, 0.5))
		_show(l, delay)
		if who != "" and not run.named(pol): _sweep(Pal.ink(sheet, "line", Rect2(x + 76, y + 12, l.get_minimum_size().x * 1.15, 18), Pal.SEAL), 0.3, delay + 0.5)
		x += 430.0
	return y + 62.0


func _show(c: Control, delay: float) -> void:
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.4).set_delay(delay)


func _sweep(t: TextureRect, time: float, delay: float) -> void:
	t.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	create_tween().tween_method(Pal.uniform.bind(t.material, "fill"), 0.0, 1.0, time).set_delay(delay)


## 朱砂“定”印。只判中一名，印只盖上半边
func _seal(both: bool, tall: float) -> void:
	var box := Control.new()
	box.position = Vector2(WIDE - 250, tall - 216)
	box.size = Vector2(176 if both else 88, 176)
	box.clip_contents = not both
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(box)
	Pal.ink(box, "seal_case", Rect2(0, 0, 176, 176), Color(Pal.SEAL, 0.92))
	shake(10.0)
	vfx("burst", sheet.position + box.position + Vector2(88, 88), 420, 0.0, Pal.YANG * 1.3, 0.5)


func reveal() -> void:
	peek.disabled = true
	for b in blots:
		b[1].text = b[2]
		_show(b[1], 0.2)
		create_tween().tween_property(b[0], "modulate:a", 0.0, 0.7)
	blots = []


func _trail() -> String:
	if run.over == "end_lost":
		var m := Words.find("maxims", "maxim_calm")
		return "要诀 · %s　%s" % [m.name, Words.plain(m.text)]
	return "本局行迹：%s　　真证 %d / %d" % ["　".join(run.path.map(func(x): return "阳门" if x > 0 else "阴门")), run.truth_list(true).size(), run.truth_list(false).size()]
