class_name DuelScreen
extends Screen
## 天平博弈台。规则全在 core/duel.gd；这里只负责摆牌，再照事件流把结果演出来。

const SLOT_POS := [Vector2(794, 742), Vector2(960, 742), Vector2(1126, 742)]
const PIVOT := Vector2(960, 272)
const FORM_ART := {0: "hero_calm", 1: "hero_yang", -1: "hero_yin"}
const FORM_NAME := {1: "走火入魔", -1: "冰心化傀"}

var run
var foe_id: String
var d                              ## core/duel.gd
var cursor := 0
var busy := true
var auto: Callable                 ## 自动测试用：替玩家出牌

var hero: Actor
var foe: Actor
var beam: BalanceScale
var hand_box := Control.new()
var cards: Array = []
var slot_cards: Array = [null, null, null]
var slot_pics: Array = []
var heart_bar: HeartBar
var tilt_num: Label
var verdict: Label
var yang_num: Label
var yin_num: Label
var seal_row := Control.new()
var spirit_row: Label
var foe_side: Label
var form_note: Label
var settle_btn: TextureButton
var settle_label: Label
var tip: Label
var shown_pol := 1


func build() -> void:
	var boss := foe_id == "wuchang"
	backdrop(load("res://assets/03_Stages_and_Scenes/%s.webp" % ("observatory" if boss else "stage_bridge")), 0.55 if boss else 0.18, true)
	cursor = run.log.size()
	d = run.start_duel(foe_id)
	shown_pol = d.pol

	var f: Dictionary = d.foe
	hero = _actor(FORM_ART[0], Vector2(300, 862), 590, 1, 1, 0)
	foe = _actor(f.art, Vector2(1612, 862), f.height, -1, d.pol, f.lift)
	beam = preload("res://scenes/balance_scale.tscn").instantiate()
	beam.position = PIVOT
	beam.scale = Vector2.ONE * 1.12
	stage.add_child(beam)

	heart_bar = HeartBar.new()
	heart_bar.position = Vector2(560, 18)
	stage.add_child(heart_bar)
	heart_bar.show_value(d.heart, false)

	# 左上：自己
	Pal.rim(Pal.label(stage, "织墨行者", Vector2(52, 34), 34, Pal.DISPLAY))
	spirit_row = Pal.label(stage, "", Vector2(52, 82), 26, Pal.BOLD)
	form_note = Pal.label(stage, "", Vector2(52, 122), 22, Pal.UI, Pal.DIM, 400)
	# 右上：对手
	Pal.rim(Pal.label(stage, f.name, Vector2(1368, 34), 34, Pal.DISPLAY, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT))
	foe_side = Pal.label(stage, "", Vector2(1368, 82), 22, Pal.BOLD, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	seal_row.position = Vector2(1868, 122)
	stage.add_child(seal_row)
	Pal.rim(Pal.label(stage, f.text, Vector2(1368, 172), 22, Pal.UI, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT))
	for l in [spirit_row, form_note, foe_side]: Pal.rim(l)
	_seals(d.seals)

	tilt_num = Pal.label(stage, "0", Vector2(860, 352), 62, Pal.NUM, Pal.FROST, 200, HORIZONTAL_ALIGNMENT_CENTER)
	tilt_num.add_theme_color_override("font_outline_color", Pal.INK)
	tilt_num.add_theme_constant_override("outline_size", 22)
	tilt_num.z_index = 5
	yang_num = _pan_label(Vector2(470, 218), 1)
	yin_num = _pan_label(Vector2(1250, 218), -1)
	verdict = Pal.label(stage, "", Vector2(510, 124), 26, Pal.BOLD, Pal.FROST, 900, HORIZONTAL_ALIGNMENT_CENTER)
	verdict.add_theme_color_override("font_outline_color", Pal.INK)
	verdict.add_theme_constant_override("outline_size", 14)

	for i in 3:
		var s := Pal.pic(stage, Pal.tex("slot"), Rect2(SLOT_POS[i] - Vector2(70, 70), Vector2(140, 140)))
		s.mouse_filter = Control.MOUSE_FILTER_STOP
		s.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: _slot_click(i))
		slot_pics.append(s)
	stage.add_child(hand_box)

	settle_btn = TextureButton.new()
	settle_btn.texture_normal = Pal.tex("seal_red")
	settle_btn.ignore_texture_size = true
	settle_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	settle_btn.position = Vector2(1588, 892)
	settle_btn.size = Vector2(172, 172)
	settle_btn.pivot_offset = Vector2(86, 86)
	settle_btn.pressed.connect(settle)
	settle_btn.mouse_entered.connect(func(): if not busy: create_tween().tween_property(settle_btn, "scale", Vector2.ONE * 1.08, 0.12))
	settle_btn.mouse_exited.connect(func(): create_tween().tween_property(settle_btn, "scale", Vector2.ONE, 0.12))
	stage.add_child(settle_btn)
	settle_label = Pal.label(settle_btn, "落定", Vector2(0, 55), 46, Pal.DISPLAY, Pal.FROST, 172, HORIZONTAL_ALIGNMENT_CENTER)
	settle_label.add_theme_color_override("font_outline_color", Pal.INK)
	settle_label.add_theme_constant_override("outline_size", 16)
	tip = Pal.label(stage, "", Vector2(52, 900), 24, Pal.UI, Pal.FROST, 380)
	Pal.rim(tip)
	_sync_status(d.spirit if d.form == 0 else d.spirit + 1)

	hero.enter()
	await foe.enter()
	await _play()


func _actor(art: String, pos: Vector2, h: float, facing: int, pol: int, lift: float) -> Actor:
	var a: Actor = preload("res://scenes/actor.tscn").instantiate()
	a.position = pos
	stage.add_child(a)
	a.setup(load("res://assets/02_Characters_and_Enemies/%s.webp" % art), h, facing, pol, lift)
	return a


func _pan_label(pos: Vector2, p: int) -> Label:
	var l := Pal.label(stage, "", pos, 40, Pal.NUM, Pal.side(p), 200, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", 14)
	return l


# ---------- 手牌与卦槽 ----------

func _deal() -> void:
	for c in cards: c.queue_free()
	for c in slot_cards:
		if c != null: c.queue_free()
	cards = []
	slot_cards = [null, null, null]
	for id in d.hand:
		cards.append(_new_card(id, Vector2(1500, 1100)))
	_fan()
	_update()


func _new_card(id: String, from: Vector2) -> CardView:
	var c := CardView.make(d.cards[id])
	c.position = from
	c.scale = Vector2.ONE * 0.4
	c.picked.connect(func(v): _place(v, _free_slot()))
	c.dropped.connect(_drop)
	hand_box.add_child(c)
	return c


func _fan() -> void:
	var n := cards.size()
	var gap := minf(196.0, 980.0 / maxi(n, 1))
	for i in n:
		var x := i - (n - 1) / 2.0
		cards[i].rest_scale = 0.76
		cards[i].place_at(Vector2(960 + x * gap - 135, 786 + absf(x) * absf(x) * 5), x * 0.025)
		cards[i].lock(not d.can_place(cards[i].id))
		hand_box.move_child(cards[i], i)


func _free_slot() -> int:
	for i in 3:
		if d.slots[i] == null and i != d.jammed: return i
	return -1


func _drop(v: CardView, at: Vector2) -> void:
	var p := at - stage.global_position
	for i in 3:
		if p.distance_to(SLOT_POS[i]) < 110.0 and _place(v, i): return
	if p.y < 640.0 and _place(v, _free_slot()): return
	_fan()


func _place(v: CardView, slot: int) -> bool:
	if busy or slot < 0: return false
	if not d.place(d.hand.find(v.id), slot):
		_fan()
		return false
	cards.erase(v)
	slot_cards[slot] = v
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.rest_scale = 0.3
	v.z_index = 2
	v.place_at(SLOT_POS[slot] - Vector2(135, 191), 0.0, 0.2)
	_fan()
	_update()
	var p: int = d.preview().chips[slot].p
	if p != 0: beam.drop(p)
	return true


## 点槽里的筹：面具先翻面，再点收回；别的直接收回。
func _slot_click(i: int) -> void:
	if busy or slot_cards[i] == null: return
	if not d.slots[i].flip and d.flip(i):
		var v: CardView = slot_cards[i]
		var tw := create_tween()
		tw.tween_property(v, "scale:x", 0.0, 0.08)
		tw.tween_callback(func(): v.modulate = Color(1.3, 0.75, 0.75))
		tw.tween_property(v, "scale:x", 0.3, 0.08)
		_update()
		return
	d.take_back(i)
	var v: CardView = slot_cards[i]
	slot_cards[i] = null
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	v.modulate = Color.WHITE
	v.z_index = 0
	cards.append(v)
	_fan()
	_update()


## 天平、读数、预告全都照 preview() 摆：看到的就是落定的结果。
func _update() -> void:
	var v: Dictionary = d.preview()
	var chips: Array = []
	if v.push != 0: chips.append({"p": signi(v.push), "w": absi(v.push), "foe": true})
	for c in v.chips:
		if c != null: chips.append({"p": c.p, "w": c.w, "foe": false})
	beam.fill(chips)
	beam.lean_to(v.tilt / float(d.limit()))
	_numbers(v.tilt)
	var sum := {1: 0, -1: 0}
	for c in chips:
		if c.p != 0: sum[c.p] += c.w
	yang_num.text = "阳 %d" % sum[1]
	yin_num.text = "阴 %d" % sum[-1]
	for i in 3:
		slot_pics[i].modulate = Color(0.35, 0.35, 0.4) if i == d.jammed else Color.WHITE
	var need := "　余势 %s" % _signed(d.carry) if d.carry != 0 else ""
	match v.result:
		"overturn": _verdict("落定即倾覆", Pal.side(signi(v.tilt)))
		"taiji": _verdict("落定即太极反噬", Pal.FROST)
		"struck": _verdict("当心：会被它压翻", Pal.YANG_TEXT)
		_:
			if d.form != 0: _verdict("往哪边压到 %d 都算倾覆%s" % [d.limit(), need], Pal.side(d.form))
			else: _verdict("压到%s %d 倾覆它；阴阳都出且归零，太极反噬%s" % [Pal.side_name(-d.pol), d.limit(), need], Pal.FROST)


func _verdict(text: String, color: Color) -> void:
	verdict.text = text
	verdict.add_theme_color_override("font_color", color)


func _signed(n: int) -> String:
	return "0" if n == 0 else "%s %d" % [Pal.side_name(signi(n)), absi(n)]


func _numbers(tilt: int) -> void:
	tilt_num.text = str(absi(tilt))
	tilt_num.add_theme_color_override("font_color", Pal.side(signi(tilt)))


func _seals(n: int) -> void:
	for c in seal_row.get_children(): c.queue_free()
	for i in n:
		Pal.pic(seal_row, Pal.tex("seal_red"), Rect2(-(i + 1) * 40, 0, 38, 38))


func _sync_status(spirit: int) -> void:
	spirit_row.text = "神识 " + "◆".repeat(spirit) + "◇".repeat(maxi(0, int(run.t.spirit) - spirit))
	foe_side.text = "站%s　承重 %d" % [Pal.side_name(shown_pol), d.limit()]
	foe_side.add_theme_color_override("font_color", Pal.side(shown_pol))
	match d.form:
		1: form_note.text = "走火入魔：阳筹翻倍，出不了阴筹。还剩 %d 回合" % d.form_left
		-1: form_note.text = "冰心化傀：阴筹加 1，敌方被冻住，出不了阳筹。还剩 %d 回合" % d.form_left
		_: form_note.text = ""
	form_note.add_theme_color_override("font_color", Pal.side(d.form))


# ---------- 照事件流演 ----------

func settle() -> void:
	if busy: return
	busy = true
	settle_btn.scale = Vector2.ONE * 1.3
	create_tween().tween_property(settle_btn, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	d.settle()
	await _play()


func _play() -> void:
	busy = true
	var last := "carry"
	var side := 1
	while cursor < run.log.size():
		var e: Dictionary = run.log.events[cursor]
		var p: Dictionary = e.payload
		cursor += 1
		match e.type:
			"settle":
				last = p.result
				side = signi(p.tilt)
				if p.result in ["overturn", "struck"]:
					await beam.slam(side)
					shake(10)
				else: await wait(0.18)
			"break": await _show_break(p, side)
			"struck": await _show_struck(p.pol)
			"heart":
				heart_bar.show_value(p.now)
				main.set_heart(p.now)
				await wait(0.22)
			"swap":
				shown_pol = p.pol
				foe.swap_side(p.pol)
				_sync_status(d.spirit)
				vfx("array", foe.position + Vector2(0, -400), 620, 0.0, Color(1.1, 1.1, 1.1), 0.7)
				await wait(0.35)
			"spirit": _sync_status(p.left)
			"form":
				main.set_heart(p.form * 6)
				heart_bar.show_value(p.form * 6)
				banner(FORM_NAME[p.form], Pal.side(p.form), 0.7)
				vfx("burst", hero.position + Vector2(0, -300), 760, 0.0, Pal.side(p.form) * 1.5, 0.6)
				_sync_status(d.spirit)
				await hero.transform_to(load("res://assets/02_Characters_and_Enemies/%s.webp" % FORM_ART[p.form]), p.form)
			"form_end":
				heart_bar.show_value(0 if p.saved else p.form * 2)
				main.set_heart(0 if p.saved else p.form * 2)
				_sync_status(d.spirit)
				await hero.transform_to(load("res://assets/02_Characters_and_Enemies/hero_calm.webp"), 1, true)
			"turn":
				_sync_status(d.spirit)
				if p.push != 0:
					foe.press()
					beam.drop(signi(p.push))
				_deal()
				_tips(p.turn)
				await wait(0.3)
			"duel_end": await _finish(p.win)
	busy = d.over != ""
	if not busy and auto.is_valid(): auto.call_deferred(self)


func _show_break(p: Dictionary, side: int) -> void:
	var at := foe.position + Vector2(0, -foe.tall * 0.5 - foe.lift)
	hero.pol = side if p.by == "overturn" else 1
	if p.by == "overturn":
		hero.attack(560.0)
		await hero.struck
		vfx("slash" if side > 0 else "crescent", at + Vector2(-30, 0), 760, 0.1 if side > 0 else -0.25)
		vfx("burst", at, 560, 0.4, Pal.side(side) * 1.4, 0.5)
		banner("倾覆", Pal.side(side), 0.45)
		foe.hit(1.2)
		shake(20)
	else:
		hero.cast()
		await hero.struck
		vfx("array", PIVOT + Vector2(0, 170), 900, 0.0, Color(1.4, 1.4, 1.4), 0.8)
		banner("太极", Pal.FROST, 0.4)
		await wait(0.18)
		vfx("crescent", at, 560, -0.2)
		vfx("slash", at, 560, 0.2)
		foe.hit(0.8)
	_seals(p.left)
	await wait(0.75)


func _show_struck(pol: int) -> void:
	foe.attack(520.0)
	await foe.struck
	var at := hero.position + Vector2(0, -hero.tall * 0.5)
	vfx("slash" if pol > 0 else "crescent", at, 700, PI)
	hero.hit(1.2)
	shake(20)
	banner("压翻", Pal.side(pol), 0.35)
	await wait(0.7)


func _finish(win: bool) -> void:
	for c in cards: c.place_at(c.position + Vector2(0, 360), 0.0, 0.3)
	if win:
		banner("定印尽破", Pal.YANG, 0.6)
		await foe.die()
	else:
		main.set_heart(d.heart)
		banner("失魂", Pal.side(signi(d.heart)), 0.8)
		await hero.die()
	await wait(0.5)
	run.end_duel()
	done.emit(win)


## 第一场教三句话，之后不再出现。
func _tips(turn: int) -> void:
	tip.text = ""
	if run.path.size() > 1 or foe_id == "wuchang": return
	match turn:
		1: tip.text = "敌方先往一边压。把牌拖进卦槽，或点一下，天平会马上动给你看。"
		2: tip.text = "两条路：往反方向一口气压翻它；或者阴阳都出，让天平正好归零。"
		3: tip.text = "倾覆破印多，但心劫会往那边偏；太极破印少，能把心劫拉回来。"
