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
		y += 34 + 44 * (s.count("\n") + 1)
	var ways := "　".join(run.path.map(func(x): return "阳门" if x > 0 else "阴门"))
	Pal.label(stage, "本局行迹：" + ways, Vector2(0, 690), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.label(stage, _hint(), Vector2(0, 734), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.button(stage, "再开一卷", Rect2(600, 800, 340, 64), func(): done.emit("again"))
	Pal.button(stage, "回到封面", Rect2(980, 800, 340, 64), func(): done.emit("title"))


func _hint() -> String:
	if run.over == "end_lost":
		var m := Words.find("maxims", "maxim_calm")
		return "要诀 · %s　%s" % [m.name, Words.plain(m.text)]
	var n: int = run.truth_list(true).size()
	var all: int = run.truth_list(false).size()
	if n == all: return "全部真证均已集齐。"
	return "真证 %d / %d%s。余下的线索，留待下一局查证。" % [n, all, "，已归入案卷" if n > 0 else ""]
