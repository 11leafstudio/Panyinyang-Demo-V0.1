class_name VerdictScreen
extends Screen
## 定案：六个人里写一个名字，盖红印。随后是结局。

var run
var chosen := ""
var frames := {}
var stamp: Button
var _gone := false


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.82)
	Pal.label(stage, "定案", Vector2(0, 26), 72, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.panel(stage, "panel_dossier", Rect2(110, 140, 560, 800), 60, 1.0)
	Pal.label(stage, "卷中真证", Vector2(170, 196), 38, Pal.DISPLAY, Pal.PAPER_INK)
	var y := 262
	var any := false
	for pz in run.doc.puzzles:
		for a in pz.answers:
			if not run.has_truth(a.id): continue
			any = true
			Pal.label(stage, a.name, Vector2(170, y), 27, Pal.SERIF, Color("a8141d") if int(a.pol) > 0 else Color("2f6e8c"), 440)
			Pal.label(stage, a.why, Vector2(170, y + 38), 23, Pal.SERIF, Pal.PAPER_INK, 440)
			y += 132
	if not any: Pal.label(stage, "尚无真证。", Vector2(170, y), 26, Pal.SERIF, Pal.PAPER_INK, 440)
	for i in 6:
		var s: Dictionary = run.doc.suspects[i]
		var at := Vector2(760 + (i % 3) * 360, 150 + (i / 3) * 392)
		var t := Pal.pic(stage, Pal.tex(s.face), Rect2(at, Vector2(300, 300)))
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		t.pivot_offset = Vector2(150, 150)
		t.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: choose(s.id))
		frames[s.id] = t
		Pal.label(stage, s.name, at + Vector2(0, 306), 30, Pal.DISPLAY, Pal.FROST, 300, HORIZONTAL_ALIGNMENT_CENTER)
	stamp = Pal.button(stage, "选择指认对象", Rect2(1100, 964, 380, 70), seal)
	stamp.disabled = true
	await teach("tip_verdict")


func _spots() -> Dictionary:
	return {"truths": Rect2(104, 134, 572, 812), "suspects": Rect2(744, 138, 1052, 800)}


func choose(id: String) -> void:
	if _gone: return
	chosen = id
	for k in frames:
		create_tween().tween_property(frames[k], "modulate", Color(1.1, 1.1, 1.1) if k == id else Color(0.4, 0.4, 0.45), 0.15)
		create_tween().tween_property(frames[k], "scale", Vector2.ONE * (1.06 if k == id else 1.0), 0.15)
	stamp.text = "盖印定案"
	stamp.disabled = false


func seal() -> void:
	if _gone or chosen == "": return
	_gone = true
	stamp.visible = false
	var f: TextureRect = frames[chosen]
	var s := Pal.pic(stage, Pal.tex("seal_red"), Rect2(f.position + Vector2(40, 40), Vector2(230, 230)))
	s.pivot_offset = Vector2(115, 115)
	s.scale = Vector2.ONE * 3.0
	s.rotation = -0.2
	s.modulate = Color(1.5, 1.5, 1.5, 0.0)
	var l := Pal.label(s, "凶", Vector2(0, 44), 110, Pal.DISPLAY, Pal.FROST, 230, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", 26)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.12)
	tw.tween_callback(shake.bind(24.0))
	tw.tween_callback(vfx.bind("burst", f.position + Vector2(150, 150), 640.0, 0.0, Pal.YANG * 1.5, 0.6))
	tw.tween_interval(1.1)
	await tw.finished
	done.emit(run.accuse(chosen))
