class_name TitleScreen
extends Screen


func build() -> void:
	backdrop(load("res://assets/01_KeyArt_and_Mockups/title.webp"), 0.0, true)
	air = ["rain", "wind"]
	var logo := Pal.pic(stage, load("res://assets/00_Logo/logo.webp"), Rect2(1290, 130, 540, 428))
	logo.pivot_offset = logo.size / 2
	logo.modulate.a = 0.0
	logo.scale = Vector2.ONE * 1.25
	var tw := create_tween().set_parallel()
	tw.tween_property(logo, "modulate:a", 1.0, 0.25).set_delay(0.3)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.25).set_delay(0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(shake.bind(6.0))
	Sound.play("word", 1.0, 0.0, 0.38)        # 鼓点正落在标题砸下来的那一刻
	Pal.label(stage, "一卷两案　判中的入狱，漏掉的再犯", Vector2(1290, 582), 28, Pal.HEAD, Pal.FROST, 540, HORIZONTAL_ALIGNMENT_CENTER)
	Hairline.rule(stage, Vector2(1400, 636), 320)
	Pal.button(stage, "开卷", Rect2(1420, 668, 280, 64), func(): done.emit("start"), 32)
	# 其余的排成两列，落单的居中
	var all: Array = [["案卷", "archive", not main.read.is_empty()], ["重温序章", "prologue", not main.done.is_empty()], ["动作台", "lab", true], ["离开", "quit", not OS.has_feature("web")]].filter(func(b): return b[2])
	for i in all.size():
		var x := 1435.0 if i == all.size() - 1 and i % 2 == 0 else 1300.0 + i % 2 * 270
		Pal.button(stage, all[i][0], Rect2(x, 760 + i / 2 * 78, 250, 58), func(): done.emit(all[i][1]), 28)
	var state: Array = []
	if main.closed > 0: state.append("已结 %d 案" % main.closed)
	if main.solved.has(main.Tables.LAST): state.append("终卷已署名，落款今日")
	if not main.open.is_empty(): state.append("终卷未结" if main.open.case == main.Tables.LAST else ("后案未结" if not main.open.book.is_empty() else "前案未结") + ("，已录真证 %d 条" % main.open.known.size() if not main.open.known.is_empty() else ""))
	Pal.label(stage, "　".join(state), Vector2(1290, 984), 22, Pal.UI, Pal.YIN, 540, HORIZONTAL_ALIGNMENT_CENTER)
	VolumeBar.make(stage, main, Vector2(1436, 1022))
