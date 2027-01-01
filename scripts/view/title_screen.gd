class_name TitleScreen
extends Screen

var known: Array = []


func build() -> void:
	backdrop(load("res://assets/01_KeyArt_and_Mockups/title.webp"), 0.0, true)
	var logo := Pal.pic(plate, load("res://assets/00_Logo/logo.webp"), Rect2(1290, 130, 540, 428))
	logo.pivot_offset = logo.size / 2
	logo.modulate.a = 0.0
	logo.scale = Vector2.ONE * 1.25
	var tw := create_tween().set_parallel()
	tw.tween_property(logo, "modulate:a", 1.0, 0.25).set_delay(0.3)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.25).set_delay(0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(shake.bind(6.0))
	Pal.label(plate, "残月观星祠·判官失魂案", Vector2(1290, 590), 28, Pal.SERIF, Pal.DIM, 540, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.button(plate, "开卷", Rect2(1390, 690, 340, 64), func(): done.emit("start"))
	Pal.button(plate, "动作台", Rect2(1390, 770, 340, 64), func(): done.emit("lab"))
	if not OS.has_feature("web"): Pal.button(plate, "离开", Rect2(1390, 850, 340, 64), func(): done.emit("quit"))
	if not known.is_empty():
		Pal.label(plate, "案卷里已有真证 %d / 4" % known.size(), Vector2(1290, 944), 22, Pal.UI, Pal.YIN, 540, HORIZONTAL_ALIGNMENT_CENTER)
