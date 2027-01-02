class_name DeskScreen
extends BoardScreen
## 阴阳勘案桌。每件有用的证物留着一道痕迹，左右两列各有一人留得下它。
## 红线查死因，银线查作伪：各连一件证物，再连到它左右的两个人。盖印后逐线验证，没解开的可以再连一次。
## 传了 steps 就是序章里的旧卷，由 CaseLesson 带着做。

var scene_id: String
var p: Dictionary
var head := ""                     ## 现场的名字。听雨亭案连着时辰
var brush := 1
var links := {}                    ## 颜色 -> {"from": 证物, "who": {哪一侧: 人物}, "nodes": {哪一侧: 线}}
var held := ""
var rubber: Line2D
var tools := Control.new()         ## 两支笔和印，连线时才有
var result := Control.new()        ## 盖印之后的结果
var hint := Control.new()
var brush_btn := {}
var seal: TextureButton
var sealed := false
var shown := false                 ## 结果已经摆出来了


func build() -> void:
	if file == null: file = run.file
	var at: String = file.doc.scenes.filter(func(s): return s.id == scene_id)[0].place_id
	table("勘案", Place.art(at), Place.of(at).desk, Place.of(at).rain)
	air = Place.of(at).air
	p = file.desk(scene_id)
	var hour: int = file.hours.get(scene_id, 0)
	head = p.name + ("·" + HOUR[hour] if hour != 0 else "")
	Pal.label(stage, head, Vector2(310, 26), 38, Pal.HEAD)
	facts()
	history(Vector2(350 + head.length() * 39, 40), 1212)
	persons()
	for i in p.evidence.size():
		var r := Rect2(PAPER.position + Vector2(0, i * ROW), PAPER.size)
		if p.evidence[i].gone: vacant(p.evidence[i], r)
		else: paper(p.evidence[i], r)
	stage.add_child(wires)
	rubber = strand(1)
	rubber.visible = false
	for c in [tools, result, hint]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(c)
	hint.z_index = 5
	for k in [1, -1]:
		var r := Rect2(90 if k > 0 else 560, 934, 400, 66)
		brush_btn[k] = Pal.button(tools, says("ask", k), r, _press.bind(k))
		if p.answers.any(func(a): return a.pol == k): continue
		brush_btn[k].visible = false
		Pal.label(tools, "%s一问，%s" % [WORD[k], "证物已被赎走" if hour == 0 else "只在子时之前可查" if k > 0 else "子时之后才可查"], r.position + Vector2(0 if k > 0 else 90, 16), 24, Pal.SERIF, Color(Pal.DIM, 0.8), 400, HORIZONTAL_ALIGNMENT_CENTER)
	_seal_button()
	_brush(p.answers[0].pol)
	speak()
	tally()
	if steps.is_empty(): _ready_made()
	await _arrive(at, hour)
	if not steps.is_empty():
		coach = CaseLesson.new(steps, self)
		await banner("其四·勘案", Pal.FROST, 0.5, "序章")
		await coach.run()
		done.emit(null)
		return
	await teach("tip_trace")
	await teach("tip_scene")
	if p.evidence.any(func(e): return e.id == file.planted): await teach("tip_plant")
	if file.mute != "": await teach("tip_mute")
	if run.past: await teach("tip_past")
	if file.truth_list(true).any(func(a): return not p.answers.has(a)): await teach("tip_crowd" if file.doc.get("crowd", false) else "tip_cross")


## 先看一眼现场，再摆开桌子
func _arrive(at: String, hour: int) -> void:
	var a := Arrival.of(self, at, p.name if steps.is_empty() else Place.of(at).name, HOUR.get(hour, ""))
	add_child(a)
	await a.play()


func _ready_made() -> void:
	# 这桩案子以前几局查实的线，替玩家先连好，盖印即可
	for a in p.answers:
		if file.known.has(a.id):
			_brush(a.pol)
			for who in a.to_ids: link(a.from_id, who)
	if not file.same(): Pal.button(stage, "痕迹谱", Rect2(1374, 24, 150, 56), open_rules.bind("marks")).cue = "page"      # 终卷的两道痕迹不在谱上
	Pal.button(stage, "规则", Rect2(1556, 24, 130, 56), open_rules).cue = "page"
	Pal.button(stage, "指点", Rect2(1718, 24, 130, 56), advise)
	Pal.button(tools, "离开", Rect2(1260, 938, 130, 58), func(): done.emit(null))


func _seal_button() -> void:
	seal = TextureButton.new()
	seal.texture_normal = Pal.kit("seal_stamp")
	seal.self_modulate = Pal.SEAL * 1.1
	seal.ignore_texture_size = true
	seal.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	seal.position = Vector2(1612, 882)
	seal.size = Vector2(120, 186)
	seal.pivot_offset = seal.size / 2
	seal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	seal.pressed.connect(submit)
	seal.mouse_entered.connect(func(): create_tween().tween_property(seal, "scale", Vector2.ONE * 1.07, 0.12))
	seal.mouse_exited.connect(func(): create_tween().tween_property(seal, "scale", Vector2.ONE, 0.12))
	tools.add_child(seal)


func _spots() -> Dictionary:
	var h: float = ROW * p.evidence.size() - 24
	return {"evidence": Rect2(684, TOP - 10, 552, h), "left": Rect2(38, TOP - 10, 456, h), "right": Rect2(1426, TOP - 10, 458, h),
		"facts": Rect2(300, 76, 1040, 46), "brushes": Rect2(66, 922, 1080, 90), "brush_yang": Rect2(66, 922, 460, 90), "brush_yin": Rect2(536, 922, 460, 90),
		"stamp": Rect2(1594, 872, 156, 204), "result": Rect2(66, 890, 1440, 180), "help": Rect2(1358, 10, 506, 84), "past": Rect2(330 + head.length() * 39, 10, 1030 - head.length() * 39, 84)}


# ---------- 连线 ----------

func _brush(pol: int) -> void:
	brush = pol
	for k in brush_btn: brush_btn[k].mark(k == brush, TINT[k])
	rubber.material.set_shader_parameter("tint", Pal.side(pol))
	_clear_hint()


## 已经拿在手里的笔再按一次，收回这种颜色的线
func _press(pol: int) -> void:
	if pol == brush and links.has(pol): _clear(pol)
	_brush(pol)
	if coach: coach.refresh()


func _clear(pol: int) -> void:
	for n in links[pol].nodes.values(): n.queue_free()
	links.erase(pol)


func _is_ev(id: String) -> bool:
	return p.evidence.any(func(e): return e.id == id)


func busy() -> bool:
	return held != ""


func _input_on(e: InputEvent, id: String) -> void:
	if sealed: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var at := get_global_mouse_position() - stage.global_position
		if e.pressed:
			if held == "" or _is_ev(held) == _is_ev(id): Sound.play("lift")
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
	if not rubber.visible: return
	var at := get_global_mouse_position() - stage.global_position
	rubber.points = [pins[held]["left" if at.x < 960 else "right"] if _is_ev(held) else pins[held], at]


## 手里这种颜色的线，从证物连到一个人。左右各连一人；换了证物，原来的线就收回
func link(a: String, b: String) -> void:
	var from := a if _is_ev(a) else b
	var who := b if _is_ev(a) else a
	if links.has(brush) and links[brush].from != from: _clear(brush)
	if not links.has(brush): links[brush] = {"from": from, "who": {}, "nodes": {}}
	var l: Dictionary = links[brush]
	if l.nodes.has(wing(who)): l.nodes[wing(who)].queue_free()
	l.who[wing(who)] = who
	l.nodes[wing(who)] = wire(brush, from, who)
	l.nodes[wing(who)].modulate.a = 0.0
	create_tween().tween_property(l.nodes[wing(who)], "modulate:a", 1.0, 0.15)
	Sound.play("wire", (1.0 if brush > 0 else 1.5) * (1.335 if full(brush) else 1.0))      # 左右都连上，音往上走一步
	_clear_hint()
	# 这一色连齐了，另一色还空着，就替玩家换笔
	if full(brush) and not links.has(-brush) and brush_btn[-brush].visible and (not coach or (right(brush) and steps.any(func(x): return x.get("goal", "") == "yin"))): _brush(-brush)
	if coach: coach.refresh()


func full(pol: int) -> bool:
	return links.has(pol) and links[pol].who.size() == 2


func right(pol: int) -> bool:
	return full(pol) and p.answers.any(func(a): return a.pol == pol and a.from_id == links[pol].from and links[pol].who.values().all(func(x): return a.to_ids.has(x)))


## 教学用：这一步做到了没有
func met(goal: String) -> bool:
	return shown if goal == "sealed" else right(1 if goal == "yang" else -1)


## 教学用：是不是已经连错了。只连了一头，而且没错，不算
func off(goal: String) -> bool:
	if goal == "sealed": return not (right(1) and right(-1))
	var pol := 1 if goal == "yang" else -1
	if not links.has(pol): return false
	var a: Dictionary = p.answers.filter(func(x): return x.pol == pol)[0]
	return links[pol].from != a.from_id or not links[pol].who.values().all(func(x): return a.to_ids.has(x))


# ---------- 盖印 ----------

func submit() -> void:
	if sealed: return
	if coach and not coach.allows("sealed"): return
	if links.is_empty(): return note("尚未连线。红线与银线，至少连成一条。")
	for k in links:
		if not full(k): return note("%s须连至左右各一人，方可盖印。" % WORD[k])
	sealed = true
	held = ""
	_clear_hint()
	if coach: coach.guide.rest()
	var pols: Array = [1, -1].filter(func(k): return links.has(k))
	var out: Array = run.submit(scene_id, pols.map(func(k): return {"pol": k, "from": links[k].from, "to": links[k].who.values()}))
	tools.visible = false
	await _slam()
	main.set_heart(run.heart)
	var y := 890.0
	for i in out.size():
		await wait(0.35)
		Sound.play("truth" if out[i].ok else "snap")
		if out[i].move != 0: Sound.heart(run.heart, 0.3)
		_line(_verdict(out[i]), y)
		for n in links[pols[i]].nodes.values(): _settle_wire(n, out[i].ok)
		if out[i].ok and not file.same(): main.learn_mark(out[i].answer.mark_id)
		y += 42
	links = {}
	if file.same(): _web(out)
	speak()
	tally()
	var gain := _gain(out)
	if gain != "":
		_line("[color=#9aa5b4]%s[/color]" % gain, y)
		y += 42
	shown = true
	if coach: return coach.refresh()
	if run.can_retry(scene_id):
		_line("%s未解，可重连一次；再度有误，心劫仍会加剧。" % ("尚有一问" if file.unsolved(scene_id).size() == 1 else "两问皆"), y)
		Pal.button(result, "重新连线", Rect2(1330, 938, 200, 64), _retry)
	Pal.button(result, "收卷", Rect2(1610, 938, 170, 64), func(): done.emit(null))
	if gain != "": await teach("tip_say")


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
	Sound.play("stamp")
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


func _verdict(o: Dictionary) -> String:
	var a: Dictionary = o.answer
	var head := Words.tone(a.pol, "[k]%s[/k]" % WORD[a.pol]) + "　"
	var which := "至少一人" if a.pol > 0 and file.doc.get("crowd", false) else "其中一人"
	if o.ok and file.same(): return head + "真证：[k]%s[/k]。左右六个位置，人人都留得下它。" % file.marks[a.mark_id].name
	if o.ok: return head + "真证：[k]%s[/k]。%s与%s，%s%s。" % [file.marks[a.mark_id].name, run.people[a.to_ids[0]].name, run.people[a.to_ids[1]].name, which, "动的手" if a.pol > 0 else "布的局"]
	var why: String = "此物与%s无关" % says("off", a.pol) if not o.item else "证物无误，%s" % ("人物有一人不符" if o.who == 1 else "两名人物均不符")
	return head + "%s，%s。" % [why, "心劫向%s加剧 %d" % [Words.tone(signi(o.move), Pal.side_name(signi(o.move))), absi(o.move)] if o.move != 0 else "心劫已临失控，不再加剧"]


func _gain(out: Array) -> String:
	var n: int = out.filter(func(o): return o.ok).size()
	if n == 0: return ""
	if file.same(): return "首领的定印减少 %d 枚。六个位置都有口供，没有一句是真的。" % (n * int(run.t.truth_seals))
	var took: Array = out.filter(func(o): return o.took != "").map(func(o): return "「%s」" % run.cards[o.took].name)
	return ("%s收入牌组，" % "".join(took) if not took.is_empty() else "") + "首领的定印减少 %d 枚。%s" % [n * int(run.t.truth_seals), "有一人闭口不答，旁人各有口供，真凶必定说谎。" if out.any(func(o): return o.ok and file.mute in o.answer.to_ids) else "两名人物各有口供，真凶必定说谎。"]


## 终卷：六个位置上都是同一个人，连到谁身上都对。余下的线自己一条条接上
func _web(out: Array) -> void:
	var n := 0
	for o in out:
		if not o.ok: continue
		for who in o.answer.to_ids:
			var w := wire(o.answer.pol, o.answer.from_id, who)
			w.modulate.a = 0.0
			create_tween().tween_property(w, "modulate:a", 0.8, 0.3).set_delay(n * 0.12)
			n += 1


func _line(text: String, y: float) -> void:
	var l := Pal.rich(result, text, Vector2(90, y), 24, 1220 if not coach else 1560)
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
	var left: Array = file.unsolved(scene_id)
	for k in brush_btn: brush_btn[k].visible = left.has(k)
	tools.visible = true
	sealed = false
	shown = false
	_brush(left[0])


# ---------- 指点 ----------

## 只说该看哪一件、往哪里比，不说是谁。手里是哪支笔，就提示哪一问；盖过印，就提示怎么听口供
func advise() -> void:
	var was := hint.get_child_count() > 0
	_clear_hint()
	if was or (sealed and not shown): return
	if shown: return _tell("逐句比对口供与上方的「已知」。\n对不上的那一句，便是谎话。", TOP + ROW, Pal.FROST)
	var a: Dictionary = p.answers.filter(func(x): return x.pol == brush)[0]
	var m: Dictionary = file.marks[a.mark_id]
	var at: Rect2 = boxes[a.from_id]
	_tell("这道痕迹是[k]%s[/k]。左右各找一人，\n%s。" % [m.name, m.hint], at.position.y + (ROW if at.end.y + 180 < 880 else -ROW), Pal.side(brush))
	Hairline.corners(hint, at.grow(6), 30.0, Color(Pal.side(brush), 0.95))


func _tell(text: String, y: float, c: Color) -> void:
	# 说明牌借用旁边那张纸的位置，那张纸先退到后面去
	for e in p.evidence:
		if nodes[e.id].get_rect().has_point(Vector2(960, y + 80)): nodes[e.id].modulate.a = 0.0
	Pal.slab(hint, Rect2(742, y + 20, 436, 158))
	Pal.label(hint, "指点", Vector2(766, y + 26), 36, Pal.DISPLAY, c)
	Hairline.rule(hint, Vector2(846, y + 54), 300)
	Pal.rich(hint, text, Vector2(766, y + 84), 24, 400)


func _clear_hint() -> void:
	for c in hint.get_children(): c.free()
	for e in p.evidence: nodes[e.id].modulate.a = 1.0
