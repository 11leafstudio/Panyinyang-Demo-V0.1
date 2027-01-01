class_name VerdictScreen
extends Screen
## 定案：写下一个名字，盖红印。选中谁，就写明卷中真证够不够给他定案；随后是结局。
## 传了 steps 就是序章里的旧卷，由 CaseLesson 带着做。

var run
var steps: Array = []
var coach: CaseLesson
var chosen := ""
var faces := {}
var ring: TextureRect
var state: RichTextLabel
var stamp: InkButton
var _gone := false


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.94)
	Pal.label(stage, "定案", Vector2(0, 0), 110, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	_truths()
	ring = Pal.ink(stage, "ring", Rect2(0, 0, 400, 400), Pal.SEAL)
	ring.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	ring.visible = false
	ring.z_index = 2
	var n: int = run.doc.suspects.size()
	for i in n: _face(run.doc.suspects[i], Vector2(760 + (i % 3) * 360, 150 + (i / 3) * 392) if n > 3 else Vector2(940 + i * 460, 300))
	state = Pal.rich(stage, "", Vector2(740, 926), 26, 1080)
	stamp = Pal.button(stage, "盖印定案", Rect2(1100, 984, 360, 70), seal)
	stamp.disabled = true
	_tell()
	if not steps.is_empty():
		coach = CaseLesson.new(steps, self)
		await coach.run()
		return
	await teach("tip_verdict")


func _truths() -> void:
	Pal.paper(stage, Rect2(110, 140, 560, 800), 14.0)
	Pal.label(stage, "卷中真证", Vector2(166, 168), 62, Pal.DISPLAY, Pal.PAPER_INK)
	var y := 268
	for a in run.truth_list(true):
		Pal.label(stage, a.name, Vector2(170, y), 28, Pal.HEAD, Color("a8141d") if int(a.pol) > 0 else Color("2f6e8c"), 440)
		y += 42 + int(Pal.label(stage, a.why, Vector2(170, y + 40), 24, Pal.SERIF, Pal.PAPER_INK, 440).get_minimum_size().y) + 28
	if run.truth_list(true).is_empty(): Pal.label(stage, "尚无真证。", Vector2(170, y), 26, Pal.SERIF, Pal.PAPER_INK, 440)
	Pal.label(stage, "真证只出自勘案，证物牌不足为凭。", Vector2(170, 868), 22, Pal.SERIF, Color(Pal.PAPER_INK, 0.75), 440)


func _face(s: Dictionary, at: Vector2) -> void:
	var t := Pal.pic(stage, Pal.tex(s.face), Rect2(at, Vector2(300, 300)))
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	t.pivot_offset = Vector2(150, 150)
	t.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: choose(s.id))
	faces[s.id] = t
	Pal.label(stage, s.name, at + Vector2(0, 306), 30, Pal.HEAD, Pal.FROST, 300, HORIZONTAL_ALIGNMENT_CENTER)


func _spots() -> Dictionary:
	var few: bool = faces.size() <= 3
	return {"truths": Rect2(104, 134, 572, 812), "suspects": Rect2(920, 280, 800, 370) if few else Rect2(744, 138, 1052, 800),
		"state": Rect2(740, 912, 1080, 56), "stamp": Rect2(1060, 974, 460, 90)}


## 够不够定案，选人的时候就说清楚，不等盖了印才揭晓
func _tell() -> void:
	var text := ""
	if chosen == "":
		if run.can_convict(): text = "点选一人，查看与之相关的真证。"
		elif run.truth_list(true).is_empty(): text = "卷中尚无真证，无法给任何人定案。此局只能留下错案。"
		else: text = "卷中真证尚不足以定案，此局只能留下错案。已得的真证会留待下一局。"
	else:
		var c: Dictionary = run.against(chosen)
		var n: int = c.have.size()
		text = "与此人相关的真证 [k]%d[/k] 条，" % n if n > 0 else "卷中没有与此人相关的真证，"
		text += "[y]足以定案[/y]。" if c.enough else "尚不足以定案。此时盖印，即为错案。"
	state.text = Words.fill("[center]%s[/center]" % text)


func choose(id: String) -> void:
	if _gone: return
	chosen = id
	for k in faces:
		create_tween().tween_property(faces[k], "modulate", Color(1.08, 1.08, 1.08) if k == id else Color(0.42, 0.42, 0.47), 0.15)
	# 朱笔圈住这个人
	ring.visible = true
	ring.position = faces[id].position - Vector2(50, 50)
	create_tween().tween_method(Pal.uniform.bind(ring.material, "fill"), 0.0, 1.0, 0.28)
	stamp.disabled = false
	_tell()
	if coach: coach.refresh()


## 教学用：这一步做到了没有
func met(goal: String) -> bool:
	return _gone if goal == "accused" else chosen != "" and run.against(chosen).enough


func off(_goal: String) -> bool:
	return chosen != "" and not run.against(chosen).enough


func seal() -> void:
	if _gone or chosen == "": return
	if coach and not coach.allows("accused"): return
	_gone = true
	stamp.visible = false
	if coach:
		coach.refresh()
		coach.guide.rest()
	var f: TextureRect = faces[chosen]
	var s := Pal.ink(stage, "seal_guilty", Rect2(f.position + Vector2(40, 40), Vector2(230, 230)), Color.WHITE)
	s.self_modulate = Pal.SEAL
	s.z_index = 3
	s.pivot_offset = Vector2(115, 115)
	s.scale = Vector2.ONE * 3.0
	s.rotation = -0.2
	s.modulate = Color(1.5, 1.5, 1.5, 0.0)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.12)
	tw.tween_callback(shake.bind(24.0))
	tw.tween_callback(vfx.bind("burst", f.position + Vector2(150, 150), 640.0, 0.0, Pal.YANG * 1.5, 0.6))
	tw.tween_interval(1.1)
	await tw.finished
	done.emit(run.accuse(chosen))
