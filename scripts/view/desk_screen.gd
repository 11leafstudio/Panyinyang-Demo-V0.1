class_name DeskScreen
extends Screen
## 阴阳勘案桌：从证物拉线到人。红线和银线各答一问，各限一条；盖印后逐线验证，没解开的可以再连一次。
## 传了 steps 就是序章里的旧卷，由 CaseLesson 一步步带着做。

const ROW := 236.0
const WORD := {1: "红线", -1: "银线"}
const TINT := {1: Pal.SEAL, -1: Color("3f7f9c")}

var run
var puzzle_id: String
var steps: Array = []
var coach: CaseLesson
var p: Dictionary
var brush := 1
var links := {}                    ## 颜色 -> {"from", "to", "node"}
var held := ""
var rubber: Line2D
var wires := Node2D.new()
var pins := {}                     ## id -> 连线端点
var boxes := {}                    ## id -> 可点的框
var tools := Control.new()         ## 两支笔和印，连线时才有
var result := Control.new()        ## 盖印之后的结果
var hint := Control.new()
var brush_btn := {}
var seal: TextureButton
var sealed := false
var shown := false                 ## 结果已经摆出来了
var _note_tw: Tween


func build() -> void:
	p = run.puzzle(puzzle_id)
	backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.94)
	Hairline.corners(stage, Rect2(70, 130, 1780, 760), 40.0)
	Pal.label(stage, "勘案", Vector2(84, 4), 104, Pal.DISPLAY)
	Pal.label(stage, p.name, Vector2(310, 28), 38, Pal.HEAD)
	Pal.label(stage, "自证物拖向人物，即可连线。两问各限一条。", Vector2(312, 84), 23, Pal.UI, Pal.DIM)
	for i in p.evidence.size(): _evidence(p.evidence[i], _row(i))
	for i in p.suspect_ids.size(): _person(_suspect(p.suspect_ids[i]), _row(i))
	stage.add_child(wires)
	rubber = _wire(1)
	rubber.visible = false
	for c in [tools, result, hint]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(c)
	brush_btn[1] = Pal.button(tools, p.ask_yang, Rect2(90, 930, 520, 70), func(): _brush(1))
	brush_btn[-1] = Pal.button(tools, p.ask_yin, Rect2(640, 930, 520, 70), func(): _brush(-1))
	seal = TextureButton.new()
	seal.texture_normal = Pal.kit("seal_stamp")
	seal.self_modulate = Pal.SEAL * 1.1
	seal.ignore_texture_size = true
	seal.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	seal.position = Vector2(1612, 876)
	seal.size = Vector2(124, 192)
	seal.pivot_offset = seal.size / 2
	seal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	seal.pressed.connect(submit)
	seal.mouse_entered.connect(func(): create_tween().tween_property(seal, "scale", Vector2.ONE * 1.07, 0.12))
	seal.mouse_exited.connect(func(): create_tween().tween_property(seal, "scale", Vector2.ONE, 0.12))
	tools.add_child(seal)
	_brush(1)
	if not steps.is_empty():
		coach = CaseLesson.new(steps, self)
		await banner("其四·勘案", Pal.FROST, 0.5, "序章")
		await coach.run()
		done.emit(null)
		return
	Pal.button(stage, "规则", Rect2(1490, 40, 160, 56), _open_rules)
	Pal.button(stage, "指点", Rect2(1676, 40, 160, 56), advise)
	await teach("tip_desk")
	await teach("tip_scene")


## 旧卷只有两排，靠上摆，下面留给说明牌
func _row(i: int) -> float:
	return 168.0 + i * ROW


## 证物描述是纸面记录：宋体、宣纸
func _evidence(e: Dictionary, y: float) -> void:
	var box := _box(e.id, Rect2(130, y, 690, 220))
	_zoom(box, Pal.pic(box, Pal.tex(run.cards[e.card_id].art), Rect2(6, 12, 200, 196)))
	Pal.paper(box, Rect2(222, 20, 430, 180))
	Pal.label(box, e.name, Vector2(258, 38), 30, Pal.HEAD, Pal.PAPER_INK)
	Pal.label(box, e.note, Vector2(258, 84), 25, Pal.SERIF, Pal.PAPER_INK, 366)
	_pin(e.id, Vector2(130 + 676, y + 110))


func _person(s: Dictionary, y: float) -> void:
	var box := _box(s.id, Rect2(1090, y, 750, 220))
	_zoom(box, Pal.pic(box, Pal.tex(s.face), Rect2(46, 0, 218, 218)))
	Pal.label(box, s.name, Vector2(290, 30), 32, Pal.HEAD)
	Pal.label(box, "「%s」" % s.say, Vector2(290, 84), 26, Pal.SERIF, Pal.FROST, 456)
	_pin(s.id, Vector2(1090 + 22, y + 110))


func _spots() -> Dictionary:
	var bottom := _row(p.evidence.size() - 1) + 230.0
	var top := _row(0) - 12.0
	return {"evidence": Rect2(118, top, 714, bottom - top), "suspects": Rect2(1092, top, 752, bottom - top), "brushes": Rect2(78, 918, 1094, 94),
		"brush_yang": Rect2(66, 918, 560, 94), "brush_yin": Rect2(628, 918, 560, 94), "wires": Rect2(794, top, 340, bottom - top),
		"stamp": Rect2(1592, 866, 164, 210), "result": Rect2(66, 896, 1560, 150), "help": Rect2(1470, 26, 376, 84)}


func _suspect(id: String) -> Dictionary:
	for s in run.doc.suspects:
		if s.id == id: return s
	return {}


func _box(id: String, r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(_input_on.bind(id))
	stage.add_child(c)
	boxes[id] = r
	return c


## 停在证物或画像上，图放大细看。往左长，不盖住右边的字
func _zoom(box: Control, t: TextureRect) -> void:
	t.pivot_offset = t.size * Vector2(1.0, 0.5)
	var grow := func(k: float, z: int):
		box.z_index = z
		create_tween().tween_property(t, "scale", Vector2.ONE * k, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	box.mouse_entered.connect(func(): if held == "": grow.call(1.45, 4))
	box.mouse_exited.connect(grow.bind(1.0, 0))


func _pin(id: String, at: Vector2) -> void:
	pins[id] = at
	Hairline.pin(stage, at).z_index = 3


func _wire(pol: int) -> Line2D:
	var l := Line2D.new()
	l.width = 16
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	l.texture = _white()
	l.material = Pal.shader("res://shaders/flow_line.gdshader", {"tint": Pal.YANG_TEXT if pol > 0 else Pal.YIN})
	wires.add_child(l)
	return l


func _white() -> Texture2D:
	var i := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	i.fill(Color.WHITE)
	return ImageTexture.create_from_image(i)


func _brush(pol: int) -> void:
	brush = pol
	for k in brush_btn: brush_btn[k].mark(k == brush, TINT[k])
	rubber.material.set_shader_parameter("tint", Pal.YANG_TEXT if pol > 0 else Pal.YIN)
	_clear_hint()


func _is_ev(id: String) -> bool:
	return p.evidence.any(func(e): return e.id == id)


func _input_on(e: InputEvent, id: String) -> void:
	if sealed: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var at := get_global_mouse_position() - stage.global_position
		if e.pressed:
			if held == "": held = id
			elif _is_ev(held) != _is_ev(id):
				link(held, id)
				held = ""
			else: held = id
		else:
			for other in boxes:
				if held != "" and other != held and boxes[other].has_point(at) and _is_ev(other) != _is_ev(held):
					link(held, other)
					held = ""
					break


func _process(_dt: float) -> void:
	if not rubber: return
	rubber.visible = held != "" and not sealed
	if rubber.visible: rubber.points = [pins[held], get_global_mouse_position() - stage.global_position]


func link(a: String, b: String) -> void:
	var from := a if _is_ev(a) else b
	var to := b if _is_ev(a) else a
	if links.has(brush): links[brush].node.queue_free()
	var l := _wire(brush)
	var off := Vector2(0, 7 * brush)
	l.points = [pins[from] + off, pins[to] + off]
	links[brush] = {"from": from, "to": to, "node": l}
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.15)
	_clear_hint()
	if coach:
		if right(brush) and steps.any(func(x): return x.get("goal", "") == "yin") and not links.has(-brush): _brush(-brush)
		coach.refresh()
	elif not links.has(-brush) and brush_btn[-brush].visible: _brush(-brush)


func right(pol: int) -> bool:
	return links.has(pol) and p.answers.any(func(a): return int(a.pol) == pol and a.from_id == links[pol].from and a.to_id == links[pol].to)


## 教学用：这一步做到了没有
func met(goal: String) -> bool:
	return shown if goal == "sealed" else right(1 if goal == "yang" else -1)


func off(goal: String) -> bool:
	return not (right(1) and right(-1)) if goal == "sealed" else links.has(1 if goal == "yang" else -1)


# ---------- 盖印 ----------

func submit() -> void:
	if sealed: return
	if coach and not coach.allows("sealed"): return
	if links.is_empty(): return _note("至少连上一条线，方可盖印。")
	sealed = true
	held = ""
	_clear_hint()
	if coach: coach.guide.rest()
	var pols: Array = [1, -1].filter(func(k): return links.has(k))
	var out: Array = run.submit(puzzle_id, pols.map(func(k): return {"pol": k, "from": links[k].from, "to": links[k].to}))
	tools.visible = false
	await _slam()
	main.set_heart(run.heart)
	var y := 904.0
	for i in out.size():
		await wait(0.35)
		_line(_verdict(pols[i], out[i]), y)
		_settle_wire(links[pols[i]].node, out[i].ok)
		y += 44
	links = {}
	var gain := _gain(out)
	if gain != "": _line("[color=#9aa5b4]%s[/color]" % gain, y)
	shown = true
	if coach: return coach.refresh()
	if run.can_retry(puzzle_id):
		_line("%s未解，可重连一次；再度有误，心劫仍会加剧。" % ("尚有一问" if run.unsolved(puzzle_id).size() == 1 else "两问皆"), y + (40 if gain != "" else 0))
		Pal.button(result, "重新连线", Rect2(1230, 930, 260, 70), _retry)
	Pal.button(result, "收卷", Rect2(1530, 930, 260, 70), func(): done.emit(null))


## 印砸下来，留一方朱红
func _slam() -> void:
	var mark := Pal.ink(stage, "seal_stamp", Rect2(898, 380, 124, 192), Color(Pal.SEAL, 0.0))
	var s := Pal.pic(stage, Pal.tex("relic_stamp"), Rect2(830, 150, 260, 260))
	s.modulate.a = 0.0
	s.z_index = 6
	mark.z_index = 5
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.14)
	tw.tween_property(s, "position:y", 300.0, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await tw.finished
	shake(16)
	vfx("burst", Vector2(960, 470), 520, 0.0, Pal.YANG * 1.4, 0.5)
	mark.modulate.a = 1.0
	tw = create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(s, "position:y", 190.0, 0.22)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.22)
	tw.tween_interval(0.3)
	tw.tween_property(mark, "modulate:a", 0.0, 0.3)
	tw.tween_callback(s.queue_free)
	tw.tween_callback(mark.queue_free)
	await tw.finished


func _verdict(pol: int, o: Dictionary) -> String:
	if o.ok: return Words.tone(pol, "%s　真证　[k]%s[/k]" % [WORD[pol], o.answer.name]) + "　" + o.answer.why
	return "%s　指认有误，%s。" % [WORD[pol], "心劫向%s加剧 %d" % [Words.tone(signi(o.move), Pal.side_name(signi(o.move))), absi(o.move)] if o.move != 0 else "心劫已临失控，不再加剧"]


func _gain(out: Array) -> String:
	var n: int = out.filter(func(o): return o.ok).size()
	if n == 0: return ""
	var took: Array = out.filter(func(o): return o.took != "").map(func(o): return "「%s」" % run.cards[o.took].name)
	return ("%s收入牌组，" % "".join(took) if not took.is_empty() else "") + "首领的定印减少 %d 枚。" % (n * int(run.t.truth_seals))


func _line(text: String, y: float) -> void:
	var l := Pal.rich(result, text, Vector2(90, y), 25, 1120 if not coach else 1560)
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.2)


## 对的线留在桌上，错的断开
func _settle_wire(node: Line2D, ok: bool) -> void:
	if ok: node.width = 26
	else:
		var tw := create_tween()
		tw.tween_property(node, "modulate:a", 0.0, 0.4)
		tw.tween_callback(node.queue_free)


func _retry() -> void:
	for c in result.get_children(): c.queue_free()
	var left: Array = run.unsolved(puzzle_id)
	for k in brush_btn: brush_btn[k].visible = left.has(k)
	tools.visible = true
	sealed = false
	shown = false
	_brush(left[0])


## 印旁边的一句提醒，过一会儿自己散掉
func _note(text: String) -> void:
	var l := Pal.label(stage, text, Vector2(1180, 896), 24, Pal.UI, Pal.FROST, 420, HORIZONTAL_ALIGNMENT_RIGHT)
	if _note_tw: _note_tw.kill()
	_note_tw = create_tween()
	_note_tw.tween_interval(1.6)
	_note_tw.tween_property(l, "modulate:a", 0.0, 0.4)
	_note_tw.tween_callback(l.queue_free)


# ---------- 规则、指点 ----------

func _open_rules() -> void:
	var r := RulesPanel.new()
	r.main = main
	r.page = "case"
	r.close_word = "返回勘案"
	add_child(r)
	await r.done
	r.queue_free()


## 只提示该往哪里比对，不说答案。手里是哪支笔，就提示哪一问。
func advise() -> void:
	if sealed: return
	var was := hint.get_child_count() > 0
	_clear_hint()
	if was: return
	var text: String = p.hint_yang if brush > 0 else p.hint_yin
	var from: String = p.answers.filter(func(a): return int(a.pol) == brush)[0].from_id
	var y := clampf(pins[from].y - 86, 176, 700)
	Pal.slab(hint, Rect2(822, y, 306, 172))
	Pal.label(hint, "指点", Vector2(842, y + 6), 36, Pal.DISPLAY, Pal.side(brush))
	Hairline.rule(hint, Vector2(918, y + 34), 176)
	Pal.rich(hint, text, Vector2(842, y + 62), 23, 270)
	Hairline.corners(hint, boxes[from].grow(-4), 30.0, Color(Pal.side(brush), 0.95))
	hint.z_index = 5


func _clear_hint() -> void:
	for c in hint.get_children(): c.free()
