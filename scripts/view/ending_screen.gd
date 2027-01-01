class_name EndingScreen
extends Screen

var run


func build() -> void:
	var end: Dictionary
	for e in run.doc.endings:
		if e.id == run.over: end = e
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.62)
	Pal.panel(stage, "panel_dialog", Rect2(260, 170, 1400, 720), 70, 1.0)
	var c: Color = {"end_yin": Pal.YIN, "end_yang": Pal.YANG_TEXT}.get(run.over, Pal.FROST)
	Pal.label(stage, end.name, Vector2(0, 226), 72, Pal.DISPLAY, c, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 370
	for s in end.text:
		Pal.label(stage, s, Vector2(400, y), 30, Pal.SERIF, Pal.FROST, 1120, HORIZONTAL_ALIGNMENT_CENTER)
		y += 92
	var ways := "　".join(run.path.map(func(x): return "阳门" if x > 0 else "阴门"))
	Pal.label(stage, "这一局的行迹：" + ways, Vector2(0, 690), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.label(stage, _hint(), Vector2(0, 734), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.button(stage, "再开一卷", Rect2(600, 800, 340, 64), func(): done.emit("again"))
	Pal.button(stage, "回到封面", Rect2(980, 800, 340, 64), func(): done.emit("title"))


func _hint() -> String:
	var n := 0
	for pz in run.doc.puzzles:
		for a in pz.answers: n += int(run.has_truth(a.id))
	if n == 4: return "四条真证已经凑齐，卷宗可以合上了。"
	return "真证 %d / 4，已存进案卷，下一局还在。另一扇门后还有你没见过的现场。" % n
