class_name VerdictScreen
extends BoardScreen
## 定案：真证和它们牵出的人摆在一张桌上，写下阳凶和阴凶两个名字，盖红印。
## 名字要有同色的真证经过才写得上去；拿不准的一栏可以空着。长桥案的阳凶可以写几个名字。
## 传了 steps 就是序章里的旧卷。
## 办后案时翻看前案的卷宗，用的也是这一页，只是不能再改。

const ROLE := {1: "阳凶", -1: "阴凶"}

var brush := 1
var pick := {1: [], -1: []}        ## 每一栏写下的名字
var rings := {1: {}, -1: {}}       ## 人物 -> 画像上的圈
var slots := {}
var state: RichTextLabel
var stamp: InkButton
var _gone := false


func build() -> void:
	table("定案")
	var shut: bool = file == run.past
	Pal.label(stage, file.doc.case.name if shut else says("write"), Vector2(310, 26), 38, Pal.HEAD)
	facts()
	history(Vector2(960, 40), 1394)
	persons()
	stage.add_child(wires)
	var all: Array = file.truth_list(false)
	var gap := 758.0 / maxf(all.size(), 3.0)
	for i in all.size(): _proof(all[i], Rect2(PAPER.position.x, TOP + i * gap, PAPER.size.x, minf(gap - 22.0, 168.0)))
	speak()
	tally()
	if shut: return _past()
	var wide := 120.0 if _many(1) else 0.0            # 四个名字要写得下
	for k in [1, -1]: slots[k] = Pal.button(stage, "", Rect2(90 if k > 0 else 560 + wide, 950, 400 + (wide if k > 0 else 0.0), 66), _brush.bind(k))
	state = Pal.rich(stage, "", Vector2(90, 894), 25, 1300)
	stamp = Pal.button(stage, "盖印定案", Rect2(1420, 950, 320, 66), seal)
	_brush(1 if _any(1) or not _any(-1) else -1)
	if not steps.is_empty():
		coach = CaseLesson.new(steps, self)
		await coach.run()
		return
	if not file.same(): Pal.button(stage, "痕迹谱", Rect2(1556, 24, 150, 56), open_rules.bind("marks")).cue = "page"
	Pal.button(stage, "规则", Rect2(1738, 24, 130, 56), open_rules).cue = "page"
	await teach("tip_names")
	if _many(1): await teach("tip_four")


## 一条真证：痕迹和它牵出的两个人。没查到的，只留一个空位
func _proof(a: Dictionary, r: Rect2) -> void:
	if not file.has_truth(a.id):
		Hairline.corners(stage, r.grow(-6), 22.0, Color(Pal.DIM, 0.35))
		Pal.label(stage, _missing(a), Vector2(r.position.x, r.get_center().y - 20), 24, Pal.SERIF, Color(Pal.DIM, 0.7), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	paper(file.item(a.from_id), r, false)
	for who in a.to_ids: wire(a.pol, a.from_id, who)


## 缺的那条真证，是没查到，还是已经无从查起
func _missing(a: Dictionary) -> String:
	if file.gone.has(a.from_id): return "%s证物已被赎走" % WORD[a.pol]
	for s in file.hours: if file.hours[s] != a.pol and a.id.begins_with(s): return "%s去的是%s，%s无从查起" % [file.desk(s).name, HOUR[-a.pol], WORD[a.pol]]
	return "尚缺一条%s真证" % WORD[a.pol]


func _spots() -> Dictionary:
	return {"evidence": Rect2(684, TOP - 10, 552, 752), "left": Rect2(38, TOP - 10, 456, 744), "right": Rect2(1426, TOP - 10, 458, 744),
		"facts": Rect2(300, 76, 1040, 46), "slots": Rect2(66, 938, 1080, 90), "slot_yang": Rect2(66, 938, 460, 90), "slot_yin": Rect2(536, 938, 460, 90),
		"state": Rect2(70, 884, 1320, 50), "stamp": Rect2(1390, 938, 430, 90)}


func _any(pol: int) -> bool:
	return file.truth_list(true).any(func(a): return a.pol == pol)


func _brush(pol: int) -> void:
	brush = pol
	_tell()


func _input_on(e: InputEvent, id: String) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and faces.has(id): choose(id)


## 这一栏能不能写几个名字
func _many(pol: int) -> bool:
	return pol > 0 and file.doc.get("crowd", false)


## 手里是哪一栏，就写哪一栏。再点同一个人，把名字涂掉
func choose(id: String) -> void:
	if _gone or file == run.past: return
	if file.caught.has(id): return note("%s已在狱中，不会再涉此案。" % run.people[id].name)
	if not file.backed(brush, id): return note("没有%s真证经过%s，此栏不能写这个名字。" % [WORD[brush], run.people[id].name])
	if pick[brush].has(id): pick[brush].erase(id)
	elif _many(brush): pick[brush].append(id)
	else: pick[brush] = [id]
	if pick[brush].has(id): Sound.brush(0.28)
	else: Sound.play("lift")
	_circle(brush)
	if not _many(brush) and not pick[brush].is_empty() and pick[-brush].is_empty() and _any(-brush) and (not coach or met("yang")): brush = -brush
	_tell()
	if coach: coach.refresh()


## 写下的名字，在画像上圈出来；涂掉的，圈也收走。同一人身兼两职时，银圈套在红圈里
func _circle(pol: int) -> void:
	for who in rings[pol].keys():
		if pick[pol].has(who): continue
		rings[pol][who].queue_free()
		rings[pol].erase(who)
	for who in pick[pol]:
		if rings[pol].has(who): continue
		var d := Vector2.ONE * (244.0 if pol > 0 else 196.0)
		var ring := Pal.ink(stage, "ring", Rect2(boxes[who].position + faces[who].position + Vector2(FACE, FACE) / 2 - d / 2, d), Pal.SEAL if pol > 0 else Color("5fa9cb"))
		ring.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
		ring.z_index = 2
		rings[pol][who] = ring
		create_tween().tween_method(Pal.uniform.bind(ring.material, "fill"), 0.0, 1.0, 0.28)


## 翻看前案：当时写了谁，判中没有
func _past() -> void:
	pick = {1: file.written(1), -1: file.written(-1)}
	var x := 90.0
	for k in [1, -1]:
		_circle(k)
		var end := "判错"
		if file.named(k): end = "判中，已入狱" if k < 0 or not file.crowd() else "判中，具结放还"
		elif file.hit(k): end = "写中，没有写全"
		var l := Pal.label(stage, "%s　%s" % [ROLE[k], "未写" if pick[k].is_empty() else "%s，%s" % [Words.names(run, pick[k]), end]], Vector2(x, 962), 28, Pal.HEAD, Pal.side(k))
		x += maxf(550.0, l.get_minimum_size().x + 50.0)
	Pal.button(stage, "返回此案", Rect2(1420, 950, 320, 66), func(): done.emit(null))


## 盖下去会怎样，写名字的时候就说清楚。前案写错写漏，都会在后案里讨回来
func _tell() -> void:
	for k in slots:
		slots[k].text = "%s：%s" % [ROLE[k], Words.names(run, pick[k]) if not pick[k].is_empty() else ("未写" if _any(k) else "无真证，只能空着")]
		slots[k].mark(k == brush, TINT[k])
	var empty: Array = [1, -1].filter(func(k): return pick[k].is_empty())
	var front: bool = run.has_next()
	var n: int = pick[1].size()
	var text := "两栏俱已写定。盖印之后，判中的人入狱，罪证收入牌组。" if front else "两栏俱已写定。盖印即结案，写错便是错案。"
	if empty.size() == 2: text = "两栏俱空。此时盖印，此案搁下，真凶都会在后案现身。" if front else "两栏俱空。此时盖印，案子悬而不结：真凶不变，真证留到下一局接着查。"
	elif n > 1 and n != 4: text = "阳凶一栏写了 %d 人。动手的或是一人，或是四人，这一栏还没有写对。" % n
	elif empty.size() == 1: text = ("[k]%s[/k]一栏尚空。此时盖印，漏掉的人会在后案现身。" if front else "[k]%s[/k]一栏尚空。此时盖印，案子就此了结，漏掉的人不再追查。") % ROLE[empty[0]]
	elif n == 4: text = "两栏俱已写定。法不责众：盖印之后，布局的人入狱，其余的具结放还。"
	if file.same():
		text = ["两栏写的都是你。盖印之后，终卷了结。", "还有一栏空着。", "两栏都空着。你知道该写谁。"][empty.size()]
		if not (_any(1) and _any(-1)): text = "还缺一条真证，名字写不全。两栏空着盖印，终卷搁下，真证留到下一回。"
	state.text = Words.fill(text)


## 教学用：这一步做到了没有
func met(goal: String) -> bool:
	if goal == "accused": return _gone
	var k := 1 if goal == "yang" else -1
	return pick[k] == file.culprits(k)


func off(goal: String) -> bool:
	if goal == "accused": return not (met("yang") and met("yin"))
	var k := 1 if goal == "yang" else -1
	return not pick[k].is_empty() and not met(goal)


func seal() -> void:
	if _gone: return
	if coach and not coach.allows("accused"): return
	if file.same() and pick[1].is_empty() != pick[-1].is_empty(): return note("还有一栏空着。你知道该写谁。" if _any(1) and _any(-1) else "还缺一条真证，这一栏只能先空着。")
	_gone = true
	stamp.visible = false
	if coach:
		coach.refresh()
		coach.guide.rest()
	if not pick[1].is_empty() or not pick[-1].is_empty():
		var e := Signing.of({1: _written(1), -1: _written(-1)})
		add_child(e)
		await e.play()
	var all: Array = pick[1] + pick[-1].filter(func(who): return not pick[1].has(who))
	if file.same() and not all.is_empty(): all += file.culprits(1).filter(func(who): return not all.has(who))      # 六个位置都是一个人
	for i in all.size():
		if all.size() > 2 and i < all.size() - 1:      # 几方印接连落下，不等前一方散尽
			_slam(all[i])
			await wait(0.26)
		else: await _slam(all[i])
	await wait(0.9)
	done.emit(run.accuse(pick[1], pick[-1]))


## 落到纸上的名字：只有一个人写全名，几个人写简称；终卷写的是自己
func _written(pol: int) -> Array:
	var who: Array = pick[pol]
	if file.same() and not who.is_empty(): return [file.doc.case.sign]
	return who.map(func(id): return run.people[id].name if who.size() == 1 else run.people[id].short)


func _slam(who: String) -> void:
	var at: Vector2 = boxes[who].position + faces[who].position
	var s := Pal.ink(stage, "seal_guilty", Rect2(at + Vector2(18, 18), Vector2(180, 180)), Color.WHITE)
	s.self_modulate = Pal.SEAL
	s.z_index = 3
	s.pivot_offset = Vector2(90, 90)
	s.scale = Vector2.ONE * 3.0
	s.rotation = -0.2
	s.modulate = Color(1.5, 1.5, 1.5, 0.0)
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.12)
	tw.tween_callback(Sound.play.bind("stamp"))
	tw.tween_callback(shake.bind(22.0))
	tw.tween_callback(vfx.bind("burst", at + Vector2(FACE, FACE) / 2, 560.0, 0.0, Pal.YANG * 1.5, 0.6))
	tw.tween_interval(0.35)
	await tw.finished
