class_name IntroScreen
extends Screen
## 案发：观星祠空镜上，三句话逐句出现。

var run


func build() -> void:
	backdrop(load("res://assets/03_Stages_and_Scenes/observatory.webp"), 0.0, true)
	var shade := Pal.pic(plate, _fade(), Rect2(0, 500, 1920, 580), TextureRect.STRETCH_SCALE)
	shade.modulate = Color(Pal.INK, 0.96)
	var title := Pal.label(stage, run.doc.case.name, Vector2(0, 700), 56, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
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
	Pal.rim(Pal.label(stage, "历经五道门，击败无常机傀，再凭真证指认真凶。", Vector2(0, 936), 24, Pal.UI, Pal.DIM, 1920, HORIZONTAL_ALIGNMENT_CENTER))
	Pal.button(stage, "接案", Rect2(790, 986, 340, 64), func(): done.emit(null))


func _fade() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = [Color(1, 1, 1, 0), Color.WHITE]
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0, 1)
	return t
