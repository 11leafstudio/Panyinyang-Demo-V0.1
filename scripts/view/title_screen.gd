class_name TitleScreen
extends Screen

var known: Array = []
var taught := false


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
	Pal.label(stage, "残月观星祠·判官失魂案", Vector2(1290, 582), 28, Pal.HEAD, Pal.FROST, 540, HORIZONTAL_ALIGNMENT_CENTER)
	Hairline.rule(stage, Vector2(1400, 636), 320)
	var y := 668
	for b in [["开卷", "start", true], ["重温序章", "prologue", taught], ["动作台", "lab", true], ["离开", "quit", not OS.has_feature("web")]]:
		if not b[2]: continue
		Pal.button(stage, b[0], Rect2(1420, y, 280, 60), func(): done.emit(b[1]), 32)
		y += 76
	if not known.is_empty():
		Pal.label(stage, "案卷已录真证 %d / 4" % known.size(), Vector2(1290, 984), 22, Pal.UI, Pal.YIN, 540, HORIZONTAL_ALIGNMENT_CENTER)
