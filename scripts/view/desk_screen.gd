class_name DeskScreen
extends Screen
## 阴阳勘案桌：从证物拉线到人。红线和银线各答一问，各限一条。

var run
var puzzle_id: String
var p: Dictionary
var brush := 1
var links := {}                    ## 颜色 -> {"from", "to", "node"}
var held := ""
var rubber: Line2D
var wires := Node2D.new()
var pins := {}                    ## id -> 连线端点
var boxes := {}                    ## id -> 可点的框
var brush_btn := {}
var seal: TextureButton
var seal_word: Label
var sealed := false


func build() -> void:
	p = run.puzzle(puzzle_id)
	backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.8)
	Pal.panel(stage, "panel_dialog", Rect2(70, 130, 1780, 760), 62, 1.0)
	Pal.label(stage, "勘案·" + p.name, Vector2(90, 34), 54, Pal.DISPLAY)
	Pal.label(stage, "自证物拖动至人物，即可连线。红线与银线各限一条，盖印后不可更改。", Vector2(480, 56), 24, Pal.UI, Pal.DIM)
	for i in 3:
		var e: Dictionary = p.evidence[i]
		var y := 168.0 + i * 236
		var box := _box(e.id, Rect2(140, y, 690, 220))
		Pal.pic(box, Pal.tex(run.cards[e.card_id].art), Rect2(6, 12, 200, 196))
		# 证物描述是纸面记录：宋体、宣纸
		Pal.panel(box, "panel_dossier", Rect2(222, 20, 420, 180), 44, 0.6)
		Pal.label(box, e.name, Vector2(258, 40), 28, Pal.DISPLAY, Pal.PAPER_INK)
		Pal.label(box, e.note, Vector2(258, 84), 25, Pal.SERIF, Pal.PAPER_INK, 350)
		pins[e.id] = Vector2(140 + 666, y + 110)
		_pin(pins[e.id])
	for i in 3:
		var s := _suspect(p.suspect_ids[i])
		var y := 168.0 + i * 236
		var box := _box(s.id, Rect2(1090, y, 690, 220))
		Pal.pic(box, Pal.tex(s.face), Rect2(46, 0, 218, 218))
		Pal.label(box, s.name, Vector2(290, 30), 32, Pal.DISPLAY)
		Pal.label(box, "「%s」" % s.say, Vector2(290, 84), 26, Pal.SERIF, Pal.FROST, 370)
		pins[s.id] = Vector2(1090 + 24, y + 110)
		_pin(pins[s.id])
	stage.add_child(wires)
	rubber = _wire(1)
	rubber.visible = false
	brush_btn[1] = Pal.button(stage, p.ask_yang, Rect2(90, 930, 520, 70), func(): _brush(1))
	brush_btn[-1] = Pal.button(stage, p.ask_yin, Rect2(640, 930, 520, 70), func(): _brush(-1))
	seal = TextureButton.new()
	seal.texture_normal = Pal.tex("relic_stamp")
	seal.ignore_texture_size = true
	seal.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	seal.position = Vector2(1560, 886)
	seal.size = Vector2(180, 180)
	seal.pressed.connect(submit)
	stage.add_child(seal)
	seal_word = Pal.label(stage, "盖印", Vector2(1420, 950), 44, Pal.DISPLAY)
	_brush(1)
	await teach("tip_desk")


func _spots() -> Dictionary:
	return {"evidence": Rect2(128, 152, 714, 740), "suspects": Rect2(1078, 152, 714, 740), "brushes": Rect2(78, 918, 1094, 94), "stamp": Rect2(1400, 880, 350, 192)}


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
	c.mouse_entered.connect(func(): create_tween().tween_property(c, "modulate", Color(1.15, 1.15, 1.15), 0.1))
	c.mouse_exited.connect(func(): create_tween().tween_property(c, "modulate", Color.WHITE, 0.15))
	stage.add_child(c)
	boxes[id] = r
	return c


func _pin(at: Vector2) -> void:
	var t := Pal.pic(stage, Pal.tex("orb_taiji"), Rect2(at - Vector2(17, 17), Vector2(34, 34)))
	t.z_index = 3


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
	for k in brush_btn:
		var b: Button = brush_btn[k]
		b.add_theme_color_override("font_color", Pal.side(k) if k == brush else Pal.DIM)
		b.modulate = Color(1.25, 1.25, 1.25) if k == brush else Color(0.75, 0.75, 0.75)
	rubber.material.set_shader_parameter("tint", Pal.YANG_TEXT if pol > 0 else Pal.YIN)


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
	if not links.has(-brush): _brush(-brush)


func submit() -> void:
	if sealed or links.is_empty(): return
	sealed = true
	rubber.visible = false
	var list: Array = []
	for pol in [1, -1]:
		if links.has(pol): list.append({"pol": pol, "from": links[pol].from, "to": links[pol].to})
	var out: Array = run.submit(puzzle_id, list)
	var tw := create_tween()
	tw.tween_property(seal, "position", Vector2(870, 360), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(seal, "scale", Vector2.ONE * 1.3, 0.3)
	tw.tween_property(seal, "position:y", 430.0, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await tw.finished
	shake(16)
	vfx("burst", Vector2(980, 560), 520, 0.0, Pal.YANG * 1.4, 0.5)
	seal.visible = false
	seal_word.visible = false
	main.set_heart(run.heart)
	var y := 905
	for b in brush_btn.values(): b.visible = false
	for i in out.size():
		var pol: int = list[i].pol
		var node: Line2D = links[pol].node
		var text: String
		if out[i].ok:
			node.width = 26
			text = "%s线　真证：%s。%s" % ["红" if pol > 0 else "银", out[i].answer.name, out[i].answer.why]
		else:
			create_tween().tween_property(node, "modulate:a", 0.12, 0.4)
			text = "%s线　指认有误。心劫向%s偏移 %d。" % ["红" if pol > 0 else "银", Pal.side_name(pol), int(run.t.wrong_heart)]
		Pal.rim(Pal.label(stage, text, Vector2(90, y), 26, Pal.UI, Pal.side(pol) if out[i].ok else Pal.DIM))
		y += 44
		await wait(0.5)
	var right: int = out.filter(func(o): return o.ok).size()
	if right > 0: Pal.rim(Pal.label(stage, "对应的证物已收入牌组，首领定印减少 %d 枚。" % (right * 2), Vector2(90, y), 24, Pal.UI, Pal.FROST))
	Pal.button(stage, "收卷", Rect2(1480, 930, 340, 70), func(): done.emit(null))
