class_name EndingScreen
extends Screen
## 判录：结案之后写成的一页，讲这桩案子从头到尾是怎么回事。文字由 scripts/record.gd 拼好。
## 漏掉的真凶，整段用墨盖着，不给线索。他若在后案落网，前案这一页再翻出来，墨渍褪开，补全那一段。
## 终卷写的是玩家自己：全文写完，亲手署了名，落款才是今日。

const Record := preload("res://scripts/record.gd")
const LEFT := 400.0                ## 纸的左边和宽，高跟着字数走
const WIDE := 1360.0
const TEXT := 1090.0

var run
var file                           ## 写的是哪桩案子。不写就是刚办完的这一桩
var sheet := Control.new()
var pen: InkButton                 ## 终卷的「署名」


func build() -> void:
	if file == null: file = run.file
	var own: bool = file.same() and file.closed()              # 终卷
	backdrop(load("res://assets/03_Stages_and_Scenes/stage_mirror.webp" if own else "res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.8 if own else 0.93)
	var both: bool = file.solved(1) and file.solved(-1)
	var title := Pal.plaque(stage, "自审" if own else Record.title(file), Vector2(215, 470), 124, Pal.FROST if not both or own else (Pal.YANG_TEXT if Record.special(file).is_empty() else Pal.YIN))
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(sheet)
	Pal.label(sheet, "判录", Vector2(60, 22), 64, Pal.DISPLAY, Pal.PAPER_INK)
	Pal.label(sheet, file.doc.case.name, Vector2(210, 42), 32, Pal.HEAD, Pal.PAPER_INK)
	Hairline.rule(sheet, Vector2(60, 114), WIDE - 120, Color(Pal.PAPER_INK, 0.45))
	var dead := Victim.of(file.doc)
	if not dead.is_empty(): Victim.put(sheet, dead, Rect2(WIDE - 200, -36, 140, 140))      # 像别在案卷上的照片，探出纸边
	var y := 138.0
	var n := 0
	var parts: Array = Record.compose(file)
	var fresh: int = main.file_away(parts)
	var tail: Dictionary = parts.pop_back() if own else {}     # 终卷的余墨，署了名才写得出来
	for p in parts:
		y = _part(p, y, n * 0.28)
		if p.head == "判词" and file.closed(): y = _names(y - 8.0, n * 0.28)
		n += 1
	var tall := maxf(y + (98.0 if own else 40.0), 420.0)
	sheet.position = Vector2(LEFT, 486.0 - tall / 2)
	sheet.move_child(Pal.paper(sheet, Rect2(0, 0, WIDE, tall), 14.0), 0)
	if own:
		await _sign(title, tail, y, tall, n * 0.28)
		return
	if not main.news.is_empty() and file == run.file:
		for i in main.news.size(): Pal.label(stage, main.news[i], Vector2(LEFT, 932 - (main.news.size() - 1 - i) * 36), 26, Pal.HEAD, Pal.YANG_TEXT, WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	else: Pal.label(stage, _trail(), Vector2(LEFT, 936), 22, Pal.UI, Pal.DIM, WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	var list: Array = [["再开一卷" if file.closed() else "续查此案", "again"], ["返回试案" if main.aside else "回到封面", "title"]]
	if file == run.past: list = [["再看后案", ""]]
	elif run.over == "": list = [["续办后案", ""]]       # 前案刚判完，后案接着就来
	for i in list.size(): Pal.button(stage, list[i][0], Rect2(LEFT + WIDE / 2 + (i - list.size() / 2.0) * 360.0 + 30, 984, 300, 64), func(): done.emit(list[i][1]))
	if fresh > 0 and not main.aside: _show(Pal.label(stage, "新录入案卷 %d 段" % fresh, Vector2(40, 850), 26, Pal.HEAD, Pal.YIN, 350, HORIZONTAL_ALIGNMENT_CENTER), n * 0.28)
	await wait(n * 0.28 + 0.3)
	if file.solved(1) or file.solved(-1) or file.hit(1): _seal(both, Vector2(WIDE - 250, tall - 216))


## 终卷的最后一笔：点「署名」，名字和日期依次写上去，盖印；余墨随后浮现，匾上的题目换成「今日」
func _sign(title: Label, tail: Dictionary, y: float, tall: float, delay: float) -> void:
	await wait(delay + 0.4)
	pen = Pal.button(stage, "署名", Rect2(LEFT + WIDE / 2 - 150, 984, 300, 64), func(): pass, 32)
	await pen.pressed
	pen.queue_free()
	var at := Vector2(WIDE - 496, tall - 252)
	await _write(file.doc.case.sign, at + Vector2(0, 66), 88, 1.5)
	await _write(file.doc.case.title, at + Vector2(150, 156), 64, 0.7)
	await wait(0.35)
	_seal(true, at + Vector2(296, 44))               # 印压住名字的末一笔，日期留在外面
	_part(tail, y, 0.5)
	var tw := create_tween()
	tw.tween_property(title, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		title.text = "\n".join(file.doc.case.title.split(""))
		title.add_theme_color_override("font_color", Pal.YANG_TEXT))
	tw.tween_property(title, "modulate:a", 1.0, 0.6)
	await wait(1.4)
	Pal.button(stage, "回到封面", Rect2(LEFT + WIDE / 2 - 150, 984, 300, 64), func():
		await main.film("signed")
		done.emit("title"))


## 手写：照笔顺一笔一笔落到纸上。at 是左边，和字的正中有多高
func _write(text: String, at: Vector2, px: int, time: float) -> void:
	var w := BrushWord.make(text, px, Pal.PAPER_INK)
	w.position = at
	sheet.add_child(w)
	Sound.brush(time)
	var tw := create_tween()
	tw.tween_method(w.write.bind(0.12), 0.0, 1.0, time)
	await tw.finished
	w.write(1.0)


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
		_sweep(_blot(y, tall), 0.45, delay)
	elif p.late:
		# 原先盖着的墨还在，停一停，再一点点褪开
		var ink := _blot(y, tall)
		ink.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 1.0})
		create_tween().tween_method(Pal.uniform.bind(ink.material, "fill"), 1.0, 0.0, 1.6).set_delay(delay + 0.9)
	else: _show(l, delay)
	return y + tall + 22.0


func _blot(y: float, tall: float) -> TextureRect:
	return Pal.ink(sheet, "swash", Rect2(90, y - 14, TEXT * 1.1, tall + 30), Color(Pal.INK, 0.94))


## 写下的名字。写错的一栏，朱笔划去
func _names(y: float, delay: float) -> float:
	var x := 200.0
	for pol in [1, -1]:
		var who: Array = file.written(pol)
		var l := Pal.label(sheet, "%s　%s" % [VerdictScreen.ROLE[pol], Words.names(run, who) if not who.is_empty() else "未录"], Vector2(x, y), 28, Pal.HEAD, Pal.PAPER_INK if not who.is_empty() else Color(Pal.PAPER_INK, 0.5))
		_show(l, delay)
		if not who.is_empty() and not file.hit(pol): _sweep(Pal.ink(sheet, "line", Rect2(x + 76, y + 12, l.get_minimum_size().x * 1.15, 18), Pal.SEAL), 0.3, delay + 0.5)
		x += maxf(430.0, l.get_minimum_size().x + 50.0)
	return y + 62.0


func _show(c: Control, delay: float) -> void:
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.4).set_delay(delay)


func _sweep(t: TextureRect, time: float, delay: float) -> void:
	t.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	create_tween().tween_method(Pal.uniform.bind(t.material, "fill"), 0.0, 1.0, time).set_delay(delay)


## 朱砂“定”印。只判中一名，印只盖上半边
func _seal(both: bool, at: Vector2) -> void:
	var box := Control.new()
	box.position = at
	box.size = Vector2(176 if both else 88, 176)
	box.clip_contents = not both
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(box)
	Pal.ink(box, "seal_case", Rect2(0, 0, 176, 176), Color(Pal.SEAL, 0.92))
	Sound.play("stamp")
	shake(10.0)
	vfx("burst", sheet.position + box.position + Vector2(88, 88), 420, 0.0, Pal.YANG * 1.3, 0.5)


func _trail() -> String:
	if file == run.past: return "前案漏掉的人已在后案归案，这一页随之补全。"
	if file.over == "end_lost":
		var m := Words.find("maxims", "maxim_calm")
		return "要诀 · %s　%s" % [m.name, Words.plain(m.text)]
	return "此案行迹：%s　　%s" % ["　".join(run.path.map(func(x): return "阳门" if x > 0 else "阴门")), Words.proofs(file)]
