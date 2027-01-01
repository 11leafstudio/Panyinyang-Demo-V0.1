class_name TitleScreen
extends Screen


func build() -> void:
	backdrop(load("res://assets/01_KeyArt_and_Mockups/title.webp"), 0.0, true)
	var logo := Pal.pic(stage, load("res://assets/00_Logo/logo.webp"), Rect2(1290, 130, 540, 428))
	logo.pivot_offset = logo.size / 2
	logo.modulate.a = 0.0
	logo.scale = Vector2.ONE * 1.25
	var tw := create_tween().set_parallel()
	tw.tween_property(logo, "modulate:a", 1.0, 0.25).set_delay(0.3)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.25).set_delay(0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(shake.bind(6.0))
	Pal.label(stage, "一卷两案　判中的入狱，漏掉的再犯", Vector2(1290, 582), 28, Pal.HEAD, Pal.FROST, 540, HORIZONTAL_ALIGNMENT_CENTER)
	Hairline.rule(stage, Vector2(1400, 636), 320)
	var y := 668
	for b in [["开卷", "start", true], ["重温序章", "prologue", not main.done.is_empty()], ["动作台", "lab", true], ["离开", "quit", not OS.has_feature("web")]]:
		if not b[2]: continue
		Pal.button(stage, b[0], Rect2(1420, y, 280, 60), func(): done.emit(b[1]), 32)
		y += 76
	var state: Array = []
	if main.closed > 0: state.append("已结 %d 案" % main.closed)
	if not main.open.is_empty(): state.append(("后案未结" if not main.open.book.is_empty() else "前案未结") + ("，已录真证 %d 条" % main.open.known.size() if not main.open.known.is_empty() else ""))
	Pal.label(stage, "　".join(state), Vector2(1290, 984), 22, Pal.UI, Pal.YIN, 540, HORIZONTAL_ALIGNMENT_CENTER)
