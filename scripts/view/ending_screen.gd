class_name EndingScreen
extends Screen

var run


func build() -> void:
	var end: Dictionary
	for e in run.doc.endings:
		if e.id == run.over: end = e
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.93)
	Pal.ink(stage, "swash", Rect2(300, 130, 1560, 330), Pal.INK)
	Hairline.corners(stage, Rect2(260, 150, 1400, 760), 40.0)
	var c: Color = {"end_yin": Pal.YIN, "end_yang": Pal.YANG_TEXT}.get(run.over, Pal.FROST)
	Pal.label(stage, end.name, Vector2(0, 196), 120, Pal.DISPLAY, c, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 370
	for s in end.text:
		Pal.label(stage, s, Vector2(400, y), 30, Pal.SERIF, Pal.FROST, 1120, HORIZONTAL_ALIGNMENT_CENTER)
		y += 92
	var ways := "　".join(run.path.map(func(x): return "阳门" if x > 0 else "阴门"))
	Pal.label(stage, "本局行迹：" + ways, Vector2(0, 690), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.label(stage, _hint(), Vector2(0, 734), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.button(stage, "再开一卷", Rect2(600, 800, 340, 64), func(): done.emit("again"))
	Pal.button(stage, "回到封面", Rect2(980, 800, 340, 64), func(): done.emit("title"))


func _hint() -> String:
	if run.over == "end_lost":
		var m := Words.find("maxims", "maxim_calm")
		return "要诀 · %s　%s" % [m.name, Words.plain(m.text)]
	var n := 0
	for pz in run.doc.puzzles:
		for a in pz.answers: n += int(run.has_truth(a.id))
	if n == 4: return "四条真证均已集齐。"
	return "真证 %d / 4，已归入案卷，下一局继续保留。另一侧的门后，尚有未勘察的现场。" % n
