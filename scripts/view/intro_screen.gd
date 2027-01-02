class_name IntroScreen
extends Screen
## 案发：首领守着的那处场景空镜上，三句话逐句出现。

var run


func build() -> void:
	var doc: Dictionary = run.file.doc
	backdrop(load("res://assets/03_Stages_and_Scenes/%s.webp" % doc.stage), 0.0, doc.stage != "shop")
	bands(0.0, 560.0)
	var title := Pal.label(stage, doc.case.name, Vector2(0, 652), 96, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.rim(title, 16)
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 0.6)
	var y := 786
	for s in run.file.tell("intro"):
		var l := Pal.label(stage, s, Vector2(0, y), 30, Pal.SERIF, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
		Pal.rim(l)
		l.modulate.a = 0.0
		create_tween().tween_property(l, "modulate:a", 1.0, 0.5).set_delay(0.5 + (y - 786) / 60.0)
		y += 46
	Pal.rim(Pal.label(stage, _foot() + _rules(), Vector2(0, 936), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER))
	Pal.button(stage, "接案", Rect2(790, 986, 340, 64), func(): done.emit(null))


## 入了更的一卷，把添上的几条规矩报一遍名字
func _rules() -> String:
	if run.t.watch == 0: return ""
	var all: Array = Words.Tables.watches().slice(0, run.t.watch)
	return "　　%s：%s。" % [all[-1].name, "、".join(all.map(func(w): return w.word))]


## 底下那行小字：这一桩和另一桩怎么相连
func _foot() -> String:
	var known: int = run.file.known.size()
	var had := "卷中已有真证 %d 条。" % known if known > 0 else ""
	if run.past: return Words.past(run) + "。" + had
	if run.file.same(): return "终卷只有一处现场、一场对决。六名嫌疑人留下的牌，都已收入牌组。" + had
	if known > 0: return "此案尚未了结，真凶未变；" + had
	if run.has_next(): return "一局连审两桩案子。判中的人入狱，漏掉的人必在后案现身；真凶也可能是同一人。"
	return "真凶每案不同，也可能是同一人。历经五道门，击败无常机傀，再凭真证定案。"
