class_name IntroScreen
extends Screen
## 案发：观星祠空镜上，三句话逐句出现。

var run


func build() -> void:
	backdrop(load("res://assets/03_Stages_and_Scenes/observatory.webp"), 0.0, true)
	bands(0.0, 560.0)
	var title := Pal.label(stage, run.doc.case.name, Vector2(0, 652), 96, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.rim(title, 16)
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 0.6)
	var y := 786
	for s in run.doc.case.intro:
		var l := Pal.label(stage, s, Vector2(0, y), 30, Pal.SERIF, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
		Pal.rim(l)
		l.modulate.a = 0.0
		create_tween().tween_property(l, "modulate:a", 1.0, 0.5).set_delay(0.5 + (y - 786) / 60.0)
		y += 46
	var open: int = run.known.size()
	Pal.rim(Pal.label(stage, "此案尚未了结，真凶未变；卷中已有真证 %d 条。" % open if open > 0 else "真凶每案不同，也可能是同一人。历经五道门，击败无常机傀，再凭真证定案。", Vector2(0, 936), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER))
	Pal.button(stage, "接案", Rect2(790, 986, 340, 64), func(): done.emit(null))

