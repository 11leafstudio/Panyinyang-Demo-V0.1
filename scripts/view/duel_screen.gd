class_name DuelScreen
extends Screen
## 天平对决。规则全在 core/duel.gd；这里只负责摆牌，再照事件流把结果演出来。
## 左上是自己，右上是敌方，正上方的标尺写着本回合的目标。
## 传了 lesson 就是序章的教学对决，由 Lesson 一步步带着打；传了 trial 就是动作台的试牌，写的是哪张牌；
## 传了 reel 就是演出台，只放首领的一段演出，不开打。

const Advisor := preload("res://core/advisor.gd")
const Trial := preload("res://scripts/trial.gd")
const SLOT_POS := [Vector2(794, 742), Vector2(960, 742), Vector2(1126, 742)]
const PIVOT := Vector2(960, 272)
const FORM_ART := {0: "hero_calm", 1: "hero_yang", -1: "hero_yin"}
const FORM_NAME := {1: "走火入魔", -1: "冰心化傀"}
const FORM_TEXT := {1: "阳牌重量翻倍，阴牌封锁", -1: "敌方停止施压，阴牌重量 +1，阳牌封锁"}
const IDLE := 20.0                 ## 多久没出牌，“指点”就亮一亮

var run
var foe_id := ""
var lesson := {}
var trial := ""
var reel := ""
var coach: Lesson
var d                              ## core/duel.gd
var cursor := 0
var busy := true
var auto: Callable                 ## 自动测试用：替玩家出牌

var hero: Actor
var foe: Actor
var beam: BalanceScale
var gauge := TiltGauge.new()
var outcome: RichTextLabel
var tilt_num: Label
var dial := GuaDial.new()
var mark := GuaMark.new()
var chart: Control                 ## 悬停时弹出的八卦表
var hand_box := Control.new()
var cards: Array = []
var slot_cards: Array = [null, null, null]
var slot_pics: Array = []
var slot_notes: Array = []         ## 槽底下的小字：这张牌眼下是哪种用法
var slot_inks: Array = []          ## 小字底下垫的一笔墨
var heart_bar := HeartBar.new()
var spirit_row: SpiritRow
var form_note: Label
var foe_side: Label
var next_push: Label
var quirk: RichTextLabel
var seal_row := Control.new()
var seal_pics: Array = []
var seal_drop := 0.0               ## 定印排成两行时，底下的字往下让多少
var settle_btn: TextureButton
var settle_ring: TextureRect
var tools := Control.new()
var tip_btn: InkButton
var advice := Control.new()
var hint: Array = []               ## “指点”推荐的牌
var idle := Timer.new()
var shown_pol := 1
var shown_seals := 0
var _mark_tw: Tween


func build() -> void:
	var boss: bool = lesson.is_empty() and foe_id == run.boss()
	var place := Place.BRIDGE
	if boss: place = run.file.doc.stage_id
	elif foe_id != "": place = run.file.doc.field_id      # 教学和试牌没有写对手，留在长桥上
	at_place(place, Place.of(place).dim)
	bands(230.0, 330.0)
	cursor = run.log.size()
	if trial != "": run.duel = Trial.new(run, trial)
	elif lesson.is_empty(): run.start_duel(foe_id)
	else: run.start_lesson(lesson)
	d = run.duel
	shown_pol = d.pol
	var f: Dictionary = d.foe
	hero = _actor(FORM_ART[0], Vector2(300, 862), 590, 1, 1, 0)
	foe = _actor(foe_art(), Vector2(1612, 862), f.height, -1, d.pol, f.lift)
	foe.sprite.flip_h = f.quirk == "self"            # 对面站着的是自己，照镜子一样转过来
	_build_table()
	_build_self()
	_build_foe(f)
	_sync_status(d.spirit if d.form == 0 else d.spirit + 1)
	if not lesson.is_empty():
		coach = Lesson.new(lesson, self)
		hush = true
		tools.visible = false
		next_push.visible = false
		for x in [heart_bar, spirit_row]: x.visible = lesson.show.has("heart")
		gauge.taiji = lesson.show.has("taiji")
		for x in [mark, dial]: x.visible = lesson.show.has("gua")

	if trial != "": _trial_tools()
	if reel != "":
		match reel:
			"enter": await _entrance()
			"fall": await _downfall()
			_: await _turning(1 if reel == "yang" else -1)
		await wait(0.6)
		done.emit("")
		return
	if boss: await _entrance()
	else:
		Sound.play("swap", 0.8)
		hero.enter()
		await foe.enter()
	if coach: await banner(lesson.name, Pal.FROST, 0.5, "序章")
	elif d.seals < int(f.seals): await _show_truths(int(f.seals) - d.seals)
	if boss: await _speak(int(f.seals) + 1, int(f.seals))
	await _play()


## 首领登场：先放一段演出，放完它已经站在台上，主角再入场
func _entrance() -> void:
	var e := Entrance.of(self)
	add_child(e)
	await e.play()
	if foe_id != "self": await hero.enter()


## 试牌时多出来的几颗钮：拨心劫，和换一张牌试
func _trial_tools() -> void:
	for p in [1, -1]:
		Pal.button(stage, "心劫向%s 1" % Pal.side_name(p), Rect2(48 if p > 0 else 262, 246, 200, 52), func():
			if busy: return
			d.lean(p)
			heart_bar.show_value(d.heart)
			_update(), 24)
	Pal.button(stage, "换一张牌", Rect2(48, 914, 334, 60), func(): if not busy: done.emit(false))


func _actor(art: String, pos: Vector2, h: float, facing: int, pol: int, lift: float) -> Actor:
	var a: Actor = preload("res://scenes/actor.tscn").instantiate()
	a.position = pos
	stage.add_child(a)
	a.setup(load("res://assets/02_Characters_and_Enemies/%s.webp" % art), h, facing, pol, lift)
	return a


## 对手用哪张立绘。对面站着的是自己时，看他在哪一侧
func foe_art() -> String:
	return FORM_ART[d.pol] if d.foe.quirk == "self" else d.foe.art


func _build_self() -> void:
	Pal.label(stage, "织墨行者", Vector2(48, 12), 50, Pal.DISPLAY)
	Pal.sub(stage, "INK WEAVER", Vector2(250, 40))
	spirit_row = SpiritRow.make(stage, Vector2(52, 78))
	heart_bar.position = Vector2(44, 148)
	stage.add_child(heart_bar)
	heart_bar.show_value(d.heart, false)
	form_note = Pal.label(stage, "", Vector2(52, 232), 22, Pal.UI, Pal.DIM, 440)
	Pal.rim(form_note)
	Term.over(self, Rect2(44, 74, 300, 36), "term_spirit")
	Term.over(self, Rect2(44, 114, 470, 110), "term_heart")


func _build_foe(f: Dictionary) -> void:
	Pal.label(stage, f.name, Vector2(1368, 12), 50, Pal.DISPLAY, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	var x := 1850.0 - Pal.DISPLAY.get_string_size(f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x - Pal.TECH.get_string_size(f.en, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if x > 1400.0: Pal.sub(stage, f.en, Vector2(x, 40))
	foe_side = Pal.label(stage, "", Vector2(1368, 78), 25, Pal.BOLD, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	var total := int(f.seals)
	var per := total if total <= 10 else ceili(total / 2.0)
	seal_drop = 38.0 if total > per else 0.0
	seal_row.position = Vector2(1868 - per * 38, 120)
	stage.add_child(seal_row)
	Pal.rim(Pal.label(seal_row, "定印", Vector2(-66, 3), 25, Pal.BOLD))
	for i in total:
		var s := Pal.ink(seal_row, "seal_ding", Rect2(i % per * 38, i / per * 38, 37, 37), Color.WHITE)
		s.self_modulate = Pal.SEAL * 1.15
		seal_pics.append(s)
	_seals(total)
	next_push = Pal.label(stage, "", Vector2(1368, 168 + seal_drop), 23, Pal.BOLD, Pal.FROST, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	quirk = Pal.rich(stage, "[right]%s[/right]" % f.text, Vector2(1368, 206 + seal_drop), 22, 500)
	quirk.visible = f.quirk != ""
	for l in [foe_side, next_push, quirk]: Pal.rim(l)
	Term.over(self, Rect2(1868 - per * 38 - 70, 116, per * 38 + 70, 44 + seal_drop), "term_seals")
	Term.over(self, Rect2(1630, 164 + seal_drop, 240, 34), "term_next")


func _build_table() -> void:
	dial.trigrams = run.trigrams
	dial.signs = d.signs
	dial.position = PIVOT
	stage.add_child(dial)
	beam = preload("res://scenes/balance_scale.tscn").instantiate()
	beam.position = PIVOT
	beam.scale = Vector2.ONE * 1.12
	stage.add_child(beam)
	gauge.position = Vector2(500, 14)
	stage.add_child(gauge)
	Term.over(self, Rect2(500, 14, TiltGauge.W, TiltGauge.H), "term_gauge")
	outcome = Pal.rich(stage, "", Vector2(500, 122), 27, TiltGauge.W)
	tilt_num = Pal.label(stage, "0", Vector2(860, 358), 50, Pal.BOLD, Pal.FROST, 200, HORIZONTAL_ALIGNMENT_CENTER)
	tilt_num.z_index = 5
	for p in [1, -1]: Pal.rim(Pal.label(stage, Pal.side_name(p), Vector2(960 - p * 372 - 50, 204), 68, Pal.DISPLAY, Pal.side(p), 100, HORIZONTAL_ALIGNMENT_CENTER))
	for l in [outcome, tilt_num]: Pal.rim(l, 14)

	for i in 3:
		Pal.label(stage, ["初", "中", "上"][i], SLOT_POS[i] - Vector2(40, 34), 50, Pal.DISPLAY, Color(Pal.FROST, 0.3), 80, HORIZONTAL_ALIGNMENT_CENTER)
		var s := Pal.ink(stage, "ring_thin", Rect2(SLOT_POS[i] - Vector2(84, 84), Vector2(168, 168)), Color.WHITE)
		s.self_modulate = Color(Pal.FROST, 0.6)
		s.pivot_offset = Vector2(84, 84)
		s.rotation = i * 2.1
		s.mouse_filter = Control.MOUSE_FILTER_STOP
		s.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: _slot_click(i))
		slot_pics.append(s)
	stage.add_child(hand_box)
	for i in 3:
		slot_inks.append(Pal.ink(stage, "stroke_s", Rect2(SLOT_POS[i] + Vector2(-112, 38), Vector2(238, 38)), Color(Pal.INK, 0.95)))
		slot_inks[i].z_index = 6
		slot_notes.append(Pal.label(stage, "", SLOT_POS[i] + Vector2(-110, 42), 22, Pal.BOLD, Pal.YIN, 220, HORIZONTAL_ALIGNMENT_CENTER))
		Pal.rim(slot_notes[i], 14).z_index = 6      # 压在槽里那张牌的下沿
	mark.position = Vector2(478, 640)
	mark.mouse_filter = Control.MOUSE_FILTER_STOP
	mark.mouse_entered.connect(_open_chart)
	mark.mouse_exited.connect(_close_chart)
	stage.add_child(mark)

	# 落定：一方朱印，背后一圈淡墨慢慢转
	settle_ring = Pal.ink(stage, "ring", Rect2(1540, 830, 268, 268), Color(Pal.FROST, 0.3))
	settle_ring.pivot_offset = Vector2(134, 134)
	create_tween().set_loops().tween_property(settle_ring, "rotation", TAU, 30.0).from(0.0)
	settle_btn = TextureButton.new()
	settle_btn.texture_normal = Pal.kit("seal_settle")
	settle_btn.self_modulate = Pal.SEAL * 1.1
	settle_btn.ignore_texture_size = true
	settle_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	settle_btn.position = Vector2(1612, 868)
	settle_btn.size = Vector2(124, 192)
	settle_btn.pivot_offset = Vector2(62, 96)
	settle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	settle_btn.pressed.connect(settle)
	settle_btn.mouse_entered.connect(func(): if not busy: _lift(1.07, 0.75))
	settle_btn.mouse_exited.connect(_lift.bind(1.0, 0.3))
	stage.add_child(settle_btn)
	Term.tie(self, settle_btn, "term_settle")

	stage.add_child(tools)
	Pal.button(tools, "规则", Rect2(48, 988, 160, 60), _open_rules).cue = "page"
	tip_btn = Pal.button(tools, "指点", Rect2(222, 988, 160, 60), advise)
	stage.add_child(advice)
	idle.one_shot = true
	idle.timeout.connect(_remind)
	add_child(idle)


func _lift(k: float, ring: float) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(settle_btn, "scale", Vector2.ONE * k, 0.12)
	tw.tween_property(settle_ring, "modulate:a", ring, 0.12)


# ---------- 手牌与卦槽 ----------

func _deal() -> void:
	for c in cards: c.queue_free()
	for i in 3:
		if slot_cards[i] == null or d.slots[i] != null: continue      # 留在槽里的那张，画面也不动它
		slot_cards[i].queue_free()
		slot_cards[i] = null
	cards = []
	for id in d.hand:
		cards.append(_new_card(id, Vector2(1500, 1100)))
	Sound.play("deal", 1.0, 0.0, 0.12)
	_fan()
	_update()


func _new_card(id: String, from: Vector2) -> CardView:
	var c := CardView.make(d.cards[id])
	c.position = from
	c.scale = Vector2.ONE * 0.4
	c.picked.connect(_pick)
	c.dropped.connect(_drop)
	hand_box.add_child(c)
	return c


func _fan() -> void:
	var n := cards.size()
	var gap := minf(196.0, 980.0 / maxi(n, 1))
	for i in n:
		var x := i - (n - 1) / 2.0
		cards[i].rest_scale = 0.7
		cards[i].place_at(Vector2(960 + x * gap - 135, 762 + absf(x) * absf(x) * 5), x * 0.025)
		cards[i].lock(not d.can_place(cards[i].id))
		hand_box.move_child(cards[i], i)


func _pick(v: CardView) -> void:
	if v in slot_cards: _slot_click(slot_cards.find(v))
	else: _place(v, _free_slot())


func _free_slot() -> int:
	for i in 3:
		if d.slots[i] == null and i != d.jammed: return i
	return -1


## 手牌拖进卦槽；槽里已有的牌，拖到另一格对调，拖出去就是收回。
func _drop(v: CardView, at: Vector2) -> void:
	var p := at - stage.global_position
	var from := slot_cards.find(v)
	for i in 3:
		if p.distance_to(SLOT_POS[i]) > 84.0: continue
		if from >= 0:
			_swap(from, i)
			return
		if slot_cards[i] != null and not busy and i != d.jammed and d.can_place(v.id): _take_back(i)
		if _place(v, i): return
	if from >= 0:
		if busy: _seat(from)
		else: _take_back(from)
		return
	if p.y < 640.0 and _place(v, _free_slot()): return
	_fan()


## 换一换次序，卦就变了
func _swap(a: int, b: int) -> void:
	if not busy and d.swap(a, b):
		var v = slot_cards[a]
		slot_cards[a] = slot_cards[b]
		slot_cards[b] = v
		Sound.play("place", 1.1, -3.0)
		_update()
	for i in [a, b]: if slot_cards[i] != null: _seat(i)


func _seat(slot: int) -> void:
	slot_cards[slot].z_index = 2
	slot_cards[slot].place_at(SLOT_POS[slot] - Vector2(135, 191), 0.0, 0.2)


func _place(v: CardView, slot: int) -> bool:
	if busy or slot < 0: return false
	if not d.place(d.hand.find(v.id), slot):
		_fan()
		return false
	cards.erase(v)
	slot_cards[slot] = v
	v.glow(false)
	v.rest_scale = 0.32
	v.brief(true)
	_seat(slot)
	_fan()
	_update()
	var c: Dictionary = d.preview().chips[slot]
	if c.p != 0: beam.drop(c.p)
	Sound.play("place", maxf(1.14 - 0.05 * c.w, 0.8))      # 越重的牌，落得越沉
	return true


## 点槽里的牌：有几种用法的先换用法，都看过一遍再点才收回；别的直接收回。
func _slot_click(i: int) -> void:
	if busy or slot_cards[i] == null: return
	if not d.flip(i): return _take_back(i)
	_seat(i)
	var v: CardView = slot_cards[i]
	var tw := create_tween()
	tw.tween_property(v, "scale:x", 0.0, 0.08)
	if d.cards[v.id].effect == "flip": tw.tween_callback(func(): v.modulate = Color(1.3, 0.75, 0.75))
	tw.tween_property(v, "scale:x", v.rest_scale, 0.08)
	_update()


func _take_back(i: int) -> void:
	var v: CardView = slot_cards[i]
	if not d.take_back(i):           # 上回合留下来的，拔不动
		_seat(i)
		v.nudge()
		return
	slot_cards[i] = null
	v.brief(false)
	v.modulate = Color.WHITE
	v.z_index = 0
	cards.append(v)
	_fan()
	_update()


## 天平照 preview() 摆，标尺、心劫和定印照 forecast() 预告：看到的就是落定的结果。
func _update() -> void:
	var v: Dictionary = d.preview()
	var f: Dictionary = d.forecast()
	var chips: Array = []
	if d.carry != 0: chips.append({"p": signi(d.carry), "w": absi(d.carry), "tag": "余势"})
	if v.push != 0: chips.append({"p": signi(v.push), "w": absi(v.push), "tag": "敌"})
	for c in v.chips:
		if c != null and c.p != 0: chips.append({"p": c.p, "w": c.w, "tag": ""})
	for g in v.guas:
		if d.press(g) != 0: chips.append({"p": signi(d.press(g)), "w": absi(d.press(g)), "tag": d.trigrams[g].name})
	beam.fill(chips)
	mark.show_duel(d)
	dial.show_gua(v.gua, v.glass)
	beam.lean_to(v.tilt / float(d.limit()))
	gauge.limit = d.limit()
	tilt_num.text = TiltGauge.amount(v.tilt)
	tilt_num.add_theme_color_override("font_color", Pal.side(signi(v.tilt)))
	for i in 3:
		slot_pics[i].modulate = Color(0.35, 0.35, 0.4) if i == d.jammed else Color.WHITE
		slot_notes[i].text = _use(i, v.result)
		slot_inks[i].visible = slot_notes[i].text != ""
		slot_notes[i].add_theme_color_override("font_color", Pal.side(d.cards[d.slots[i].id].pol) if d.slots[i] != null else Pal.FROST)
	_weigh()
	quirk.modulate.a = 0.35 if d.slots.any(func(x): return x != null and d.cards[x.id].effect == "unlock") else 1.0
	gauge.pol = d.pol
	gauge.form = d.form
	gauge.show_tilt(d.carry + d.push, v.tilt, v.result)
	heart_bar.show_next(f.heart)
	_mark(f.broken)
	next_push.text = "" if f.over != "" else "下回合施压　%s" % TiltGauge.amount(f.push)
	next_push.add_theme_color_override("font_color", Pal.side(signi(f.push)))
	outcome.text = Words.fill("[center]%s[/center]" % _outcome(f))
	glow(hint)
	idle.start(IDLE)
	if coach: coach.refresh()


## 牌面上的数照眼下的写：有的越打越重，有的跟着敌方的施压、心劫或手牌走
func _weigh() -> void:
	for c in cards + slot_cards:
		if c == null or d.cards[c.id].effect == "echo": continue
		c.num.text = str(d.weight(c.id, c in cards))


## 槽里那张牌眼下是哪种用法，写在槽底下。铜钱卦：挑中第几回合，那时敌方原本压多少；留槽的牌：照现在落定，还留不留；误时：越线多少；对镜：镜中是哪一卦
func _use(i: int, result: String) -> String:
	if d.slots[i] == null: return ""
	var x: Dictionary = d.slots[i]
	match d.cards[x.id].effect:
		"void": return "%s　施压 %d" % [["下一回合", "第二回合", "第三回合"][x.turn], int(d.foe.push[(d.turn + x.turn) % d.foe.push.size()])]
		"stand": return "留在槽中" if result == "carry" else "落定后离槽"
		"clock": return "再留一回合" if x.kept == 0 else "下回合不施压"
		"encore": return "上回合未成卦" if d.last_guas.is_empty() else "再得" + _names(d.last_guas)
		"glass": return "尚未成卦" if d.preview().glass == "" else "镜中成" + _names([d.preview().glass])
		"surplus": return "尚未倾覆" if result != "overturn" else "超出 %d 点" % (absi(d.preview().tilt) - d.limit())
	return ""


func _names(guas: Array) -> String:
	return "".join(guas.map(func(g): return "「%s」" % d.trigrams[g].name))


## 标尺下面那行字：照现在的布局落定，会怎样。
func _outcome(f: Dictionary) -> String:
	if f.over == "lose": return "[y]神识已尽，此时落定即告落败[/y]"
	var heart := ""
	if f.form != 0 and d.form == 0: heart = "　触发" + Words.tone(f.form, FORM_NAME[f.form])
	elif d.form != 0 and f.form == 0: heart = "　失控解除"
	elif f.heart != d.heart and heart_bar.visible: heart = "　心劫至 " + Words.amount(f.heart)
	var gain := "　破 %d 印" % f.broken if f.broken > 0 else ""
	if f.pledged > d.pledged: heart += "　押下 %d 点神识" % (f.pledged - d.pledged)
	if f.over == "win":
		gain = "　破尽定印，获胜"
		heart = "　返还 %d 点神识" % (f.spirit - d.spirit) if f.spirit > d.spirit else ""
	match f.result:
		"overturn": return Words.tone(signi(f.tilt), "[k]倾覆[/k]") + gain + ("" if f.carry == 0 or f.over != "" else "　余势留存 " + Words.amount(f.carry)) + heart
		"taiji": return "[k]太极[/k]" + gain + heart + ("　连用，下回合施压 +%d" % f.strain if f.strain > 0 else "")
		"struck": return Words.tone(signi(f.tilt), "[k]失衡[/k]") + gain + heart
	if f.over == "win": return gain.strip_edges()
	if f.tilt == 0 and gauge.taiji and d.slots.any(func(x): return x != null): return "天平归零，须阴牌与阳牌齐出，方成太极" + gain + heart
	return "距倾覆尚差 [k]%d[/k]　余势留存 %s" % [d.limit() - absi(f.tilt) if d.form != 0 else d.limit() + d.pol * f.tilt, Words.amount(f.carry)] + gain + heart


# ---------- 左右两边的状态 ----------

func _seals(n: int) -> void:
	shown_seals = n
	_mark(0)


## 照现在落定会破掉的定印，提前闪给玩家看。
func _mark(k: int) -> void:
	if _mark_tw: _mark_tw.kill()
	for i in seal_pics.size(): seal_pics[i].modulate = Color.WHITE if i < shown_seals else Color(0.4, 0.4, 0.48, 0.7)
	if k <= 0: return
	_mark_tw = create_tween().set_loops()
	for c in [Color(1.9, 1.7, 1.6), Color(0.45, 0.36, 0.38)]:
		_mark_tw.tween_interval(0.01)
		for i in range(maxi(0, shown_seals - k), shown_seals): _mark_tw.parallel().tween_property(seal_pics[i], "modulate", c, 0.38)


func _sync_status(spirit: int) -> void:
	spirit_row.show_left(spirit, int(run.t.spirit))
	foe_side.text = "向%s侧施压" % Pal.side_name(shown_pol)
	foe_side.add_theme_color_override("font_color", Pal.side(shown_pol))
	form_note.text = "" if d.form == 0 else "%s · 剩余 %d 回合\n%s" % [FORM_NAME[d.form], d.form_left, FORM_TEXT[d.form]]
	form_note.add_theme_color_override("font_color", Pal.side(d.form))


# ---------- 规则、指点、引导 ----------

func _open_rules() -> void:
	var p := RulesPanel.new()
	p.main = main
	p.signs = d.signs
	add_child(p)
	await p.done
	p.queue_free()


## 鼠标停在卦象上，弹出八卦表
func _open_chart() -> void:
	if chart or (hush and not lesson.get("show", []).has("gua")): return
	chart = Control.new()
	chart.z_index = 70
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(chart)
	Pal.slab(chart, Rect2(440, 352, 872, 258), 0.97)
	GuaTable.draw(chart, Vector2(474, 366), Vector2(420, 60), 23, d.signs)
	chart.create_tween().tween_property(chart, "modulate:a", 1.0, 0.12).from(0.0)


func _close_chart() -> void:
	if chart: chart.queue_free()
	chart = null


## 推演所有摆法，给出最稳妥的一手，并亮出对应的牌。
func advise() -> void:
	if busy: return
	var b: Dictionary = Advisor.best(d)
	_clear_advice()
	hint = b.plan.map(func(x): return x[0])
	glow(hint)
	var text := Advice.text(d, b)
	var end := 966.0 if trial == "" else 894.0      # 试牌时，底下多一个「换一张牌」
	var y := end - 76 - Words.rows(text, 22, 364) * 36.0
	Pal.slab(advice, Rect2(48, y, 410, end - y))
	Pal.label(advice, "指点", Vector2(70, y + 8), 36, Pal.DISPLAY)
	Hairline.rule(advice, Vector2(146, y + 36), 288)
	Pal.rich(advice, text, Vector2(70, y + 62), 22, 364)


func _clear_advice() -> void:
	hint = []
	for c in advice.get_children(): c.queue_free()
	glow([])


## 亮出手里的这几张。已经置入卦槽的不再亮。
func glow(ids: Array) -> void:
	var left := ids.duplicate()
	for x in d.slots:
		if x != null: left.erase(x.id)
	for c in cards:
		c.glow(left.has(c.id))
		left.erase(c.id)


func _remind() -> void:
	if busy or coach: return
	var tw := create_tween().set_loops(3)
	tw.tween_property(tip_btn, "modulate", Color(1.9, 1.9, 1.9), 0.4)
	tw.tween_property(tip_btn, "modulate", Color.WHITE, 0.4)


func _spots() -> Dictionary:
	var left := 960.0
	for c in cards: left = minf(left, c.home.x)
	return {
		"foe": Rect2(foe.home.x - foe.tall * 0.36, 850 - foe.tall - foe.lift, foe.tall * 0.72, foe.tall + foe.lift + 30),
		"push": beam.pan_rect(shown_pol, d.preview().tilt / float(d.limit())),
		"goal": gauge.zone(-d.pol), "gauge": Rect2(500, 14, TiltGauge.W, 152),
		"seals": Rect2(seal_row.position + Vector2(-78, -8), Vector2(1868 - seal_row.position.x + 90, 54 + seal_drop)),
		"hand": Rect2(left - 6, 662, (960 - left) * 2 + 12, 440), "slots": Rect2(708, 662, 504, 160), "gua": Rect2(468, 630, 240, 190),
		"heart": Rect2(36, 113, 486, 118), "vitals": Rect2(36, 72, 486, 159), "form": Rect2(36, 224, 470, 76),
		"settle": Rect2(1580, 856, 188, 216), "next": Rect2(1620, 160 + seal_drop, 258, 44),
		"quirk": Rect2(1360, 198 + seal_drop, 520, 74), "tools": Rect2(38, 976, 356, 84)}


## 正式一局里第一次遇到的东西，各讲一次。
func _first_sights() -> void:
	if trial != "": return
	await teach("tip_gua")
	await teach("tip_tools")
	if d.slots.any(func(x): return x != null): await teach("tip_stay")
	if d.foe.quirk == "swap": await teach("tip_boss")
	elif d.foe.quirk == "self": await teach("tip_self")
	elif d.foe.quirk != "": await teach("tip_quirk")
	if d.form != 0: await teach("tip_form")
	elif absi(d.heart) >= 4: await teach("tip_heart")


# ---------- 照事件流演 ----------

func settle() -> void:
	if busy: return
	if coach and not coach.ready: return coach.nudge()
	busy = true
	Sound.play("settle")
	_clear_advice()
	if coach: coach.settled()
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
				for i in p.guas.size(): _show_gua(d.trigrams[p.guas[i]].name, (i * 2 + 1 - p.guas.size()) * 120.0)
				if not p.guas.is_empty(): Sound.gua(d.trigrams[p.guas[-1]].lines)
				if p.result in ["overturn", "struck"]:
					Sound.play("slam")
					await beam.slam(side)
					shake(10)
				else: await wait(0.18)
			"break": await _show_break(p, side)
			"struck": await _show_struck(p.pol)
			"heart":
				Sound.heart(p.now)
				heart_bar.show_value(p.now)
				main.set_heart(p.now)
				await wait(0.22)
			"swap":
				shown_pol = p.pol
				_sync_status(d.spirit)
				if foe.pol == p.pol: continue            # 一开场就站在那一侧
				Sound.play("swap")
				vfx("array", foe.position + Vector2(0, -400), 620, 0.0, Color(1.1, 1.1, 1.1), 0.7)
				if d.foe.quirk == "self": await foe.transform_to(load("res://assets/02_Characters_and_Enemies/%s.webp" % FORM_ART[p.pol]), p.pol)
				else:
					foe.swap_side(p.pol)
					await wait(0.35)
			"spirit":
				_sync_status(p.left)
				if p.has("back"): await _show_back(p.back)
			"form":
				main.set_heart(p.form * 6)
				heart_bar.show_value(p.form * 6)
				_sync_status(d.spirit)
				await _turning(p.form)
			"form_end":
				heart_bar.show_value(0 if p.saved else p.form * 2)
				main.set_heart(0 if p.saved else p.form * 2)
				_sync_status(d.spirit)
				Sound.play("taiji", 1.0, -3.0)
				await hero.transform_to(load("res://assets/02_Characters_and_Enemies/hero_calm.webp"), 1, true)
			"turn":
				_sync_status(d.spirit)
				if p.push != 0:
					Sound.play("press")
					foe.press()
					beam.drop(signi(p.push))
				_deal()
				await wait(0.3)
			"duel_end": await _finish(p.win)
	if d.over != "": return
	if coach: await coach.begin(d.turn)
	else: await _first_sights()
	busy = false
	_update()
	if auto.is_valid(): auto.call_deferred(self)


## 见首领时，本局的真证先兑现成破印
func _show_truths(broken: int) -> void:
	banner("真证", Pal.YANG, 0.7, "%d 条真证，先破 %d 枚定印" % [run.file.truths.size(), broken])
	await wait(0.2)
	foe.hit(0.8)
	Sound.shatter(broken)
	_seals(d.seals)
	await wait(1.0)


func _show_break(p: Dictionary, side: int) -> void:
	var at := foe.position + Vector2(0, -foe.tall * 0.5 - foe.lift)
	hero.pol = side if p.by == "overturn" else 1
	if p.by == "overturn":
		Sound.play("slash")
		hero.attack(560.0)
		await hero.struck
		vfx("slash" if side > 0 else "crescent", at + Vector2(-30, 0), 760, 0.1 if side > 0 else -0.25)
		vfx("burst", at, 560, 0.4, Pal.side(side) * 1.4, 0.5)
		banner("倾覆", Pal.side(side), 0.5, "击破 %d 枚定印" % p.count)
		foe.hit(1.2)
		shake(20)
	elif p.by in ["trade", "sever"]:
		vfx("array", at, 700, 0.0, Pal.YANG * 1.3, 0.6)
		banner("兑" if p.by == "trade" else "断念", Pal.FROST, 0.4, "心劫回落，击破 %d 枚定印" % p.count)
		foe.hit(0.8)
	else:
		Sound.play("taiji")
		hero.cast()
		await hero.struck
		vfx("array", PIVOT + Vector2(0, 170), 900, 0.0, Color(1.4, 1.4, 1.4), 0.8)
		banner("太极", Pal.FROST, 0.5, "击破 %d 枚定印" % p.count)
		await wait(0.18)
		vfx("crescent", at, 560, -0.2)
		vfx("slash", at, 560, 0.2)
		foe.hit(0.8)
	var was := shown_seals
	Sound.shatter(p.count)
	_seals(p.left)
	await wait(0.75)
	if p.left > 0: await _speak(was, p.left)


## 首领开口：定印从 was 降到 now，跨过了哪一句的界，就说哪一句。话写在案件表里
func _speak(was: int, now: int) -> void:
	if not lesson.is_empty() or trial != "" or foe_id != run.boss(): return
	for x in run.file.doc.boss.get("lines", []):
		if int(x.at) >= was or int(x.at) < now: continue
		var box := Control.new()
		box.z_index = 45
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(box)
		var wide: float = x.text.length() * 38.0 + 130.0
		Pal.slab(box, Rect2(960 - wide / 2, 582, wide, 78))
		Pal.label(box, "「%s」" % x.text, Vector2(460, 592), 38, Pal.SERIF, Pal.FROST, 1000, HORIZONTAL_ALIGNMENT_CENTER)
		var tw := create_tween()
		tw.tween_property(box, "modulate:a", 1.0, 0.25).from(0.0)
		tw.tween_interval(1.5)
		tw.tween_property(box, "modulate:a", 0.0, 0.3)
		tw.tween_callback(box.queue_free)
		await tw.finished


## 成卦那一下：卦名从卦槽里浮起来，不等它散就接着结算。半张戏单唤回来的排在左边，对镜照出来的排在右边
func _show_gua(word: String, off: float) -> void:
	mark.pop()
	var l := Pal.label(stage, word, Vector2(760 + off, 600), 190, Pal.DISPLAY, Color(1.5, 1.5, 1.5), 400, HORIZONTAL_ALIGNMENT_CENTER)
	l.z_index = 30
	l.pivot_offset = Vector2(200, 130)
	Pal.rim(l, 30)
	vfx("array", Vector2(960, 742), 620, 0.0, Color(1.3, 1.3, 1.3), 0.6)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.14).from(Vector2.ONE * 1.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.1).from(0.0)
	tw.tween_interval(0.35)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "position:y", 540.0, 0.3)
	tw.tween_callback(l.queue_free)


## 神识回来了：失控时一击制胜，或者赢下对决，赎回活当
func _show_back(why: String) -> void:
	Sound.play("truth")
	banner("神识返还" if why == "form" else "赎回", Pal.FROST, 0.6, "失控之中，以倾覆制胜" if why == "form" else "活当押下的神识，如数奉还")
	create_tween().tween_property(spirit_row, "modulate", Color.WHITE, 0.8).from(Color(2.4, 2.4, 2.4))
	await wait(0.9)


func _show_struck(pol: int) -> void:
	Sound.play("slash", 0.85)
	foe.attack(520.0)
	await foe.struck
	Sound.play("hurt")
	var at := hero.position + Vector2(0, -hero.tall * 0.5)
	vfx("slash" if pol > 0 else "crescent", at, 700, PI)
	hero.hit(1.2)
	shake(20)
	banner("失衡", Pal.side(pol), 0.45, "心劫向%s偏移 %d" % [Pal.side_name(pol), int(run.t.struck_heart)])
	await wait(0.7)


## 失控化形：立绘当场换好，变脸由演出来演
func _turning(form: int) -> void:
	hero.become(load("res://assets/02_Characters_and_Enemies/%s.webp" % FORM_ART[form]), form)
	var e := Turning.of(self, form)
	add_child(e)
	await e.play()


## 首领落败：它最后那句话写在演出底下
func _downfall() -> void:
	var last: Array = run.file.doc.boss.get("lines", []).filter(func(x): return int(x.at) == 0)
	var e := Downfall.of(self, last[0].text if not last.is_empty() else "")
	add_child(e)
	await e.play()


func _finish(win: bool) -> void:
	for c in cards: c.place_at(c.position + Vector2(0, 360), 0.0, 0.3)
	if win and lesson.is_empty() and trial == "" and foe_id == run.boss():
		await _downfall()
	elif win:
		Sound.play("win")
		banner("定印尽破", Pal.YANG, 0.6)
		await foe.die()
	else:
		main.set_heart(d.heart)
		Sound.play("lose")
		banner("失魂", Pal.side(signi(d.heart)), 0.8)
		await hero.die()
	await wait(0.5)
	run.end_duel()
	done.emit(win)
